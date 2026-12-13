"""Test environment, set before any test imports mohim (Settings reads env at import time)."""
import os

from cryptography.fernet import Fernet

os.environ.update({
    "APP_ENV": "test",
    "DATABASE_URL": "sqlite://",
    "MFA_ENCRYPTION_KEY": os.environ.get("MFA_ENCRYPTION_KEY") or Fernet.generate_key().decode(),
    "PUBLIC_ORIGIN": "http://testserver",
    "ALLOWED_HOSTS": "testserver",
    "COOKIE_SECURE": "false",
})
