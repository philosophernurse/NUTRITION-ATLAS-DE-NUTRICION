"""General (non-individual) nutrient-gap and similar-food guidance.

Adapted from two retrieval ideas in Nutri-ATLAS (Kallakuri et al., 2026, arXiv:2609.32803):
gap-filling food retrieval and hybrid nutrient/text similarity for substitutes. This is a
rule-based reimplementation: no trained graph model and no language model. Everything is
computed from stored USDA FoodData Central snapshots, so no USDA quota is used.

Guardrails (release requirement 6): one general reference set (FDA Daily Values for adults
and children 4+), no allergy, disease, age, sex or other individual tailoring, missing data
is reported as unknown and never as low, and wording describes nutrients, not treatment.
"""
from collections import Counter, defaultdict
from decimal import Decimal
import math
import secrets

from fastapi import HTTPException, Query, Request
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from .models import Account, FoodNutrient, FoodSnapshot, LoginSession
from .security import as_utc, digest_token, utc

# FDA Daily Values, 21 CFR 101.9(c), adults and children 4 years and older.
# (USDA FDC nutrient id, unit) -> (key, English, Spanish, daily value)
DAILY_VALUES = {
    (1003, "g"): ("protein", "Protein", "Proteína", Decimal("50")),
    (1079, "g"): ("fiber", "Dietary fiber", "Fibra dietética", Decimal("28")),
    (1087, "mg"): ("calcium", "Calcium", "Calcio", Decimal("1300")),
    (1089, "mg"): ("iron", "Iron", "Hierro", Decimal("18")),
    (1090, "mg"): ("magnesium", "Magnesium", "Magnesio", Decimal("420")),
    (1092, "mg"): ("potassium", "Potassium", "Potasio", Decimal("4700")),
    (1095, "mg"): ("zinc", "Zinc", "Zinc", Decimal("11")),
    (1162, "mg"): ("vitamin_c", "Vitamin C", "Vitamina C", Decimal("90")),
    (1114, "µg"): ("vitamin_d", "Vitamin D", "Vitamina D", Decimal("20")),
    (1178, "µg"): ("vitamin_b12", "Vitamin B12", "Vitamina B12", Decimal("2.4")),
    (1190, "µg"): ("folate_dfe", "Folate (DFE)", "Folato (EFD)", Decimal("400")),
}
REFERENCE = {
    "name": "FDA Daily Values (adults and children 4+)",
    "source_url": "https://www.fda.gov/food/nutrition-facts-label/daily-value-nutrition-and-supplement-facts-labels",
    "individualized": False,
}
# Nutrients used for the nutrient-profile half of the similarity score.
PROFILE_IDS = (1008, 1003, 1004, 1005, 1079, 2000, 1087, 1089, 1090, 1092, 1093, 1095, 1162)
ALPHA = 0.5          # weight of nutrient similarity vs. text similarity (as in Nutri-ATLAS)
MIN_SHARED = 5       # nutrients both foods must report before a profile comparison is made
GAPS_SHOWN = 3
SUGGESTIONS_PER_GAP = 5
# Only suggest foods that supply at least 10% of the Daily Value per 100 g (FDA "good source" level).
MIN_SUGGEST_PERCENT_DV = Decimal("10")


def unit_key(unit: str) -> str:
    u = (unit or "").strip().lower()
    return "µg" if u in {"ug", "µg", "μg", "mcg"} else u


class JournalItem(BaseModel):
    snapshot_id: int = Field(gt=0)
    grams: Decimal = Field(gt=0, le=5000)


class GapRequest(BaseModel):
    entries: list[JournalItem] = Field(default_factory=list, max_length=200)


def latest_snapshot_ids(session: Session):
    return select(func.max(FoodSnapshot.id)).group_by(FoodSnapshot.fdc_id)


def analyze_gaps(session: Session, items: list[JournalItem]):
    rows = []
    snapshot_ids = {item.snapshot_id for item in items}
    found = set(session.scalars(select(FoodSnapshot.id).where(FoodSnapshot.id.in_(snapshot_ids)))) if snapshot_ids else set()
    if snapshot_ids - found:
        raise HTTPException(422, "A journal food record is unavailable")
    ids = {nid for nid, _ in DAILY_VALUES}
    amounts = defaultdict(dict)
    if snapshot_ids:
        for n in session.scalars(select(FoodNutrient).where(FoodNutrient.snapshot_id.in_(snapshot_ids),
                                                             FoodNutrient.nutrient_id.in_(ids))):
            k = (n.nutrient_id, unit_key(n.unit))
            if k in DAILY_VALUES:
                amounts[n.snapshot_id][k] = Decimal(n.amount_per_100g)
    for k, (key, en, es, dv) in DAILY_VALUES.items():
        total, covered = Decimal("0"), 0
        for item in items:
            value = amounts[item.snapshot_id].get(k)
            if value is not None:
                covered += 1
                total += value * item.grams / 100
        complete = bool(items) and covered == len(items)
        percent = float(total / dv * 100) if complete else None
        rows.append({"key": key, "nutrient_id": k[0], "unit": k[1], "name": {"en": en, "es": es},
                     "daily_value": str(dv), "measured_total": str(total.quantize(Decimal("0.01"))) if covered else None,
                     "percent_daily_value": round(percent, 1) if percent is not None else None,
                     "coverage": "none" if not items else "complete" if complete else "partial",
                     "covered_entries": covered, "entry_count": len(items)})
    ranked = sorted((r for r in rows if r["percent_daily_value"] is not None and r["percent_daily_value"] < 100),
                    key=lambda r: r["percent_daily_value"])
    eaten_fdc = set(session.scalars(select(FoodSnapshot.fdc_id).where(FoodSnapshot.id.in_(snapshot_ids)))) if snapshot_ids else set()
    gaps = []
    for r in ranked[:GAPS_SHOWN]:
        k = (r["nutrient_id"], r["unit"])
        dv = DAILY_VALUES[k][3]
        query = (select(FoodSnapshot, FoodNutrient)
                 .join(FoodNutrient, FoodNutrient.snapshot_id == FoodSnapshot.id)
                 .where(FoodSnapshot.id.in_(latest_snapshot_ids(session)),
                        FoodNutrient.nutrient_id == k[0])
                 .order_by(FoodNutrient.amount_per_100g.desc(), FoodSnapshot.id))
        suggestions = []
        for snap, n in session.execute(query):
            if unit_key(n.unit) != k[1] or snap.fdc_id in eaten_fdc or Decimal(n.amount_per_100g) / dv * 100 < MIN_SUGGEST_PERCENT_DV:
                continue
            suggestions.append({"fdc_id": snap.fdc_id, "snapshot_id": snap.id, "description": snap.description,
                                "data_type": snap.data_type, "amount_per_100g": str(n.amount_per_100g),
                                "unit": k[1], "percent_daily_value_per_100g": round(float(Decimal(n.amount_per_100g) / dv * 100), 1)})
            if len(suggestions) == SUGGESTIONS_PER_GAP:
                break
        gaps.append({**r, "suggestions": suggestions})
    return {"reference": REFERENCE, "entry_count": len(items), "nutrients": rows, "gaps": gaps,
            "suggestion_pool": "Foods already stored in the Atlas from USDA FoodData Central",
            "suggestion_threshold": "at least 10% of the Daily Value per 100 g",
            "notice": {"en": "General reference values for the whole day, not a personal target. Missing values are shown as unknown, not low. Not medical or dietary advice.",
                       "es": "Valores de referencia generales para todo el día, no una meta personal. Los valores faltantes se muestran como desconocidos, no como bajos. No es consejo médico ni dietético."}}


# Preparation/state words describe how a food was handled, not what it is; leaving them in
# made "Oats, cooked" look closer to "Lentils, cooked" than to "Oats, raw" by name.
PREP_WORDS = {"raw", "cooked", "boiled", "baked", "roasted", "fried", "steamed", "stewed", "drained",
              "fresh", "frozen", "canned", "dried", "prepared", "unprepared", "ready-to-eat", "mature",
              "with", "without", "salt", "and", "or", "all", "varieties", "commercial", "regular", "solids", "liquids"}


def trigrams(text: str) -> Counter:
    words = [w.strip("().;:") for w in (text or "").lower().replace(",", " ").split()]
    s = "  " + " ".join(w for w in words if w and w not in PREP_WORDS) + " "
    return Counter(s[i:i + 3] for i in range(len(s) - 2))


def cosine_counts(a: Counter, b: Counter) -> float:
    dot = sum(v * b.get(k, 0) for k, v in a.items())
    na = math.sqrt(sum(v * v for v in a.values()))
    nb = math.sqrt(sum(v * v for v in b.values()))
    return dot / (na * nb) if na and nb else 0.0


def profile(session: Session, snapshot_ids):
    out = defaultdict(dict)
    for n in session.scalars(select(FoodNutrient).where(FoodNutrient.snapshot_id.in_(snapshot_ids),
                                                         FoodNutrient.nutrient_id.in_(PROFILE_IDS))):
        out[n.snapshot_id][(n.nutrient_id, unit_key(n.unit))] = math.log1p(float(n.amount_per_100g))
    return out


def nutrient_similarity(a: dict, b: dict):
    shared = [k for k in a if k in b]
    if len(shared) < MIN_SHARED:
        return None, len(shared)
    dot = sum(a[k] * b[k] for k in shared)
    na = math.sqrt(sum(a[k] ** 2 for k in shared))
    nb = math.sqrt(sum(b[k] ** 2 for k in shared))
    return (dot / (na * nb) if na and nb else 0.0), len(shared)


def similar_foods(session: Session, fdc_id: int, limit: int):
    seed = session.scalar(select(FoodSnapshot).where(FoodSnapshot.fdc_id == fdc_id).order_by(FoodSnapshot.id.desc()))
    if not seed:
        raise HTTPException(404, "Food not synchronized")
    pool = session.scalars(select(FoodSnapshot).where(FoodSnapshot.id.in_(latest_snapshot_ids(session)),
                                                      FoodSnapshot.fdc_id != fdc_id)).all()
    profiles = profile(session, [seed.id] + [p.id for p in pool])
    seed_text = trigrams(seed.description)
    results = []
    for cand in pool:
        nutrient, shared = nutrient_similarity(profiles[seed.id], profiles[cand.id])
        if nutrient is None:
            continue
        text = cosine_counts(seed_text, trigrams(cand.description))
        results.append({"fdc_id": cand.fdc_id, "snapshot_id": cand.id, "description": cand.description,
                        "data_type": cand.data_type, "score": round(ALPHA * nutrient + (1 - ALPHA) * text, 4),
                        "nutrient_similarity": round(nutrient, 4), "text_similarity": round(text, 4),
                        "shared_nutrients": shared})
    results.sort(key=lambda r: (-r["score"], r["fdc_id"]))
    return {"seed": {"fdc_id": seed.fdc_id, "snapshot_id": seed.id, "description": seed.description},
            "method": f"score = {ALPHA} x nutrient-profile cosine (log1p per 100 g, shared nutrients only) + {1 - ALPHA} x name similarity",
            "adapted_from": "Nutri-ATLAS hybrid scoring (Kallakuri et al., 2026, arXiv:2609.32803); rule-based, no trained model",
            "pool_size": len(pool), "results": results[:limit],
            "notice": {"en": "Similar by stored nutrient profile and name only. Not checked for allergens, ingredients or medical suitability.",
                       "es": "Similitud solo por perfil de nutrientes almacenado y nombre. No se revisan alérgenos, ingredientes ni idoneidad médica."}}


def install_nutrient_guidance(app):
    settings = app.state.settings

    def account_for(request: Request, session: Session, state_changing: bool):
        token = request.cookies.get("mohim_session")
        if not token or len(token) > 256:
            raise HTTPException(401, "Authentication required")
        login = session.scalar(select(LoginSession).where(LoginSession.token_hash == digest_token(token)))
        if not login or login.revoked_at is not None or as_utc(login.expires_at) <= utc():
            raise HTTPException(401, "Session invalid or expired")
        account = session.get(Account, login.account_id)
        if not account or not account.active or (account.role == "patient" and not settings.patient_accounts_enabled):
            raise HTTPException(403, "Account access disabled")
        if state_changing and not secrets.compare_digest(request.headers.get("X-CSRF-Token", ""), login.csrf_token):
            raise HTTPException(403, "CSRF token required")
        return account

    @app.post("/api/nutrition/gaps")
    def nutrient_gaps(body: GapRequest, request: Request):
        with Session(app.state.engine) as session:
            account_for(request, session, True)
            return analyze_gaps(session, body.entries)

    @app.get("/api/foods/{fdc_id}/similar")
    def foods_similar(fdc_id: int, request: Request, limit: int = Query(8, ge=1, le=20)):
        with Session(app.state.engine) as session:
            account_for(request, session, False)
            return similar_foods(session, fdc_id, limit)
