"""Admin-issued invitations and explicit, invite-bound password + TOTP enrollment.

No delivery service is configured: the creating admin receives a one-time link.
Tokens, passwords, TOTP seeds and enrollment URIs must never be logged.
"""
from datetime import timedelta
from pathlib import Path
from urllib.parse import quote
import secrets
import uuid
import re

from fastapi import Depends, HTTPException, Request
from fastapi.responses import FileResponse
from pydantic import BaseModel, SecretStr
from sqlalchemy import (String, Integer, Text, DateTime, ForeignKey, CheckConstraint,
                        Index, select, func)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, Session, sessionmaker
from sqlalchemy.exc import IntegrityError

from .models import Account, LoginSession, AuditEvent
from .security import (utc, as_utc, digest_token, password_matches, password_hash,
                       new_totp_secret, matching_totp_counter, encrypt_secret, decrypt_secret)

WEB = Path(__file__).resolve().parent.parent / 'web'
STAFF_ROLES = {'admin', 'researcher', 'reviewer'}


class InvitationBase(DeclarativeBase):
    pass


class AccountInvitation(InvitationBase):
    __tablename__ = 'account_invitations'
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True, nullable=False)
    email: Mapped[str] = mapped_column(String(254), nullable=False, index=True)
    role: Mapped[str] = mapped_column(String(20), nullable=False)
    created_by: Mapped[int] = mapped_column(ForeignKey(Account.id), nullable=False)
    created_at: Mapped[object] = mapped_column(DateTime(timezone=True), nullable=False)
    expires_at: Mapped[object] = mapped_column(DateTime(timezone=True), nullable=False)
    revoked_at: Mapped[object | None] = mapped_column(DateTime(timezone=True))
    consumed_at: Mapped[object | None] = mapped_column(DateTime(timezone=True))
    account_id: Mapped[int | None] = mapped_column(ForeignKey(Account.id))
    __table_args__ = (
        CheckConstraint("role IN ('admin','researcher','reviewer')", name='invitation_staff_role'),
        CheckConstraint('expires_at > created_at', name='invitation_expiry'),
        CheckConstraint('consumed_at IS NULL OR account_id IS NOT NULL', name='invitation_consumption_account'),
        Index('invitation_admin_created', 'created_by', 'created_at'),
    )


class RegistrationEnrollment(InvitationBase):
    __tablename__ = 'registration_enrollments'
    id: Mapped[str] = mapped_column(String(36), primary_key=True)
    invitation_id: Mapped[str] = mapped_column(ForeignKey(AccountInvitation.id), nullable=False, index=True)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True, nullable=False)
    password_hash: Mapped[str | None] = mapped_column(Text)
    mfa_secret_encrypted: Mapped[str | None] = mapped_column(Text)
    created_at: Mapped[object] = mapped_column(DateTime(timezone=True), nullable=False)
    expires_at: Mapped[object] = mapped_column(DateTime(timezone=True), nullable=False)
    failed_attempts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    completed_at: Mapped[object | None] = mapped_column(DateTime(timezone=True))
    invalidated_at: Mapped[object | None] = mapped_column(DateTime(timezone=True))
    __table_args__ = (CheckConstraint('failed_attempts BETWEEN 0 AND 5', name='enrollment_attempt_limit'),)


class InviteCreate(BaseModel):
    email: str
    role: str
    password: SecretStr
    otp: SecretStr


class Reauthenticate(BaseModel):
    password: SecretStr
    otp: SecretStr


class InviteToken(BaseModel):
    token: SecretStr


class RegistrationStart(InviteToken):
    password: SecretStr


class RegistrationFinish(BaseModel):
    enrollment_token: SecretStr
    otp: SecretStr


def normalized_email(value):
    email = value.strip().lower()
    if not 4 <= len(email) <= 254 or not re.fullmatch(r'[^\s@]+@[^\s@]+\.[^\s@]+', email):
        raise HTTPException(422, 'Enter a valid email address')
    return email


def install_invitation_routes(app):
    """Use the existing engine, settings and account/session tables; no startup DDL."""
    if getattr(app.state, 'invitation_routes_installed', False):
        return
    app.state.invitation_routes_installed = True
    settings = app.state.settings
    sessions = sessionmaker(bind=app.state.engine, expire_on_commit=False)

    def db():
        with sessions() as session:
            yield session

    def audit(session, actor, operation, resource, reference):
        session.add(AuditEvent(actor_id=actor, operation=operation, resource=resource,
                               reference=str(reference)[:120]))

    def same_origin(request):
        if request.headers.get('origin', '').rstrip('/') != settings.public_origin.rstrip('/'):
            raise HTTPException(403, 'Use this form from the Nourish Atlas origin')

    def administrator(request: Request, session: Session = Depends(db)):
        token = request.cookies.get('mohim_session', '')
        if not token or len(token) > 256:
            raise HTTPException(401, 'Sign in required')
        active = session.scalar(select(LoginSession).where(LoginSession.token_hash == digest_token(token)))
        if not active or active.revoked_at or as_utc(active.expires_at) <= utc():
            raise HTTPException(401, 'Session invalid or expired')
        account = session.get(Account, active.account_id)
        if not account or not account.active or account.role != 'admin':
            raise HTTPException(403, 'Administrator access required')
        if request.method != 'GET':
            same_origin(request)
            if not secrets.compare_digest(request.headers.get('X-CSRF-Token', ''), active.csrf_token):
                raise HTTPException(403, 'CSRF token required')
        return account

    def step_up(session, account, body):
        # Serialize step-up OTP consumption for this account.
        account = session.scalar(select(Account).where(Account.id == account.id).with_for_update()
                                 .execution_options(populate_existing=True))
        if not account or not account.active or account.role != 'admin':
            raise HTTPException(403, 'Administrator access required')
        if account.locked_until and as_utc(account.locked_until) > utc():
            raise HTTPException(429, 'Account temporarily locked')
        valid = password_matches(account.password_hash, body.password.get_secret_value())
        counter = None
        if valid:
            try:
                counter = matching_totp_counter(decrypt_secret(account.mfa_secret_encrypted,
                                                settings.mfa_encryption_key), body.otp.get_secret_value())
            except Exception:
                counter = None
        if counter is None or account.last_totp_counter is not None and counter <= account.last_totp_counter:
            account.failed_logins += 1
            if account.failed_logins >= 5:
                account.locked_until = utc() + timedelta(minutes=15)
                account.failed_logins = 0
            audit(session, account.id, 'invitation_stepup_denied', 'account', account.id)
            session.commit()
            raise HTTPException(401, 'Check your password and use a fresh authenticator code')
        account.last_totp_counter = counter
        account.failed_logins = 0
        account.locked_until = None
        return account

    unavailable = 'Invitation unavailable or expired. Ask the administrator for a new link.'

    def valid_invite(session, token=None, invitation_id=None, lock=False):
        if invitation_id is None:
            if not token or not 40 <= len(token) <= 128:
                raise HTTPException(410, unavailable)
            statement = select(AccountInvitation).where(AccountInvitation.token_hash == digest_token(token))
        else:
            statement = select(AccountInvitation).where(AccountInvitation.id == invitation_id)
        if lock:
            statement = statement.with_for_update()
        invite = session.scalar(statement.execution_options(populate_existing=True))
        if not invite or invite.revoked_at or invite.consumed_at or as_utc(invite.expires_at) <= utc():
            raise HTTPException(410, unavailable)
        creator = session.get(Account, invite.created_by)
        if not creator or not creator.active or creator.role != 'admin':
            raise HTTPException(410, unavailable)
        return invite

    def invite_record(row):
        status = ('used' if row.consumed_at else 'revoked' if row.revoked_at else
                  'expired' if as_utc(row.expires_at) <= utc() else 'pending')
        return {'id': row.id, 'email': row.email, 'role': row.role, 'status': status,
                'created_at': row.created_at, 'expires_at': row.expires_at}

    @app.get('/api/admin/invitations')
    def list_invitations(account=Depends(administrator), session: Session = Depends(db)):
        rows = session.scalars(select(AccountInvitation).order_by(AccountInvitation.created_at.desc()).limit(100)).all()
        return {'invitations': [invite_record(row) for row in rows], 'email_delivery': 'manual_copy_link',
                'deployment_access': 'Existing Vercel deployment protection remains in effect.'}

    @app.post('/api/admin/invitations', status_code=201)
    def create_invitation(body: InviteCreate, account=Depends(administrator), session: Session = Depends(db)):
        email = normalized_email(body.email)
        if body.role not in STAFF_ROLES:
            raise HTTPException(422, 'Choose admin, researcher or reviewer')
        if session.scalar(select(Account.id).where(Account.email == email)):
            raise HTTPException(409, 'An account already exists for this email; use account recovery')
        count = session.scalar(select(func.count(AccountInvitation.id)).where(
            AccountInvitation.created_by == account.id, AccountInvitation.created_at >= utc()-timedelta(hours=1)))
        if count >= 30:
            raise HTTPException(429, 'Invitation limit reached; retry later')
        account = step_up(session, account, body)
        now = utc()
        token = secrets.token_urlsafe(32)
        invite = AccountInvitation(id=str(uuid.uuid4()), token_hash=digest_token(token), email=email,
                    role=body.role, created_by=account.id, created_at=now, expires_at=now+timedelta(hours=24))
        session.add(invite)
        audit(session, account.id, 'invitation_created', 'account_invitation', invite.id)
        session.commit()
        return {**invite_record(invite), 'registration_url': settings.public_origin.rstrip('/')+
                '/register#invite='+token, 'delivery': 'Copy this link and share it privately with the named recipient.'}

    @app.post('/api/admin/invitations/{invitation_id}/revoke')
    def revoke_invitation(invitation_id: str, body: Reauthenticate,
                          account=Depends(administrator), session: Session = Depends(db)):
        account = step_up(session, account, body)
        invite = session.scalar(select(AccountInvitation).where(AccountInvitation.id == invitation_id).with_for_update())
        if not invite:
            raise HTTPException(404, 'Invitation not found')
        if invite.consumed_at:
            raise HTTPException(409, 'This invitation has already been used')
        invite.revoked_at = utc()
        audit(session, account.id, 'invitation_revoked', 'account_invitation', invite.id)
        session.commit()
        return {'status': 'revoked'}

    @app.post('/api/registration/inspect')
    def inspect_invitation(body: InviteToken, request: Request, session: Session = Depends(db)):
        same_origin(request)
        invite = valid_invite(session, token=body.token.get_secret_value())
        return {'email': invite.email, 'role': invite.role, 'expires_at': invite.expires_at}

    @app.post('/api/registration/start')
    def start_registration(body: RegistrationStart, request: Request, session: Session = Depends(db)):
        same_origin(request)
        password = body.password.get_secret_value()
        if not 14 <= len(password) <= 256:
            raise HTTPException(422, 'Choose a password of 14–256 characters')
        invite = valid_invite(session, token=body.token.get_secret_value(), lock=True)
        if session.scalar(select(Account.id).where(Account.email == invite.email)):
            raise HTTPException(409, 'An account already exists; use account recovery')
        starts = session.scalar(select(func.count(RegistrationEnrollment.id)).where(
            RegistrationEnrollment.invitation_id == invite.id,
            RegistrationEnrollment.created_at >= utc()-timedelta(hours=1)))
        if starts >= 5:
            raise HTTPException(429, 'Too many enrollment attempts. Ask the administrator for a new invitation.')
        secret = new_totp_secret()
        enrollment_token = secrets.token_urlsafe(32)
        enrollment = RegistrationEnrollment(id=str(uuid.uuid4()), invitation_id=invite.id,
                    token_hash=digest_token(enrollment_token), password_hash=password_hash(password),
                    mfa_secret_encrypted=encrypt_secret(secret, settings.mfa_encryption_key),
                    created_at=utc(), expires_at=min(utc()+timedelta(minutes=15),as_utc(invite.expires_at)),
                    failed_attempts=0)
        session.add(enrollment)
        audit(session, invite.created_by, 'registration_enrollment_started', 'account_invitation', invite.id)
        session.commit()
        uri='otpauth://totp/Nourish%20Atlas:'+quote(invite.email,safe='')+'?secret='+secret+'&issuer=Nourish%20Atlas&digits=6&period=30'
        return {'email': invite.email, 'role': invite.role, 'enrollment_token': enrollment_token,
                'setup_key': secret, 'otpauth_uri': uri, 'expires_at': enrollment.expires_at}

    @app.post('/api/registration/finish', status_code=201)
    def finish_registration(body: RegistrationFinish, request: Request, session: Session = Depends(db)):
        same_origin(request)
        token=body.enrollment_token.get_secret_value()
        if not 40 <= len(token) <= 128:
            raise HTTPException(410, 'Enrollment unavailable or expired')
        enrollment=session.scalar(select(RegistrationEnrollment).where(
            RegistrationEnrollment.token_hash==digest_token(token)).with_for_update())
        if not enrollment or enrollment.completed_at or enrollment.invalidated_at or as_utc(enrollment.expires_at)<=utc():
            raise HTTPException(410, 'Enrollment unavailable or expired')
        invite=valid_invite(session, invitation_id=enrollment.invitation_id, lock=True)
        counter=None
        if enrollment.mfa_secret_encrypted:
            counter=matching_totp_counter(decrypt_secret(enrollment.mfa_secret_encrypted,
                                    settings.mfa_encryption_key),body.otp.get_secret_value())
        if counter is None:
            enrollment.failed_attempts+=1
            if enrollment.failed_attempts>=5:
                enrollment.invalidated_at=utc()
                enrollment.password_hash=None
                enrollment.mfa_secret_encrypted=None
            session.commit()
            raise HTTPException(401,'Authenticator code did not match. Enrollment closes after five failed attempts.')
        if session.scalar(select(Account.id).where(Account.email==invite.email)):
            raise HTTPException(409,'An account already exists; use account recovery')
        account=Account(email=invite.email,role=invite.role,password_hash=enrollment.password_hash,
                mfa_secret_encrypted=enrollment.mfa_secret_encrypted,last_totp_counter=counter)
        session.add(account)
        try:
            session.flush()
            invite.account_id=account.id
            invite.consumed_at=utc()
            enrollment.completed_at=utc()
            enrollment.password_hash=None
            enrollment.mfa_secret_encrypted=None
            audit(session,account.id,'account_registered_by_invitation','account_invitation',invite.id)
            session.commit()
        except IntegrityError:
            session.rollback()
            raise HTTPException(409,'This account or invitation has already been registered')
        return {'status':'registered','email':account.email,'role':account.role,
                'next':'Wait for the next authenticator code, then sign in at the app.'}

    @app.get('/admin/invitations',include_in_schema=False)
    def invitations_page():
        return FileResponse(WEB/'invite-admin.html',headers={'Cache-Control':'no-store'})

    @app.get('/register',include_in_schema=False)
    def registration_page():
        return FileResponse(WEB/'register.html',headers={'Cache-Control':'no-store'})
