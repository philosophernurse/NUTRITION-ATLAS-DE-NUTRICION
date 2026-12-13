"""Public enrollment and private guest sessions for the existing Atlas app."""
from datetime import date, timedelta
import json
from decimal import Decimal
import secrets

from cryptography.fernet import Fernet, InvalidToken
from fastapi import Depends, HTTPException, Request, Response
from pydantic import BaseModel, Field, SecretStr
from sqlalchemy import func, select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, sessionmaker

from .invitations import normalized_email
from .models import Account, AuditEvent, LoginSession, IntakeEntry, FoodSnapshot
from .security import (
    as_utc, digest_token, encrypt_secret, matching_totp_counter, new_session_token,
    new_totp_secret, password_hash, utc,
)

GUEST_SUFFIX = "@guest.nourish.invalid"


class PublicEnrollment(BaseModel):
    email: str = Field(min_length=4, max_length=254)
    password: SecretStr


class GuestEntry(BaseModel):
    snapshot_id: int = Field(gt=0)
    grams: Decimal = Field(gt=0, le=5000)
    eaten_on: date


class PublicConfirmation(BaseModel):
    enrollment_token: SecretStr
    otp: SecretStr
    guest_entries: list[GuestEntry] = Field(default_factory=list, max_length=2000)


def install_public_access(app):
    settings = app.state.settings
    sessions = sessionmaker(bind=app.state.engine, expire_on_commit=False)
    envelope = Fernet(settings.mfa_encryption_key.encode())

    def db():
        with sessions() as session:
            yield session

    def same_origin(request):
        if request.headers.get("origin", "").rstrip("/") != settings.public_origin.rstrip("/"):
            raise HTTPException(403, "Open this form from the Nourish Atlas website")

    def lock(session, key):
        if session.bind.dialect.name == "postgresql":
            number = int(digest_token(key)[:16], 16)
            if number >= 2**63:
                number -= 2**64
            session.execute(text("SELECT pg_advisory_xact_lock(:key)"), {"key": number})

    def audit(session, operation, reference, actor_id=None):
        session.add(AuditEvent(actor_id=actor_id, operation=operation,
                               resource="public_access", reference=reference))

    def request_key(request):
        # Retain a keyed digest for quotas instead of a raw IP address.
        import hmac
        import hashlib
        address = request.client.host if request.client else "unknown"
        return hmac.new(settings.mfa_encryption_key.encode(), address.encode(), hashlib.sha256).hexdigest()

    def limit(session, request, operation, maximum, hours):
        reference = request_key(request)
        lock(session, operation + reference)
        count = session.scalar(select(func.count(AuditEvent.id)).where(
            AuditEvent.operation == operation, AuditEvent.reference == reference,
            AuditEvent.created_at >= utc() - timedelta(hours=hours),
        )) or 0
        if count >= maximum:
            raise HTTPException(429, "Too many attempts. Please try again later.")
        return reference

    def current(request, session):
        token = request.cookies.get("mohim_session", "")
        if not token or len(token) > 256:
            return None
        login = session.scalar(select(LoginSession).where(
            LoginSession.token_hash == digest_token(token)))
        if not login or login.revoked_at or as_utc(login.expires_at) <= utc():
            return None
        account = session.get(Account, login.account_id)
        if not account or not account.active:
            return None
        if account.role == "patient" and not settings.patient_accounts_enabled:
            return None
        return account, login

    def response_identity(account, login, seconds):
        return {"email": account.email, "role": account.role, "csrf": login.csrf_token,
                "guest": account.email.endswith(GUEST_SUFFIX), "expires_in_seconds": seconds}

    def open_session(session, response, account, seconds):
        token = new_session_token()
        login = LoginSession(account_id=account.id, token_hash=digest_token(token),
                             csrf_token=secrets.token_urlsafe(32),
                             expires_at=utc() + timedelta(seconds=seconds))
        session.add(login)
        session.commit()
        response.set_cookie("mohim_session", token, httponly=True,
                            secure=settings.cookie_secure, samesite="lax",
                            max_age=seconds, path="/")
        return response_identity(account, login, seconds)

    @app.post("/api/public/guest")
    def guest(request: Request, response: Response, session: Session = Depends(db)):
        same_origin(request)
        identity = current(request, session)
        if identity:
            account, login = identity
            return response_identity(account, login, max(0, int((as_utc(login.expires_at) - utc()).total_seconds())))
        reference = limit(session, request, "public_guest_created", 30, 24)
        account = Account(
            email=secrets.token_hex(24) + GUEST_SUFFIX, role="guest",
            password_hash=password_hash(secrets.token_urlsafe(40)),
            mfa_secret_encrypted=encrypt_secret(new_totp_secret(), settings.mfa_encryption_key),
        )
        session.add(account)
        session.flush()
        audit(session, "public_guest_created", reference, account.id)
        return open_session(session, response, account, 30 * 24 * 3600)

    @app.post("/api/public/registration/start")
    def start(body: PublicEnrollment, request: Request, session: Session = Depends(db)):
        same_origin(request)
        email = normalized_email(body.email)
        if email.endswith(GUEST_SUFFIX):
            raise HTTPException(422, "Use your own email address")
        password = body.password.get_secret_value()
        if not 14 <= len(password) <= 256:
            raise HTTPException(422, "Choose a password with 14–256 characters")
        reference = limit(session, request, "public_enrollment_started", 10, 1)
        if session.scalar(select(Account.id).where(Account.email == email)):
            raise HTTPException(409, "An account already exists. Sign in or use account recovery.")
        identity = current(request, session)
        guest_id = None
        if identity and identity[0].email.endswith(GUEST_SUFFIX):
            if not secrets.compare_digest(request.headers.get("X-CSRF-Token", ""), identity[1].csrf_token):
                raise HTTPException(403, "Refresh the page and try again")
            guest_id = identity[0].id
        secret = new_totp_secret()
        payload = {"email": email, "password_hash": password_hash(password),
                   "secret": secret, "guest_id": guest_id, "nonce": secrets.token_urlsafe(24)}
        token = envelope.encrypt(json.dumps(payload).encode()).decode()
        audit(session, "public_enrollment_started", reference)
        session.commit()
        return {"enrollment_token": token, "setup_key": secret, "expires_in_seconds": 900}

    @app.post("/api/public/registration/finish", status_code=201)
    def finish(body: PublicConfirmation, request: Request, response: Response, session: Session = Depends(db)):
        same_origin(request)
        token = body.enrollment_token.get_secret_value()
        if len(token) > 4096:
            raise HTTPException(410, "Setup expired. Start again.")
        try:
            payload = json.loads(envelope.decrypt(token.encode(), ttl=900))
        except (InvalidToken, ValueError):
            raise HTTPException(410, "Setup expired. Start again.")
        reference = digest_token(token)
        lock(session, reference)
        completed = session.scalar(select(AuditEvent.id).where(
            AuditEvent.operation == "public_enrollment_completed", AuditEvent.reference == reference))
        if completed:
            raise HTTPException(409, "This setup has already been completed. Sign in.")
        failures = session.scalar(select(func.count(AuditEvent.id)).where(
            AuditEvent.operation == "public_enrollment_failed", AuditEvent.reference == reference)) or 0
        if failures >= 5:
            raise HTTPException(410, "Setup closed after five failed codes. Start again.")
        counter = matching_totp_counter(payload["secret"], body.otp.get_secret_value())
        if counter is None:
            audit(session, "public_enrollment_failed", reference)
            session.commit()
            raise HTTPException(401, "Authenticator code did not match. Please try again.")
        if session.scalar(select(Account.id).where(Account.email == payload["email"])):
            raise HTTPException(409, "An account already exists. Sign in or use account recovery.")
        for entry in body.guest_entries:
            if entry.eaten_on > date.today() + timedelta(days=1):
                raise HTTPException(422, "Check the guest journal dates")
            if not session.get(FoodSnapshot, entry.snapshot_id):
                raise HTTPException(422, "A guest journal food record is unavailable")
        account = None
        if payload.get("guest_id"):
            identity = current(request, session)
            if not identity or identity[0].id != payload["guest_id"] or not identity[0].email.endswith(GUEST_SUFFIX):
                raise HTTPException(403, "Reopen registration in the browser where you started")
            if not secrets.compare_digest(request.headers.get("X-CSRF-Token", ""), identity[1].csrf_token):
                raise HTTPException(403, "Refresh the page and try again")
            account = session.scalar(select(Account).where(Account.id == payload["guest_id"]).with_for_update())
            for login in session.scalars(select(LoginSession).where(LoginSession.account_id == account.id)):
                login.revoked_at = utc()
            account.email = payload["email"]
            account.role = "member"
            account.password_hash = payload["password_hash"]
            account.mfa_secret_encrypted = encrypt_secret(payload["secret"], settings.mfa_encryption_key)
            account.last_totp_counter = counter
        else:
            account = Account(email=payload["email"], role="member",
                              password_hash=payload["password_hash"],
                              mfa_secret_encrypted=encrypt_secret(payload["secret"], settings.mfa_encryption_key),
                              last_totp_counter=counter)
            session.add(account)
        try:
            session.flush()
            for entry in body.guest_entries:
                session.add(IntakeEntry(account_id=account.id, snapshot_id=entry.snapshot_id,
                                       grams=entry.grams, eaten_on=entry.eaten_on.isoformat()))
            audit(session, "public_enrollment_completed", reference, account.id)
            return open_session(session, response, account, settings.session_hours * 3600)
        except IntegrityError:
            session.rollback()
            raise HTTPException(409, "This account has already been registered. Sign in.")

    @app.get("/api/public/access")
    def public_access():
        return {"registration": "open", "guest_access": True,
                "personal_journal": "private", "guest_journal": "device", "administration": "admin"}
