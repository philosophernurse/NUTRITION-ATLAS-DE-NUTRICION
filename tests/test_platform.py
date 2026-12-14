import json
import os
from datetime import date
from pathlib import Path

import httpx
import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

os.environ.update({
    "APP_ENV": "test",
    "DATABASE_URL": "sqlite://",
    "MFA_ENCRYPTION_KEY": Fernet.generate_key().decode(),
    "PUBLIC_ORIGIN": "http://testserver",
    "ALLOWED_HOSTS": "testserver",
    "COOKIE_SECURE": "false",
})
from mohim.config import Settings
from mohim.models import Base, Account, FoodSnapshot, AuditEvent
from mohim.security import password_hash, new_totp_secret, encrypt_secret, totp
from mohim.main import create_app
from mohim.usda import normalize_detail, stable_digest

PWD = "use-a-long-test-password-2026"


@pytest.fixture
def setup():
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    Base.metadata.create_all(engine)
    mfa_key = Fernet.generate_key().decode()
    secret = new_totp_secret()
    with Session(engine) as s:
        s.add(Account(email="researcher@example.test", role="researcher", password_hash=password_hash(PWD),
                      mfa_secret_encrypted=encrypt_secret(secret, mfa_key)))
        s.add(Account(email="reviewer@example.test", role="reviewer", password_hash=password_hash(PWD),
                      mfa_secret_encrypted=encrypt_secret(secret, mfa_key)))
        s.commit()

    state = {"detail": {
        "fdcId": 169975, "description": "Cabbage, raw", "dataType": "SR Legacy", "publicationDate": "2019-04-01",
        "foodNutrients": [{"nutrient": {"id": 1008, "name": "Energy", "unitName": "KCAL"}, "amount": 25},
                          {"nutrient": {"id": 1162, "name": "Vitamin C", "unitName": "MG"}, "amount": 36.6},
                          {"nutrient": {"id": 1092, "name": "Potassium", "unitName": "MG"}, "amount": None}]
    }}

    def transport(req):
        assert req.url.host == "api.nal.usda.gov"
        assert req.url.params["api_key"] == "private-test-key"
        if req.url.path.endswith("/foods/search"):
            return httpx.Response(200, json={"foods": [{"fdcId": 169975, "description": "Cabbage, raw", "dataType": "SR Legacy"}]}, headers={"X-RateLimit-Remaining": "500"})
        if req.url.path.endswith("/food/169975"):
            return httpx.Response(200, json=state["detail"])
        if req.url.path.endswith("/food/123456"):
            return httpx.Response(200, json={"fdcId": 123456, "description": "Other food", "dataType": "Foundation",
                                                  "foodNutrients": [{"nutrient": {"id": 1008, "name": "Energy", "unitName": "KCAL"}, "amount": 50}]})
        return httpx.Response(404)

    settings = Settings(database_url="sqlite://", fdc_api_key="private-test-key",mfa_encryption_key=mfa_key,
                        cookie_secure=False, allowed_hosts="testserver", public_origin="http://testserver",
                        environment="test")
    app = create_app(settings=settings, engine=engine, transport=httpx.MockTransport(transport))
    with TestClient(app) as client:
        yield client, engine, secret, state
    engine.dispose()


def login(client, secret, who="researcher"):
    resp = client.post("/api/auth/login", json={"email": f"{who}@example.test", "password": PWD, "otp": totp(secret)})
    assert resp.status_code == 200, resp.text
    assert "HttpOnly" in resp.headers["set-cookie"]
    assert "SameSite=strict" in resp.headers["set-cookie"]
    return resp.json()["csrf"]


def test_guest_is_blocked_and_headers(setup):
    client, *_ = setup
    assert client.get("/api/foods/search?q=cabbage").status_code == 401
    res = client.get("/")
    assert res.status_code == 200 and "Nourish Atlas" in res.text
    assert "frame-ancestors 'none'" in res.headers["content-security-policy"]
    assert client.post("/api/auth/login", json={"email":"x@y.z","password":"wrong","otp":"000000"},headers={"Origin":"https://evil.example"}).status_code == 403


def test_login_csrf_usda_snapshot_and_journal(setup):
    client, engine, secret, state = setup
    csrf = login(client, secret)
    assert client.get('/api/auth/me').json()['role'] == 'researcher'
    search = client.get('/api/foods/search?q=cabbage')
    assert search.status_code == 200 and search.json()['results'][0]['fdc_id'] == 169975
    assert client.post('/api/foods/169975/sync').status_code == 403  # CSRF must be submitted
    synced = client.post('/api/foods/169975/sync', headers={'X-CSRF-Token': csrf})
    assert synced.status_code == 200, synced.text
    assert synced.json()['status'] == 'new'
    food = client.get('/api/foods/169975').json()
    assert food['payload_sha256'] == stable_digest(state['detail'])
    assert len(food['nutrients']) == 2  # absent source value is not a numeric zero
    assert synced.json()['nutrient_count'] == 2
    same = client.post('/api/foods/169975/sync', headers={'X-CSRF-Token': csrf}).json()
    assert same['status'] == 'unchanged' and same['snapshot_id'] == food['snapshot_id']

    day = date.today().isoformat()
    res = client.post('/api/intake', json={'snapshot_id':food['snapshot_id'], 'grams':89, 'eaten_on':day}, headers={'X-CSRF-Token': csrf})
    assert res.status_code == 200, res.text
    totals = client.get(f'/api/intake/summary?day={day}').json()
    energy = [n for n in totals['nutrients'] if n['nutrient_id'] == 1008][0]
    assert energy['measured_total'] == '22.2500'
    assert energy['coverage'] == 'complete'
    assert not any(n['nutrient_id'] == 1092 for n in totals['nutrients'])

    # New, different payload is a new immutable version; previous intake stays tied to old snapshot.
    state['detail']['foodNutrients'][0]['amount'] = 26
    later = client.post('/api/foods/169975/sync', headers={'X-CSRF-Token': csrf}).json()
    assert later['status'] == 'new' and later['snapshot_id'] != food['snapshot_id']
    assert len(client.get('/api/foods/169975/history').json()) == 2
    assert client.get(f'/api/intake/summary?day={day}').json()['nutrients'][0]['measured_total'] == '22.2500'
    with Session(engine) as s:
        assert s.scalar(select(FoodSnapshot).where(FoodSnapshot.id == food['snapshot_id'])).payload_sha256 == food['payload_sha256']
        assert s.query(AuditEvent).count() >= 2


def test_missing_coverage_and_account_isolation(setup):
    client, engine, secret, state = setup
    csrf = login(client, secret)
    for fdc in [169975,123456]:
        assert client.post(f'/api/foods/{fdc}/sync', headers={'X-CSRF-Token':csrf}).status_code == 200
    first_id = client.get('/api/foods/169975').json()['snapshot_id']
    second_id = client.get('/api/foods/123456').json()['snapshot_id']
    day = date.today().isoformat()
    for snap in [first_id,second_id]:
        assert client.post('/api/intake',headers={'X-CSRF-Token':csrf},json={'snapshot_id':snap,'grams':100,'eaten_on':day}).status_code == 200
    totals = client.get(f'/api/intake/summary?day={day}').json()
    vitamin_c = next(n for n in totals['nutrients'] if n['nutrient_id'] == 1162)
    assert vitamin_c['coverage'] == 'partial' and vitamin_c['missing_entries'] == 1
    assert vitamin_c['measured_total'] == '36.6000'
    assert totals['status'] == 'partial'
    assert client.post('/api/auth/logout',headers={'X-CSRF-Token':csrf}).status_code == 200
    csrf2 = login(client, secret, 'reviewer')
    assert client.get(f'/api/intake?day={day}').json() == []
    assert client.post('/api/foods/169975/sync',headers={'X-CSRF-Token':csrf2}).status_code == 403
    assert client.post('/api/intake',headers={'X-CSRF-Token':csrf2},json={'snapshot_id':first_id,'grams':100,'eaten_on':day}).status_code == 403


def test_invalid_fdc_id_does_not_import(setup):
    client, engine, secret, state = setup
    csrf = login(client, secret)
    state['detail']['fdcId'] = 333333
    response = client.post('/api/foods/169975/sync', headers={'X-CSRF-Token':csrf})
    assert response.status_code == 502
    with Session(engine) as s:
        assert s.query(FoodSnapshot).count() == 0


def test_normalization_conflicting_duplicate_and_no_missing_zero():
    raw = {"fdcId":1,"description":"Sample","dataType":"Foundation","foodNutrients":[
        {"nutrient":{"id":2,"name":"Vitamin","unitName":"MG"},"amount":10},
        {"nutrient":{"id":2,"name":"Vitamin","unitName":"MG"},"amount":20},
        {"nutrient":{"id":3,"name":"Fiber","unitName":"G"},"amount":None}]}
    assert normalize_detail(raw,1)['nutrients'] == []
    with pytest.raises(ValueError):normalize_detail(raw,2)


def test_production_prevents_patient_activation():
    from mohim.config import Settings
    key=Fernet.generate_key().decode()
    s=Settings(database_url='postgresql+psycopg://test@db/db',fdc_api_key='x',mfa_encryption_key=key,
               cookie_secure=True,public_origin='https://secure.example.org',allowed_hosts='secure.example.org',
               patient_accounts_enabled=True,environment='production')
    with pytest.raises(ValueError,match='Patient account activation'):
        s.validate()


def test_totp_replay_denied(setup):
    client, engine, secret, state = setup
    code = totp(secret)
    good = client.post('/api/auth/login',json={'email':'researcher@example.test','password':PWD,'otp':code})
    assert good.status_code == 200
    replay = client.post('/api/auth/login',json={'email':'researcher@example.test','password':PWD,'otp':code})
    assert replay.status_code == 401


def test_upstream_rate_limit_maps_to_429():
    from mohim.usda import USDAClient, UpstreamError
    def responder(request):
        return httpx.Response(429, json={'message':'limit'})
    client = USDAClient('private-test-key', httpx.MockTransport(responder))
    with pytest.raises(UpstreamError) as e:
        client.search('cabbage')
    assert e.value.code == 429
