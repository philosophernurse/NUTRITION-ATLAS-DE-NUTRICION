"""Backup-code generation shares the login attempt budget (Vercel Security Review, PR #3)."""
import httpx
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, func, select
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

from mohim.config import Settings
from mohim.main import create_app
from mohim.models import Account, Base
from mohim.recovery import BackupCode
from mohim.security import encrypt_secret, new_totp_secret, password_hash, totp


def test_wrong_codes_lock_the_account_and_no_codes_are_issued():
    key = Fernet.generate_key().decode()
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    settings = Settings(database_url="sqlite://", fdc_api_key="synthetic", environment="test", cookie_secure=False,
                        allowed_hosts="testserver", public_origin="http://testserver", mfa_encryption_key=key)
    app = create_app(settings, engine=engine, transport=httpx.MockTransport(lambda r: httpx.Response(500)))
    Base.metadata.create_all(engine)
    secret = new_totp_secret()
    with Session(engine) as s:
        s.add(Account(email="staff@example.test", role="researcher", password_hash=password_hash("a-long-staff-passphrase"),
                      mfa_secret_encrypted=encrypt_secret(secret, key)))
        s.commit()
    c = TestClient(app)
    H = {"origin": "http://testserver"}
    me = c.post("/api/auth/login", headers=H, json={"email": "staff@example.test", "password": "a-long-staff-passphrase", "otp": totp(secret)})
    assert me.status_code == 200
    hdr = {**H, "X-CSRF-Token": me.json()["csrf"]}
    good = totp(secret)
    wrong = "000000" if good != "000000" else "111111"
    codes = [c.post("/api/auth/recovery/codes/generate", headers=hdr,
                    json={"password": "a-long-staff-passphrase", "otp": wrong}).status_code for _ in range(5)]
    assert codes == [401] * 5
    # Locked: even a correct password and code are refused for now.
    locked = c.post("/api/auth/recovery/codes/generate", headers=hdr, json={"password": "a-long-staff-passphrase", "otp": good})
    assert locked.status_code == 429
    with Session(engine) as s:
        assert s.scalar(select(func.count(BackupCode.id))) == 0
        assert s.scalar(select(Account.locked_until)) is not None
