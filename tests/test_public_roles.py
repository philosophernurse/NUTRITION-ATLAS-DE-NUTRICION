"""Public (guest/member) accounts are separated from staff roles and cannot drain the USDA key.

Runs the app as app.py composes it (core + invitations + intake energy + public access),
against in-memory SQLite and a synthetic USDA transport. No live credentials or patient data.
"""
import httpx
import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, func, select
from sqlalchemy.orm import Session
from sqlalchemy.pool import StaticPool

from mohim.config import Settings
from mohim.models import Base, Account, FoodSnapshot
from mohim.main import create_app
from mohim.invitations import install_invitation_routes
from mohim.intake_energy import install_intake_energy_route
from mohim.public_access import install_public_access
from mohim.security import totp

ORIGIN = "http://testserver"
H = {"origin": ORIGIN}


def detail(fdc_id):
    return {"fdcId": fdc_id, "description": f"Synthetic {fdc_id}", "dataType": "Foundation",
            "foodNutrients": [{"nutrient": {"id": 1003, "name": "Protein", "unitName": "g"}, "amount": 1}]}


@pytest.fixture
def world():
    calls = {"search": 0, "detail": 0}

    def upstream(request):
        if "search" in request.url.path:
            calls["search"] += 1
            return httpx.Response(200, json={"foods": [{"fdcId": 1, "description": "Synthetic", "dataType": "Foundation"}]})
        calls["detail"] += 1
        return httpx.Response(200, json=detail(int(request.url.path.rsplit("/", 1)[-1])))

    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    settings = Settings(database_url="sqlite://", fdc_api_key="synthetic", environment="test",
                        cookie_secure=False, allowed_hosts="testserver", public_origin=ORIGIN,
                        mfa_encryption_key=Fernet.generate_key().decode(), public_usda_calls_per_hour=25)
    app = create_app(settings, engine=engine, transport=httpx.MockTransport(upstream))
    install_invitation_routes(app)
    install_intake_energy_route(app)
    install_public_access(app)
    Base.metadata.create_all(engine)
    return app, engine, calls


def new_guest(app):
    client = TestClient(app)
    r = client.post("/api/public/guest", headers=H)
    assert r.status_code == 200
    return client, r.json()


def test_guest_is_not_staff(world):
    app, engine, _ = world
    _, me = new_guest(app)
    assert me["role"] == "guest" and me["guest"] is True
    with Session(engine) as s:
        assert s.scalar(select(func.count(Account.id)).where(Account.role == "researcher")) == 0


def test_guest_journal_flow_still_works_and_reuses_snapshots(world):
    app, engine, calls = world
    client, me = new_guest(app)
    csrf = {**H, "X-CSRF-Token": me["csrf"]}
    assert client.get("/api/foods/search?q=apple").status_code == 200
    first = client.post("/api/foods/7/sync", headers=csrf).json()
    assert first["status"] == "new" and calls["detail"] == 1
    # A second guest selecting the same food reuses the stored snapshot: no upstream call.
    other, me2 = new_guest(app)
    again = other.post("/api/foods/7/sync", headers={**H, "X-CSRF-Token": me2["csrf"]}).json()
    assert again == {"snapshot_id": first["snapshot_id"], "fdc_id": 7, "status": "cached", "nutrient_count": 1}
    assert calls["detail"] == 1
    assert other.get("/api/foods/7").json()["snapshot_id"] == first["snapshot_id"]
    with Session(engine) as s:
        assert s.scalar(select(func.count(FoodSnapshot.id))) == 1


def test_public_accounts_share_one_hourly_ceiling(world):
    app, _, calls = world
    statuses = []
    for _ in range(4):  # 4 throwaway guests × up to 20 searches each, shared ceiling 25
        client, _ = new_guest(app)
        for _ in range(20):
            statuses.append(client.get("/api/foods/search?q=apple").status_code)
    assert statuses.count(200) == 25 and calls["search"] == 25
    assert statuses.count(429) == len(statuses) - 25


def test_per_guest_search_quota_is_lower_than_staff(world):
    app, _, _ = world
    client, _ = new_guest(app)
    codes = [client.get("/api/foods/search?q=apple").status_code for _ in range(21)]
    assert codes[:20] == [200] * 20 and codes[20] == 429


def test_self_registration_creates_member_and_guest_upgrade_becomes_member(world):
    app, engine, _ = world
    # Fresh public registration
    c = TestClient(app)
    start = c.post("/api/public/registration/start", headers=H,
                   json={"email": "person@example.test", "password": "a-long-test-passphrase"}).json()
    done = c.post("/api/public/registration/finish", headers=H,
                  json={"enrollment_token": start["enrollment_token"], "otp": totp(start["setup_key"])})
    assert done.status_code == 201 and done.json()["role"] == "member"
    # Guest who registers from the same browser
    g, me = new_guest(app)
    csrf = {**H, "X-CSRF-Token": me["csrf"]}
    start = g.post("/api/public/registration/start", headers=csrf,
                   json={"email": "upgrader@example.test", "password": "another-long-passphrase"}).json()
    done = g.post("/api/public/registration/finish", headers=csrf,
                  json={"enrollment_token": start["enrollment_token"], "otp": totp(start["setup_key"])})
    assert done.status_code == 201 and done.json()["role"] == "member" and done.json()["guest"] is False
    with Session(engine) as s:
        roles = dict(s.execute(select(Account.email, Account.role)).all())
    assert roles["person@example.test"] == "member" and roles["upgrader@example.test"] == "member"
    assert "researcher" not in roles.values()
