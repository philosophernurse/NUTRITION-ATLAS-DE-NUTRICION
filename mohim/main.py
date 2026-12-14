"""Bilingual research application; account and food endpoints are private by default."""
from collections import defaultdict
from datetime import timedelta, date
from decimal import Decimal
from pathlib import Path
import secrets

from fastapi import FastAPI, HTTPException, Request, Response, Depends, Query
from fastapi.responses import FileResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field
from sqlalchemy import create_engine, func, select, text
from sqlalchemy.orm import Session, sessionmaker
from sqlalchemy.exc import IntegrityError
from starlette.middleware.trustedhost import TrustedHostMiddleware

from .config import Settings
from .models import (Account, LoginSession, FoodSnapshot, FoodNutrient, FoodAlias,
                     USDARequestEvent, AuditEvent, IntakeEntry, EvidenceEntry,
                     ConditionContext, SchemaContract)
from .security import (password_matches, decrypt_secret, matching_totp_counter, digest_token,
                       new_session_token, utc, as_utc)
from .usda import USDAClient, UpstreamError, normalize_detail
from .recovery import register_recovery_routes

WEB = Path(__file__).resolve().parent.parent / "web"


class LoginPayload(BaseModel):
    email: str = Field(min_length=4, max_length=254)
    password: str = Field(min_length=1, max_length=256)
    otp: str = Field(min_length=6, max_length=6)


class IntakePayload(BaseModel):
    snapshot_id: int = Field(gt=0)
    grams: Decimal = Field(gt=0, le=5000, max_digits=12, decimal_places=2)
    eaten_on: date


def create_app(settings: Settings | None = None, engine=None, transport=None):
    settings = settings or Settings()
    settings.validate()
    engine = engine or create_engine(settings.database_url, pool_pre_ping=True)
    SessionLocal = sessionmaker(bind=engine, expire_on_commit=False)
    app = FastAPI(title="MOHIM Nutrition Research API", docs_url=None, redoc_url=None, openapi_url=None)
    app.state.engine = engine
    app.state.settings = settings
    app.add_middleware(TrustedHostMiddleware, allowed_hosts=[s.strip() for s in settings.allowed_hosts.split(",")])

    @app.middleware("http")
    async def security_headers(request: Request, call_next):
        # Reject cross-origin state changes even when session cookies exist.
        origin = request.headers.get("origin")
        if request.method in {"POST", "PUT", "PATCH", "DELETE"} and origin and origin.rstrip("/") != settings.public_origin.rstrip("/"):
            return Response(status_code=403, content="Cross-origin request blocked")
        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=()"
        response.headers["Content-Security-Policy"] = "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; connect-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'"
        if settings.public_origin.startswith("https://"):
            response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
        if request.url.path.startswith("/api/"):
            response.headers["Cache-Control"] = "no-store"
        return response

    def db():
        with SessionLocal() as session:
            yield session

    def audit(session: Session, actor_id, operation, resource, reference=None):
        session.add(AuditEvent(actor_id=actor_id, operation=operation, resource=resource,
                               reference=str(reference)[:120] if reference is not None else None))

    def current_session(request: Request, session: Session = Depends(db)):
        token = request.cookies.get("mohim_session")
        if not token:
            raise HTTPException(401, "Authentication required")
        record = session.scalar(select(LoginSession).where(LoginSession.token_hash == digest_token(token)))
        if not record or record.revoked_at is not None or as_utc(record.expires_at) <= utc():
            raise HTTPException(401, "Session invalid or expired")
        account = session.get(Account, record.account_id)
        if not account or not account.active or (account.role == "patient" and not settings.patient_accounts_enabled):
            raise HTTPException(403, "Account access disabled")
        if request.method in {"POST", "PUT", "PATCH", "DELETE"}:
            supplied = request.headers.get("X-CSRF-Token", "")
            if not secrets.compare_digest(supplied, record.csrf_token):
                raise HTTPException(403, "CSRF token required")
        return account, record

    def restrict(identity, allowed):
        account, _ = identity
        if account.role not in allowed:
            raise HTTPException(403, "Insufficient role")
        return account

    def external_client():
        if not settings.fdc_api_key.strip() or (settings.fdc_api_key.strip() == "DEMO_KEY" and not settings.allow_demo_key):
            raise HTTPException(503, "A private USDA FoodData Central API key must be configured on the server")
        return USDAClient(settings.fdc_api_key, transport=transport)

    PUBLIC_ROLES = {"guest", "member"}
    PER_ACCOUNT_HOURLY = {("search", True): 20, ("search", False): 60,
                          ("detail", True): 40, ("detail", False): 120}

    def reserve_usda(session, account, operation, fdc_id=None):
        """Check quotas and reserve one USDA call before any upstream I/O.

        The check and the reservation row are committed under a PostgreSQL advisory
        lock: one lock shared by all public (guest/member) accounts, one per staff
        account. Concurrent requests therefore see every in-flight call, so neither
        the per-account limit nor the shared public ceiling can be exceeded.
        usda_request_events is append-only (database trigger), so each call writes a
        "reserved" row here and a separate result row in finish_usda(); quotas count
        reservations only, one per call.
        """
        public = account.role in PUBLIC_ROLES
        if session.bind.dialect.name == "postgresql":
            key = "usda-public" if public else f"usda-account-{account.id}"
            session.execute(text("SELECT pg_advisory_xact_lock(hashtext(:key))"), {"key": key})
        recent = utc() - timedelta(hours=1)
        own = session.scalar(select(func.count(USDARequestEvent.id)).where(
            USDARequestEvent.actor_id == account.id,
            USDARequestEvent.operation == operation,
            USDARequestEvent.outcome == "reserved",
            USDARequestEvent.created_at >= recent)) or 0
        if own >= PER_ACCOUNT_HOURLY[(operation, public)]:
            session.rollback()
            raise HTTPException(429, "Local USDA request quota reached; try again later")
        if public:
            shared = session.scalar(select(func.count(USDARequestEvent.id))
                .join(Account, Account.id == USDARequestEvent.actor_id)
                .where(Account.role.in_(PUBLIC_ROLES), USDARequestEvent.outcome == "reserved",
                       USDARequestEvent.created_at >= recent)) or 0
            if shared >= settings.public_usda_calls_per_hour:
                session.rollback()
                raise HTTPException(429, "Public USDA lookups are busy; please try again later")
        event = USDARequestEvent(actor_id=account.id, operation=operation, fdc_id=fdc_id, outcome="reserved")
        session.add(event)
        session.commit()  # releases the lock with the reservation already visible
        return event

    def finish_usda(session, reservation, status, remaining, outcome):
        session.add(USDARequestEvent(actor_id=reservation.actor_id, operation=reservation.operation,
                                     fdc_id=reservation.fdc_id, response_status=status,
                                     upstream_remaining=remaining, outcome=outcome))
        session.commit()

    register_recovery_routes(app, settings, db, current_session, audit)

    @app.get("/healthz")
    def health(session: Session = Depends(db)):
        try:
            session.execute(text("SELECT 1"))
        except Exception:
            raise HTTPException(503, "Database unavailable")
        return {"status": "ok", "service": "MOHIM Nutrition Research API"}

    @app.post("/api/auth/login")
    def login(body: LoginPayload, response: Response, session: Session = Depends(db)):
        email = body.email.strip().lower()
        # Row lock: overlapping logins serialize, so one authenticator code is accepted once.
        account = session.scalar(select(Account).where(Account.email == email).with_for_update())
        failure = HTTPException(401, "Invalid credentials or one-time code")
        if account and account.locked_until and as_utc(account.locked_until) > utc():
            raise HTTPException(429, "Account temporarily locked; retry later")
        if not account or not account.active or (account.role == "patient" and not settings.patient_accounts_enabled):
            raise failure
        valid = password_matches(account.password_hash, body.password)
        matched_counter = None
        if valid:
            try:
                matched_counter = matching_totp_counter(decrypt_secret(account.mfa_secret_encrypted, settings.mfa_encryption_key), body.otp)
                valid = matched_counter is not None and (account.last_totp_counter is None or matched_counter > account.last_totp_counter)
            except Exception:
                valid = False
        if not valid:
            account.failed_logins += 1
            if account.failed_logins >= 5:
                account.locked_until = utc() + timedelta(minutes=15)
                account.failed_logins = 0
            audit(session, account.id, "login_denied", "account", account.id)
            session.commit()
            raise failure
        account.failed_logins = 0
        account.locked_until = None
        account.last_totp_counter = matched_counter
        token = new_session_token()
        csrf = secrets.token_urlsafe(32)
        session.add(LoginSession(account_id=account.id, token_hash=digest_token(token),
                                 csrf_token=csrf, expires_at=utc() + timedelta(hours=settings.session_hours)))
        audit(session, account.id, "login_success", "account", account.id)
        session.commit()
        response.set_cookie("mohim_session", token, httponly=True, secure=settings.cookie_secure,
                            samesite="strict", max_age=settings.session_hours * 3600, path="/")
        return {"email": account.email, "role": account.role, "csrf": csrf, "expires_in_seconds": settings.session_hours * 3600}

    @app.get("/api/auth/me")
    def me(identity=Depends(current_session)):
        account, login_session = identity
        return {"email": account.email, "role": account.role, "csrf": login_session.csrf_token,
                "patient_data_enabled": settings.patient_data_enabled}

    @app.post("/api/auth/logout")
    def logout(response: Response, identity=Depends(current_session), session: Session = Depends(db)):
        account, active_session = identity
        active_session.revoked_at = utc()
        audit(session, account.id, "logout", "account", account.id)
        session.commit()
        response.delete_cookie("mohim_session", path="/")
        return {"status": "signed_out"}

    @app.get("/api/foods/search")
    def search_foods(q: str = Query(min_length=2, max_length=120), identity=Depends(current_session), session: Session = Depends(db)):
        account, _ = identity
        usda = external_client()
        reservation = reserve_usda(session, account, "search")
        try:
            payload = usda.search(q, 15)
        except UpstreamError as e:
            finish_usda(session, reservation, e.code, usda.last_remaining, "failed")
            raise HTTPException(e.code, str(e))
        if not isinstance(payload, dict) or not isinstance(payload.get("foods"), list):
            finish_usda(session, reservation, 502, usda.last_remaining, "invalid_payload")
            raise HTTPException(502, "Invalid USDA search response")
        finish_usda(session, reservation, 200, usda.last_remaining, "ok")
        results = []
        for f in payload.get("foods", [])[:15]:
            if isinstance(f.get("fdcId"), int):
                results.append({"fdc_id": f["fdcId"], "description": str(f.get("description", ""))[:300],
                                "data_type": str(f.get("dataType", "")), "publication_date": f.get("publicationDate")})
        return {"results": results, "source": "Live USDA FoodData Central search", "record_count": len(results)}

    @app.post("/api/foods/{fdc_id}/sync")
    def sync_food(fdc_id: int, identity=Depends(current_session), session: Session = Depends(db)):
        account = restrict(identity, {"admin", "researcher"} | PUBLIC_ROLES)
        if not 1 <= fdc_id <= 999999999:
            raise HTTPException(422, "Invalid FoodData Central ID")
        if account.role in PUBLIC_ROLES:
            # Public accounts reuse an existing snapshot and never refresh it; only foods not
            # yet stored trigger an upstream call. Staff syncs still re-check USDA.
            cached = session.scalar(select(FoodSnapshot).where(FoodSnapshot.fdc_id == fdc_id)
                                    .order_by(FoodSnapshot.id.desc()))
            if cached:
                count = session.scalar(select(func.count(FoodNutrient.id)).where(FoodNutrient.snapshot_id == cached.id)) or 0
                return {"snapshot_id": cached.id, "fdc_id": fdc_id, "status": "cached", "nutrient_count": count}
        usda = external_client()
        reservation = reserve_usda(session, account, "detail", fdc_id)
        try:
            raw = usda.details(fdc_id)
        except UpstreamError as e:
            finish_usda(session, reservation, e.code, usda.last_remaining, "failed")
            raise HTTPException(e.code, str(e))
        try:
            data = normalize_detail(raw, fdc_id)
        except ValueError as e:
            finish_usda(session, reservation, 502, usda.last_remaining, "invalid_payload")
            raise HTTPException(502, str(e))
        previous = session.scalar(select(FoodSnapshot).where(FoodSnapshot.fdc_id == fdc_id,
                                    FoodSnapshot.payload_sha256 == data["payload_sha256"]))
        if previous:
            finish_usda(session, reservation, 200, usda.last_remaining, "unchanged")
            return {"snapshot_id": previous.id, "fdc_id": fdc_id, "status": "unchanged", "nutrient_count": len(data["nutrients"])}
        snap = FoodSnapshot(fdc_id=fdc_id, description=data["description"], data_type=data["data_type"],
                            publication_date=data["publication_date"], payload_json=raw,
                            payload_sha256=data["payload_sha256"])
        session.add(snap)
        session.flush()
        for nutrient_id, name, unit, amount in data["nutrients"]:
            session.add(FoodNutrient(snapshot_id=snap.id, nutrient_id=nutrient_id,
                                     name=name, unit=unit, amount_per_100g=amount))
        audit(session, account.id, "usda_snapshot_created", "fdc_id", fdc_id)
        finish_usda(session, reservation, 200, usda.last_remaining, "new")
        return {"snapshot_id": snap.id, "fdc_id": fdc_id, "status": "new", "nutrient_count": len(data["nutrients"])}

    @app.get("/api/foods/{fdc_id}")
    def food_latest(fdc_id: int, identity=Depends(current_session), session: Session = Depends(db)):
        snap = session.scalar(select(FoodSnapshot).where(FoodSnapshot.fdc_id == fdc_id).order_by(FoodSnapshot.id.desc()))
        if not snap:
            raise HTTPException(404, "Food not synchronized")
        ns = session.scalars(select(FoodNutrient).where(FoodNutrient.snapshot_id == snap.id).order_by(FoodNutrient.nutrient_id)).all()
        return {"snapshot_id": snap.id, "fdc_id": snap.fdc_id, "description": snap.description,
                "data_type": snap.data_type, "publication_date": snap.publication_date,
                "fetched_at": snap.fetched_at, "payload_sha256": snap.payload_sha256,
                "source": snap.source, "basis": "USDA nutrient amounts per 100g; confirm interpretation for each data type",
                "nutrients": [{"nutrient_id": n.nutrient_id, "name": n.name, "unit": n.unit,
                               "amount_per_100g": str(n.amount_per_100g)} for n in ns]}

    @app.get("/api/foods/{fdc_id}/history")
    def food_history(fdc_id: int, identity=Depends(current_session), session: Session = Depends(db)):
        records = session.scalars(select(FoodSnapshot).where(FoodSnapshot.fdc_id == fdc_id).order_by(FoodSnapshot.id.desc()).limit(50)).all()
        return [{"snapshot_id": r.id, "payload_sha256": r.payload_sha256, "fetched_at": r.fetched_at} for r in records]

    @app.post("/api/intake")
    def log_intake(body: IntakePayload, identity=Depends(current_session), session: Session = Depends(db)):
        account, _ = identity
        if account.role == "reviewer":
            raise HTTPException(403, "Review-only account")
        snapshot = session.get(FoodSnapshot, body.snapshot_id)
        if not snapshot:
            raise HTTPException(404, "Verified USDA source snapshot required")
        if body.eaten_on > date.today() + timedelta(days=1):
            raise HTTPException(422, "Future intake date not allowed")
        entry = IntakeEntry(account_id=account.id, snapshot_id=snapshot.id, grams=body.grams, eaten_on=body.eaten_on.isoformat())
        session.add(entry)
        session.flush()
        audit(session, account.id, "intake_added", "intake_entry", entry.id)
        session.commit()
        return {"id": entry.id, "food": snapshot.description, "grams": str(entry.grams), "eaten_on": entry.eaten_on,
                "snapshot_id": snapshot.id}

    @app.get("/api/intake")
    def intake_list(day: date | None = None, identity=Depends(current_session), session: Session = Depends(db)):
        account, _ = identity
        stmt = select(IntakeEntry, FoodSnapshot).join(FoodSnapshot, IntakeEntry.snapshot_id == FoodSnapshot.id).where(IntakeEntry.account_id == account.id)
        if day:
            stmt = stmt.where(IntakeEntry.eaten_on == day.isoformat())
        rows = session.execute(stmt.order_by(IntakeEntry.id.desc()).limit(200)).all()
        return [{"id": e.id, "grams": str(e.grams), "day": e.eaten_on,
                 "description": f.description, "fdc_id": f.fdc_id, "snapshot_id": f.id,
                 "payload_sha256": f.payload_sha256, "fetched_at": f.fetched_at, "source": f.source} for e, f in rows]

    @app.get("/api/intake/summary")
    def intake_summary(day: date, identity=Depends(current_session), session: Session = Depends(db)):
        account, _ = identity
        entries = session.scalars(select(IntakeEntry).where(IntakeEntry.account_id == account.id,
                                IntakeEntry.eaten_on == day.isoformat())).all()
        if not entries:
            return {"date": day.isoformat(), "status": "no_entries", "entry_count": 0, "nutrients": []}
        snapshot_ids = set(e.snapshot_id for e in entries)
        all_nutrients = session.scalars(select(FoodNutrient).where(FoodNutrient.snapshot_id.in_(snapshot_ids))).all()
        by_snapshot = defaultdict(dict)
        keys = {}
        for n in all_nutrients:
            k = (n.nutrient_id, n.unit)
            by_snapshot[n.snapshot_id][k] = Decimal(n.amount_per_100g)
            keys[k] = n.name
        rows = []
        for k, name in sorted(keys.items()):
            total = Decimal("0")
            covered, missing = 0, 0
            for entry in entries:
                amount = by_snapshot[entry.snapshot_id].get(k)
                if amount is None:
                    missing += 1
                else:
                    covered += 1
                    total += amount * Decimal(entry.grams) / 100
            rows.append({"nutrient_id": k[0], "name": name, "unit": k[1],
                         "measured_total": str(total.quantize(Decimal('0.0001'))) if covered else None,
                         "coverage": "complete" if missing == 0 else "partial",
                         "covered_entries": covered, "missing_entries": missing})
        return {"date": day.isoformat(), "status": "partial" if not rows or any(x["coverage"] == "partial" for x in rows) else "complete",
                "entry_count": len(entries), "nutrients": rows,
                "warning": "Partial totals exclude missing food-nutrient values. No personalized DRI evaluation or clinical inference."}

    @app.get("/api/reference/foods")
    def archived_food_aliases(identity=Depends(current_session), session: Session = Depends(db)):
        aliases = session.scalars(select(FoodAlias).order_by(FoodAlias.internal_id)).all()
        return [{"internal_id": a.internal_id, "name": {"en": a.name_en, "es": a.name_es},
                 "expected_fdc_id": a.expected_fdc_id, "verified": a.verification_state == "verified",
                 "verification_state": a.verification_state} for a in aliases]

    @app.get("/api/evidence")
    def evidence(identity=Depends(current_session), session: Session = Depends(db)):
        docs = session.scalars(select(EvidenceEntry).order_by(EvidenceEntry.source_id)).all()
        return [{"id": r.source_id, "topic": r.topic, "claim": r.claim,
                 "state": r.state, "source_url": r.source_url,
                 "citation": r.full_record.get("citation") if isinstance(r.full_record, dict) else None,
                 "citation_label": r.full_record.get("citation_label") if isinstance(r.full_record, dict) else None,
                 "reviewed_for_clinical_use": r.reviewed_for_clinical_use} for r in docs]

    @app.get("/api/conditions")
    def conditions(identity=Depends(current_session), session: Session = Depends(db)):
        docs = session.scalars(select(ConditionContext).order_by(ConditionContext.source_id)).all()
        return [{"id": r.source_id, "label": r.label, "priorities": r.priorities,
                 "guardrail": r.guardrail, "reviewed_for_clinical_use": r.reviewed_for_clinical_use} for r in docs]

    @app.get("/api/governance")
    def governance(identity=Depends(current_session), session: Session = Depends(db)):
        contracts = session.scalars(select(SchemaContract).order_by(SchemaContract.version)).all()
        return {"clinical_validation": False, "patient_data_enabled": False,
                "canonical_41_entity_schema": "BLOCKED: full v0.3.3 and five decisions unavailable",
                "v0_3_4": "PROPOSAL ONLY; NOT MERGED",
                "contracts": [{"version": c.version, "status": c.status, "decision_state": c.decision_state} for c in contracts]}

    app.mount("/static", StaticFiles(directory=WEB), name="static")

    @app.get("/", include_in_schema=False)
    def web_home():
        return FileResponse(WEB / "index.html", headers={"Cache-Control": "no-store"})

    return app


app = create_app()  # Secrets validated at runtime; set .env before launching.