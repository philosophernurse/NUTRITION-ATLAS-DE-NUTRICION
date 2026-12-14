"""Concurrent USDA lookups can never exceed the per-account or shared public ceilings.

Needs a disposable PostgreSQL database (advisory locks are PostgreSQL-only):
    TEST_POSTGRES_URL=postgresql+psycopg://... pytest tests/test_usda_concurrency.py
The schema in that database is dropped and recreated.
"""
import os
import threading
import time
from concurrent.futures import ThreadPoolExecutor

import httpx
import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, func, select, text

from mohim.config import Settings
from mohim.main import create_app
from mohim.models import Base, USDARequestEvent
from mohim.public_access import install_public_access

PG = os.environ.get("TEST_POSTGRES_URL")
pytestmark = pytest.mark.skipif(not PG, reason="set TEST_POSTGRES_URL to a disposable PostgreSQL database")
H = {"origin": "http://testserver"}


def build(ceiling):
    calls = {"n": 0}
    lock = threading.Lock()

    def upstream(request):
        with lock:
            calls["n"] += 1
        time.sleep(0.3)  # keep calls in flight so competing requests overlap
        return httpx.Response(200, json={"foods": [{"fdcId": 1, "description": "Synthetic", "dataType": "Foundation"}]})

    engine = create_engine(PG, pool_size=40, max_overflow=0)
    Base.metadata.drop_all(engine)
    Base.metadata.create_all(engine)
    with engine.begin() as conn:  # same append-only trigger as migration 0001 installs in production
        conn.execute(text("""CREATE OR REPLACE FUNCTION mohim_reject_provenance_mutation() RETURNS trigger
            LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'Immutable research provenance'; END $$;"""))
        conn.execute(text("CREATE TRIGGER immut_usda_request_events BEFORE UPDATE OR DELETE ON usda_request_events "
                          "FOR EACH ROW EXECUTE FUNCTION mohim_reject_provenance_mutation()"))
    settings = Settings(database_url=PG, fdc_api_key="synthetic", environment="test", cookie_secure=False,
                        allowed_hosts="testserver", public_origin="http://testserver",
                        mfa_encryption_key=Fernet.generate_key().decode(), public_usda_calls_per_hour=ceiling)
    app = create_app(settings, engine=engine, transport=httpx.MockTransport(upstream))
    install_public_access(app)
    return app, engine, calls


def guest(app):
    c = TestClient(app)
    assert c.post("/api/public/guest", headers=H).status_code == 200
    return c


def burst(clients, per_client):
    jobs = [c for c in clients for _ in range(per_client)]
    with ThreadPoolExecutor(max_workers=len(jobs)) as pool:
        return list(pool.map(lambda c: c.get("/api/foods/search?q=apple").status_code, jobs))


def test_shared_public_ceiling_holds_under_concurrency():
    app, engine, calls = build(ceiling=10)
    clients = [guest(app) for _ in range(12)]
    codes = burst(clients, 2)  # 24 simultaneous searches from 12 throwaway guests
    assert codes.count(200) == 10 and codes.count(429) == 14
    assert calls["n"] == 10
    with engine.connect() as conn:
        # append-only: one "reserved" row per admitted call plus one separate result row
        assert conn.scalar(select(func.count(USDARequestEvent.id)).where(USDARequestEvent.outcome == "reserved")) == 10
        assert conn.scalar(select(func.count(USDARequestEvent.id)).where(USDARequestEvent.outcome == "ok")) == 10


def test_per_account_limit_holds_under_concurrency():
    app, _, calls = build(ceiling=300)
    codes = burst([guest(app)], 30)  # one guest, 30 simultaneous searches, limit 20
    assert codes.count(200) == 20 and codes.count(429) == 10
    assert calls["n"] == 20
