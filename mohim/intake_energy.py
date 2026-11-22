"""Summarize energy from the USDA snapshots bound to journal entries."""
from datetime import date

from fastapi import HTTPException, Request
from sqlalchemy import and_, func, select
from sqlalchemy.orm import Session

from .models import Account, FoodNutrient, IntakeEntry, LoginSession
from .security import as_utc, digest_token, utc

# USDA FoodData Central energy IDs. Prefer the food-specific Atwater value,
# then the general Atwater value, then the legacy/reported energy value.
# https://fdc.nal.usda.gov/Foundation_Foods_Documentation/
ENERGY_PRIORITY = {2048: 0, 2047: 1, 1008: 2}


def summarize_energy(session: Session, account_id: int, day: date):
    rows = session.execute(
        select(IntakeEntry.id, IntakeEntry.grams, FoodNutrient.nutrient_id,
               FoodNutrient.amount_per_100g)
        .outerjoin(FoodNutrient, and_(
            FoodNutrient.snapshot_id == IntakeEntry.snapshot_id,
            FoodNutrient.nutrient_id.in_(ENERGY_PRIORITY),
            func.lower(FoodNutrient.unit) == "kcal",
        ))
        .where(IntakeEntry.account_id == account_id,
               IntakeEntry.eaten_on == day.isoformat())
    )
    by_entry = {}
    for entry_id, grams, nutrient_id, amount in rows:
        previous = by_entry.setdefault(entry_id, None)
        if amount is None or not amount.is_finite() or amount < 0:
            continue
        priority = ENERGY_PRIORITY[nutrient_id]
        if previous is None or priority < previous[0]:
            by_entry[entry_id] = (priority, amount * grams / 100)

    measured = [value[1] for value in by_entry.values() if value is not None]
    return {
        "date": day.isoformat(),
        "measured_kcal": format(sum(measured), "f") if measured else None,
        "covered_entries": len(measured),
        "missing_entries": len(by_entry) - len(measured),
        "entry_count": len(by_entry),
    }


def install_intake_energy_route(app):
    @app.get("/api/intake/energy")
    def intake_energy(day: date, request: Request):
        token = request.cookies.get("mohim_session")
        if not token:
            raise HTTPException(401, "Authentication required")
        with Session(app.state.engine) as session:
            login = session.scalar(select(LoginSession).where(
                LoginSession.token_hash == digest_token(token)
            ))
            if not login or login.revoked_at is not None or as_utc(login.expires_at) <= utc():
                raise HTTPException(401, "Session invalid or expired")
            account = session.get(Account, login.account_id)
            if not account or not account.active or (
                account.role == "patient" and not app.state.settings.patient_accounts_enabled
            ):
                raise HTTPException(403, "Account access disabled")
            return summarize_energy(session, account.id, day)
