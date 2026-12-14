"""Password hashing, MFA (TOTP), session generation and audit-safe helpers."""
import base64
from datetime import datetime, timezone
import hashlib
import hmac
import secrets
import struct
import time
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError, VerificationError
from cryptography.fernet import Fernet

_hasher = PasswordHasher(time_cost=3, memory_cost=65536, parallelism=2)


def password_hash(password: str) -> str:
    if not 14 <= len(password) <= 256:
        raise ValueError("Password must have 14–256 characters")
    return _hasher.hash(password)


def password_matches(hash_text: str, password: str) -> bool:
    try:
        return _hasher.verify(hash_text, password)
    except (VerifyMismatchError, VerificationError):
        return False


def new_totp_secret():
    return base64.b32encode(secrets.token_bytes(20)).decode().strip("=")


def encrypt_secret(secret: str, fernet_key: str) -> str:
    return Fernet(fernet_key.encode()).encrypt(secret.encode()).decode()


def decrypt_secret(value: str, fernet_key: str) -> str:
    return Fernet(fernet_key.encode()).decrypt(value.encode()).decode()


def totp(secret: str, at: int | None = None) -> str:
    counter = int((at if at is not None else time.time()) // 30)
    normalized = secret.upper().replace(" ", "")
    key = base64.b32decode(normalized + "=" * ((-len(normalized)) % 8))
    digest = hmac.new(key, struct.pack(">Q", counter), hashlib.sha1).digest()
    offset = digest[-1] & 0x0F
    code = (struct.unpack(">I", digest[offset:offset+4])[0] & 0x7fffffff) % 1000000
    return f"{code:06d}"


def matching_totp_counter(secret: str, code: str, at: int | None = None) -> int | None:
    """Return the matching moving counter so each OTP can be consumed only once."""
    if not isinstance(code, str) or len(code) != 6 or not code.isascii() or not code.isdigit():
        return None
    epoch = int(time.time() if at is None else at)
    for offset in (-1, 0, 1):
        step_time = epoch + 30 * offset
        if hmac.compare_digest(totp(secret, step_time), code):
            return step_time // 30
    return None


def verify_totp(secret: str, code: str, at: int | None = None):
    return matching_totp_counter(secret, code, at) is not None


def new_session_token():
    return secrets.token_urlsafe(48)


def digest_token(token: str):
    return hashlib.sha256(token.encode()).hexdigest()


def utc():
    return datetime.now(timezone.utc)


def as_utc(dt: datetime):
    return dt if dt.tzinfo is not None else dt.replace(tzinfo=timezone.utc)