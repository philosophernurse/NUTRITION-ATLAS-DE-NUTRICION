"""Deterministic synthetic-fixture acceptance check. No live APIs, credentials or patient data.
Run with Python 3.12 after installing requirements.txt: python scripts/check_api.py
SQLite checks do not certify PostgreSQL migrations, MFA, or live USDA integration.
"""
import os
import sys
import secrets
from pathlib import Path
from datetime import timedelta
from cryptography.fernet import Fernet

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
os.environ.update(APP_ENV='test', DATABASE_URL='sqlite://', COOKIE_SECURE='false',
                  ALLOWED_HOSTS='testserver', PUBLIC_ORIGIN='http://testserver',
                  MFA_ENCRYPTION_KEY=Fernet.generate_key().decode(), PATIENT_DATA_ENABLED='false',
                  PATIENT_ACCOUNTS_ENABLED='false')
import httpx
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool
from mohim.main import create_app
from mohim.config import Settings
from mohim.models import Base, Account, LoginSession, FoodSnapshot
from mohim.security import digest_token, utc
from mohim.usda import normalize_detail, stable_digest

raw = {'fdcId':123,'description':'Synthetic fixture — not real USDA data','dataType':'Foundation',
       'foodNutrients':[{'nutrient':{'id':1,'name':'Zero nutrient','unitName':'g'},'amount':0},
                        {'nutrient':{'id':2,'name':'Measured nutrient','unitName':'mg'},'amount':10}]}
missing = {**raw, 'fdcId':124, 'foodNutrients':[]}
def upstream(request):
    if request.url.path.endswith('/foods/search'):
        return httpx.Response(200,json={'foods':[raw,missing]})
    return httpx.Response(200,json=raw if request.url.path.endswith('/123') else missing)
engine=create_engine('sqlite://',connect_args={'check_same_thread':False},poolclass=StaticPool)
Base.metadata.create_all(engine)
app=create_app(Settings(fdc_api_key='synthetic-test-fixture'),engine=engine,transport=httpx.MockTransport(upstream))
client=TestClient(app)
assert client.get('/healthz').status_code==200
assert client.get('/api/foods/search?q=test').status_code==401
assert client.post('/api/intake',headers={'Origin':'https://other.test'},json={}).status_code==403
cookies=[]
csrf=secrets.token_urlsafe(24)
with Session(engine) as db:
    for i in range(2):
        account=Account(email=f'fixture{i}@example.invalid',role='researcher',password_hash='not-a-login-hash',mfa_secret_encrypted='unused-fixture')
        db.add(account);db.flush()
        token=secrets.token_urlsafe(32);cookies.append(token)
        db.add(LoginSession(account_id=account.id,token_hash=digest_token(token),csrf_token=csrf,expires_at=utc()+timedelta(hours=1)))
    db.commit()
client.cookies.set('mohim_session',cookies[0])
headers={'Origin':'http://testserver','X-CSRF-Token':csrf}
assert len(client.get('/api/foods/search?q=test').json()['results'])==2
assert client.post('/api/foods/123/sync').status_code==403
first=client.post('/api/foods/123/sync',headers=headers).json()
assert first['status']=='new'
repeat=client.post('/api/foods/123/sync',headers=headers).json()
assert repeat['status']=='unchanged' and repeat['snapshot_id']==first['snapshot_id']
second=client.post('/api/foods/124/sync',headers=headers).json()
detail=client.get('/api/foods/123').json()
assert detail['payload_sha256']==stable_digest(raw)
assert normalize_detail(raw,123)['nutrients'][0][3]==0
try:
    normalize_detail(raw,124)
    raise AssertionError('Mismatched FDC ID accepted')
except ValueError: pass
for snap in [first,second]:
    res=client.post('/api/intake',headers=headers,json={'snapshot_id':snap['snapshot_id'],'grams':'50','eaten_on':'2026-01-01'})
    assert res.status_code==200,res.text
summary=client.get('/api/intake/summary?day=2026-01-01').json()
assert summary['status']=='partial' and summary['entry_count']==2
zero=next(n for n in summary['nutrients'] if n['nutrient_id']==1)
assert float(zero['measured_total'])==0 and zero['missing_entries']==1
measured=next(n for n in summary['nutrients'] if n['nutrient_id']==2)
assert float(measured['measured_total'])==5
entries=client.get('/api/intake?day=2026-01-01').json()
assert all(e['payload_sha256'] and e['snapshot_id'] for e in entries)
assert client.post('/api/intake',headers=headers,json={'snapshot_id':first['snapshot_id'],'grams':0,'eaten_on':'2026-01-01'}).status_code==422
assert client.post('/api/intake',headers=headers,json={'snapshot_id':first['snapshot_id'],'grams':50,'eaten_on':'2026-02-31'}).status_code==422
client.cookies.set('mohim_session',cookies[1])
assert client.get('/api/intake?day=2026-01-01').json()==[]
assert client.get('/api/intake/summary?day=2026-01-01').json()['status']=='no_entries'
client.post('/api/intake',headers=headers,json={'snapshot_id':second['snapshot_id'],'grams':50,'eaten_on':'2026-01-01'}).raise_for_status()
assert client.get('/api/intake/summary?day=2026-01-01').json()['status']=='partial'
assert client.get('/static/feature-inventory.html').status_code==200
with Session(engine) as db:
    assert len(db.scalars(select(FoodSnapshot)).all())==2
print('PASS API synthetic fixtures: search, sync/deduplication, FDC identity, source hashes, portions, missing values, account isolation, CSRF/origin rejection, invalid input, health and inventory route')
