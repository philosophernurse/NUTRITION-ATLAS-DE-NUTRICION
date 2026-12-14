"""One authenticator code opens at most one session, even for overlapping logins (Vercel review, PR #3).

Needs a disposable PostgreSQL database (row locks):
    TEST_POSTGRES_URL=postgresql+psycopg://... pytest tests/test_login_replay.py
"""
import os
from concurrent.futures import ThreadPoolExecutor

import httpx
import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, func, select
from sqlalchemy.orm import Session

from mohim.config import Settings
from mohim.main import create_app
from mohim.models import Account, Base, LoginSession
from mohim.security import encrypt_secret, new_totp_secret, password_hash, totp

PG = os.environ.get("TEST_POSTGRES_URL")
pytestmark = pytest.mark.skipif(not PG, reason="set TEST_POSTGRES_URL to a disposable PostgreSQL database")


def test_one_code_one_session_under_concurrency():
    key = Fernet.generate_key().decode()
    engine = create_engine(PG, pool_size=20, max_overflow=0)
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    settings = Settings(database_url=PG, fdc_api_key="synthetic", environment="test", cookie_secure=False,
                        allowed_hosts="testserver", public_origin="http://testserver", mfa_encryption_key=key)
    app = create_app(settings, engine=engine, transport=httpx.MockTransport(lambda r: httpx.Response(500)))
    secret = new_totp_secret()
    with Session(engine) as s:
        s.add(Account(email="staff@example.test", role="researcher", password_hash=password_hash("a-long-staff-passphrase"),
                      mfa_secret_encrypted=encrypt_secret(secret, key)))
        s.commit()
    body = {"email": "staff@example.test", "password": "a-long-staff-passphrase", "otp": totp(secret)}
    clients = [TestClient(app) for _ in range(8)]
    with ThreadPoolExecutor(max_workers=8) as pool:
        codes = list(pool.map(lambda c: c.post("/api/auth/login", headers={"origin": "http://testserver"}, json=body).status_code, clients))
    # the rest are refused (401; after five refusals the account locks, 429)
    assert codes.count(200) == 1 and set(codes) <= {200, 401, 429}, codes
    with engine.connect() as conn:
        assert conn.scalar(select(func.count(LoginSession.id))) == 1
