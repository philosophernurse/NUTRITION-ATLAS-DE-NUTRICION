import pytest
from fastapi.testclient import TestClient

from app.config import get_settings
from app.database import get_db
from app.main import app


@pytest.fixture
def client(monkeypatch):
    def configure(token):
        monkeypatch.setenv("MIEHIP_API_TOKEN", token)
        get_settings.cache_clear()
    app.dependency_overrides[get_db] = lambda: object()  # never reached when auth fails
    yield TestClient(app, raise_server_exceptions=False), configure
    app.dependency_overrides.clear()
    get_settings.cache_clear()


def test_refuses_everything_when_no_token_configured(client):
    c, configure = client
    configure("")
    assert c.get("/api/v1/participants").status_code == 503
    assert c.post("/api/v1/studies", json={}).status_code == 503


def test_rejects_missing_or_wrong_token(client):
    c, configure = client
    configure("s3cret-token")
    assert c.get("/api/v1/participants").status_code == 401
    assert c.get("/api/v1/participants", headers={"Authorization": "Bearer nope"}).status_code == 401
    assert c.get("/api/v1/participants", headers={"Authorization": "s3cret-token"}).status_code == 401


def test_health_stays_open_and_valid_token_passes_the_gate(client):
    c, configure = client
    configure("s3cret-token")
    assert c.get("/api/v1/health").status_code == 200
    r = c.get("/api/v1/studies", headers={"Authorization": "Bearer s3cret-token"})
    assert r.status_code not in (401, 503)  # past authentication (stub DB then fails)
