"""Nutrient-gap and similar-food guidance (adapted from Nutri-ATLAS) on the composed app.

Synthetic USDA records only; no live credentials, no patient data.
"""
import httpx
import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.pool import StaticPool

from mohim.config import Settings
from mohim.models import Base
from mohim.main import create_app
from mohim.intake_energy import install_intake_energy_route
from mohim.invitations import install_invitation_routes
from mohim.public_access import install_public_access
from mohim.nutrient_guidance import install_nutrient_guidance

H = {"origin": "http://testserver"}


def n(nid, name, unit, amount):
    return {"nutrient": {"id": nid, "name": name, "unitName": unit}, "amount": amount}


FOODS = {
    # oatmeal-like: some fiber, little vitamin C; no calcium reported at all
    1: ("Oats, cooked", [n(1008, "Energy", "KCAL", 71), n(1003, "Protein", "G", 2.5), n(1004, "Fat", "G", 1.5),
                         n(1005, "Carbohydrate", "G", 12), n(1079, "Fiber", "G", 1.7), n(1089, "Iron", "MG", 0.9),
                         n(1092, "Potassium", "MG", 70), n(1162, "Vitamin C", "MG", 0)]),
    2: ("Oranges, raw", [n(1008, "Energy", "KCAL", 47), n(1003, "Protein", "G", 0.9), n(1004, "Fat", "G", 0.1),
                         n(1005, "Carbohydrate", "G", 12), n(1079, "Fiber", "G", 2.4), n(1087, "Calcium", "MG", 40),
                         n(1092, "Potassium", "MG", 181), n(1162, "Vitamin C", "MG", 53)]),
    3: ("Lentils, cooked", [n(1008, "Energy", "KCAL", 116), n(1003, "Protein", "G", 9), n(1004, "Fat", "G", 0.4),
                            n(1005, "Carbohydrate", "G", 20), n(1079, "Fiber", "G", 7.9), n(1089, "Iron", "MG", 3.3),
                            n(1092, "Potassium", "MG", 369), n(1162, "Vitamin C", "MG", 1.5)]),
    4: ("Oats, raw", [n(1008, "Energy", "KCAL", 379), n(1003, "Protein", "G", 13), n(1004, "Fat", "G", 6.5),
                      n(1005, "Carbohydrate", "G", 68), n(1079, "Fiber", "G", 10), n(1089, "Iron", "MG", 4.3),
                      n(1092, "Potassium", "MG", 362), n(1162, "Vitamin C", "MG", 0)]),
}


@pytest.fixture
def client():
    def upstream(request):
        fdc = int(request.url.path.rsplit("/", 1)[-1])
        name, nutrients = FOODS[fdc]
        return httpx.Response(200, json={"fdcId": fdc, "description": name, "dataType": "Foundation",
                                         "foodNutrients": nutrients})
    engine = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)
    settings = Settings(database_url="sqlite://", fdc_api_key="synthetic", environment="test", cookie_secure=False,
                        allowed_hosts="testserver", public_origin="http://testserver",
                        mfa_encryption_key=Fernet.generate_key().decode())
    app = create_app(settings, engine=engine, transport=httpx.MockTransport(upstream))
    for install in (install_invitation_routes, install_intake_energy_route, install_public_access, install_nutrient_guidance):
        install(app)
    Base.metadata.create_all(engine)
    c = TestClient(app)
    me = c.post("/api/public/guest", headers=H).json()
    c.headers.update({**H, "X-CSRF-Token": me["csrf"]})
    c.snap = {fdc: c.post(f"/api/foods/{fdc}/sync").json()["snapshot_id"] for fdc in FOODS}
    return c


def test_gaps_rank_lowest_complete_nutrients_and_suggest_stored_foods(client):
    r = client.post("/api/nutrition/gaps", json={"entries": [{"snapshot_id": client.snap[1], "grams": 200}]})
    assert r.status_code == 200
    body = r.json()
    assert body["reference"]["individualized"] is False
    by_key = {row["key"]: row for row in body["nutrients"]}
    # Calcium is not reported for oats: unknown, never "low".
    assert by_key["calcium"]["coverage"] == "partial" and by_key["calcium"]["percent_daily_value"] is None
    assert by_key["fiber"]["measured_total"] == "3.40" and by_key["fiber"]["percent_daily_value"] == 12.1
    gap_keys = [g["key"] for g in body["gaps"]]
    assert "calcium" not in gap_keys and gap_keys[0] == "vitamin_c"
    vit_c = body["gaps"][0]["suggestions"]
    assert vit_c[0]["description"] == "Oranges, raw" and vit_c[0]["percent_daily_value_per_100g"] == 58.9
    assert [s["description"] for s in vit_c] == ["Oranges, raw"]  # lentils (1.7% DV/100 g) below 10% floor
    assert all(s["percent_daily_value_per_100g"] >= 10 for g in body["gaps"] for s in g["suggestions"])
    assert all(s["fdc_id"] != 1 for g in body["gaps"] for s in g["suggestions"])  # eaten food excluded


def test_empty_day_reports_unknown_not_low(client):
    body = client.post("/api/nutrition/gaps", json={"entries": []}).json()
    assert body["gaps"] == [] and all(r["coverage"] == "none" for r in body["nutrients"])


def test_gap_request_needs_session_csrf_and_known_snapshots(client):
    assert client.post("/api/nutrition/gaps", json={"entries": [{"snapshot_id": 999, "grams": 10}]}).status_code == 422
    no_csrf = TestClient(client.app, cookies=client.cookies)
    assert no_csrf.post("/api/nutrition/gaps", headers=H, json={"entries": []}).status_code == 403
    assert TestClient(client.app).post("/api/nutrition/gaps", headers=H, json={"entries": []}).status_code == 401


def test_similar_foods_hybrid_score(client):
    r = client.get("/api/foods/1/similar")
    assert r.status_code == 200
    body = r.json()
    results = body["results"]
    assert results[0]["description"] == "Oats, raw"          # same food family: name + nutrient profile
    for row in results:
        assert row["score"] == pytest.approx(0.5 * row["nutrient_similarity"] + 0.5 * row["text_similarity"], abs=1e-3)
        assert row["shared_nutrients"] >= 5 and row["fdc_id"] != 1
    assert "allergen" in body["notice"]["en"]
    assert client.get("/api/foods/12345/similar").status_code == 404
