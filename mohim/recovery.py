"""Secure account recovery: reset never bypasses MFA; backup codes are single-use."""
import os,re,secrets
from datetime import timedelta
from pathlib import Path
import httpx
from fastapi import Depends,HTTPException,Response
from fastapi.responses import FileResponse
from pydantic import BaseModel,Field
from sqlalchemy import String,DateTime,ForeignKey,select,func,update
from sqlalchemy.orm import Mapped,mapped_column,Session
from .models import Base,Account,LoginSession,utcnow
from .security import utc,as_utc,digest_token,password_hash,password_matches,new_session_token,decrypt_secret,matching_totp_counter
WEB=Path(__file__).resolve().parent.parent/"web"
GENERIC="If the account is eligible, a password-reset message will be sent."
class PasswordReset(Base):
    __tablename__="password_reset_requests"
    id:Mapped[int]=mapped_column(primary_key=True)
    account_id:Mapped[int]=mapped_column(ForeignKey("accounts.id",ondelete="CASCADE"),nullable=False,index=True)
    token_hash:Mapped[str]=mapped_column(String(64),unique=True,nullable=False)
    created_at=mapped_column(DateTime(timezone=True),default=utcnow,nullable=False)
    expires_at=mapped_column(DateTime(timezone=True),nullable=False)
    used_at=mapped_column(DateTime(timezone=True))
class RecoveryAttempt(Base):
    __tablename__="recovery_request_attempts"
    id:Mapped[int]=mapped_column(primary_key=True)
    subject_hash:Mapped[str]=mapped_column(String(64),nullable=False,index=True)
    created_at=mapped_column(DateTime(timezone=True),default=utcnow,nullable=False)
class BackupCode(Base):
    __tablename__="mfa_recovery_codes"
    id:Mapped[int]=mapped_column(primary_key=True)
    account_id:Mapped[int]=mapped_column(ForeignKey("accounts.id",ondelete="CASCADE"),nullable=False,index=True)
    code_hash:Mapped[str]=mapped_column(String(64),unique=True,nullable=False)
    created_at=mapped_column(DateTime(timezone=True),default=utcnow,nullable=False)
    used_at=mapped_column(DateTime(timezone=True))
class ResetRequest(BaseModel):email:str=Field(min_length=5,max_length=254)
class ResetComplete(BaseModel):
    token:str=Field(min_length=40,max_length=200)
    password:str=Field(min_length=14,max_length=256)
class IssueCodes(BaseModel):
    password:str=Field(min_length=1,max_length=256)
    otp:str=Field(min_length=6,max_length=6,pattern=r"^[0-9]{6}$")
class BackupLogin(BaseModel):
    email:str=Field(min_length=5,max_length=254)
    password:str=Field(min_length=1,max_length=256)
    code:str=Field(min_length=20,max_length=40)
def email(v):
    v=v.strip().lower()
    return v if re.fullmatch(r"[^\s@]+@[^\s@]+\.[^\s@]+",v) else None
def configured():
    return bool(os.getenv("RESEND_API_KEY","").strip() and email(os.getenv("RECOVERY_FROM_EMAIL","")))
def notify(to,subject,content):
    if not configured():return False
    try:
        with httpx.Client(timeout=6) as client:
            r=client.post("https://api.resend.com/emails",headers={"Authorization":"Bearer "+os.getenv("RESEND_API_KEY").strip(),"User-Agent":"NourishAtlas-Recovery/1.0"},json={"from":os.getenv("RECOVERY_FROM_EMAIL").strip(),"to":[to],"subject":subject,"text":content})
        return r.status_code in (200,201,202)
    except httpx.HTTPError:return False
def canonical_code(c):
    s=c.replace("-","").replace(" ","").upper()
    return s if re.fullmatch(r"[0-9A-F]{24}",s) else None
def register_recovery_routes(app,settings,db,current_session,audit):
    @app.get("/api/auth/recovery/status",include_in_schema=False)
    def status():return {"email_reset_available":configured(),"backup_codes_available":True,"email_is_username":True}
    @app.get("/recover",include_in_schema=False)
    def page():return FileResponse(WEB/"recover.html",headers={"Cache-Control":"no-store"})
    @app.post("/api/auth/recovery/password/request",status_code=202,include_in_schema=False)
    def request_reset(body:ResetRequest,session:Session=Depends(db)):
        if not configured():raise HTTPException(503,"Email reset is not yet configured. Contact your team administrator.")
        address=email(body.email)
        if not address:return {"message":GENERIC}
        now=utc();subject=digest_token(address)
        count=session.scalar(select(func.count(RecoveryAttempt.id)).where(RecoveryAttempt.subject_hash==subject,RecoveryAttempt.created_at>=now-timedelta(hours=1))) or 0
        if count>=3:return {"message":GENERIC}
        session.add(RecoveryAttempt(subject_hash=subject))
        account=session.scalar(select(Account).where(Account.email==address,Account.active.is_(True)))
        session.commit()
        if not account or (account.role=="patient" and not settings.patient_accounts_enabled):return {"message":GENERIC}
        secret=secrets.token_urlsafe(40)
        row=PasswordReset(account_id=account.id,token_hash=digest_token(secret),expires_at=now+timedelta(minutes=20))
        session.add(row);session.commit()
        link=settings.public_origin.rstrip("/")+"/recover#reset="+secret
        if not notify(address,"Nourish Atlas reset / Restablecer contraseña","This single-use password reset link expires in 20 minutes. MFA is still required.\n\n"+link+"\n\nIf you did not request it, ignore this message."):
            row.used_at=utc();session.commit()
        return {"message":GENERIC}
    @app.post("/api/auth/recovery/password/complete",include_in_schema=False)
    def complete(body:ResetComplete,session:Session=Depends(db)):
        now=utc()
        row=session.scalar(select(PasswordReset).where(PasswordReset.token_hash==digest_token(body.token)).with_for_update())
        if not row or row.used_at or as_utc(row.expires_at)<=now:raise HTTPException(400,"Reset link invalid or expired")
        account=session.get(Account,row.account_id)
        if not account or not account.active or (account.role=="patient" and not settings.patient_accounts_enabled):raise HTTPException(400,"Reset link invalid or expired")
        account.password_hash=password_hash(body.password);row.used_at=now
        session.execute(update(LoginSession).where(LoginSession.account_id==account.id,LoginSession.revoked_at.is_(None)).values(revoked_at=now))
        session.execute(update(PasswordReset).where(PasswordReset.account_id==account.id,PasswordReset.used_at.is_(None)).values(used_at=now))
        audit(session,account.id,"password_reset","account",account.id);session.commit()
        notify(account.email,"Nourish Atlas password changed / Contraseña actualizada","The password for your account was changed. Contact your administrator if this was not you.")
        return {"status":"password_changed","mfa_required":True}
    @app.post("/api/auth/recovery/codes/generate",include_in_schema=False)
    def generate(body:IssueCodes,identity=Depends(current_session),session:Session=Depends(db)):
        account,_=identity
        account=session.scalar(select(Account).where(Account.id==account.id).with_for_update())
        # Reauthentication shares the login attempt budget: honour an active lockout and
        # count every failure (committed before responding), so a stolen session cannot be
        # used to brute-force the six-digit authenticator code.
        if account.locked_until and as_utc(account.locked_until)>utc():
            session.rollback();raise HTTPException(429,"Account temporarily locked")
        counter=None
        if password_matches(account.password_hash,body.password):
            try:
                counter=matching_totp_counter(decrypt_secret(account.mfa_secret_encrypted,settings.mfa_encryption_key),body.otp)
            except Exception:counter=None
        if counter is None or (account.last_totp_counter is not None and counter<=account.last_totp_counter):
            account.failed_logins+=1
            if account.failed_logins>=5:account.locked_until=utc()+timedelta(minutes=15);account.failed_logins=0
            audit(session,account.id,"recovery_codes_denied","account",account.id);session.commit()
            raise HTTPException(401,"Reauthentication failed")
        account.last_totp_counter=counter;account.failed_logins=0
        codes=[secrets.token_hex(12).upper() for _ in range(10)]
        session.execute(update(BackupCode).where(BackupCode.account_id==account.id,BackupCode.used_at.is_(None)).values(used_at=utc()))
        for code in codes:session.add(BackupCode(account_id=account.id,code_hash=digest_token(code)))
        audit(session,account.id,"recovery_codes_rotated","account",account.id);session.commit()
        notify(account.email,"Nourish Atlas backup codes changed / Códigos de respaldo cambiados","New backup codes were created. If not you, contact your organization administrator.")
        return {"codes":["-".join(c[i:i+6] for i in range(0,24,6)) for c in codes],"warning":"Store these codes privately; each works only once."}
    @app.post("/api/auth/recovery/codes/login",include_in_schema=False)
    def code_login(body:BackupLogin,response:Response,session:Session=Depends(db)):
        address=email(body.email)
        account=session.scalar(select(Account).where(Account.email==address)) if address else None
        failure=HTTPException(401,"Invalid credentials or recovery code")
        if account and account.locked_until and as_utc(account.locked_until)>utc():raise HTTPException(429,"Account temporarily locked")
        if not account or not account.active or (account.role=="patient" and not settings.patient_accounts_enabled):raise failure
        pwd=password_matches(account.password_hash,body.password)
        canonical=canonical_code(body.code);code=None
        if pwd and canonical:code=session.scalar(select(BackupCode).where(BackupCode.account_id==account.id,BackupCode.code_hash==digest_token(canonical),BackupCode.used_at.is_(None)).with_for_update())
        if not pwd or not code:
            account.failed_logins+=1
            if account.failed_logins>=5:account.locked_until=utc()+timedelta(minutes=15);account.failed_logins=0
            audit(session,account.id,"recovery_login_denied","account",account.id);session.commit()
            raise failure
        code.used_at=utc();account.failed_logins=0;account.locked_until=None
        token=new_session_token();csrf=secrets.token_urlsafe(32)
        session.add(LoginSession(account_id=account.id,token_hash=digest_token(token),csrf_token=csrf,expires_at=utc()+timedelta(hours=settings.session_hours)))
        audit(session,account.id,"recovery_login_success","account",account.id);session.commit()
        response.set_cookie("mohim_session",token,httponly=True,secure=settings.cookie_secure,samesite="strict",max_age=settings.session_hours*3600,path="/")
        return {"email":account.email,"role":account.role,"csrf":csrf,"expires_in_seconds":settings.session_hours*3600,"recovery_code_consumed":True}
