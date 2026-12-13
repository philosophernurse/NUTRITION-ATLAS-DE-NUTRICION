from dataclasses import dataclass
import os


@dataclass(frozen=True)
class Settings:
    database_url: str = os.getenv("DATABASE_URL", "postgresql+psycopg://mohim:change-me@localhost:5432/mohim")
    fdc_api_key: str = os.getenv("FDC_API_KEY", "").strip()
    mfa_encryption_key: str = os.getenv("MFA_ENCRYPTION_KEY", "")
    cookie_secure: bool = os.getenv("COOKIE_SECURE", "true").lower() == "true"
    allowed_hosts: str = os.getenv("ALLOWED_HOSTS", "localhost,127.0.0.1")
    public_origin: str = os.getenv("PUBLIC_ORIGIN", "http://localhost:8000")
    patient_accounts_enabled: bool = os.getenv("PATIENT_ACCOUNTS_ENABLED", "false").lower() == "true"
    patient_data_enabled: bool = os.getenv("PATIENT_DATA_ENABLED", "false").lower() == "true"
    allow_demo_key: bool = os.getenv("ALLOW_DEMO_USDA_KEY", "false").lower() == "true"
    session_hours: int = 8
    # Shared ceiling on upstream USDA calls made by all public accounts (guest + member)
    # together, so anonymous traffic cannot exhaust the operator key that staff rely on.
    public_usda_calls_per_hour: int = int(os.getenv("PUBLIC_USDA_CALLS_PER_HOUR", "300"))
    environment: str = os.getenv("APP_ENV", "production")

    def validate(self):
        from cryptography.fernet import Fernet
        from urllib.parse import urlparse
        if self.environment not in {"production", "development", "test"}:
            raise ValueError("APP_ENV must be production, development or test")
        if self.environment == "production":
            if not self.database_url.startswith("postgresql+psycopg://"):
                raise ValueError("Production requires PostgreSQL")
            if any(word in self.database_url.lower() for word in ("change-me", "replace_with", "password_here")):
                raise ValueError("Production database URL still contains a sample password")
            if not self.fdc_api_key or self.fdc_api_key in {"DEMO_KEY", "REPLACE_WITH_PRIVATE_FOODDATA_CENTRAL_KEY"}:
                raise ValueError("Production requires a private USDA FoodData Central API key")
            if not self.cookie_secure or not self.public_origin.startswith("https://"):
                raise ValueError("Production requires HTTPS and secure cookies")
            if "*" in self.allowed_hosts:
                raise ValueError("Wildcard hosts not allowed")
        if self.patient_data_enabled:
            raise ValueError("PHI/patient-data functionality is not approved for this release")
        if self.patient_accounts_enabled and self.environment == "production":
            raise ValueError("Patient account activation requires a separate security and compliance release")
        try:
            Fernet(self.mfa_encryption_key.encode())
        except Exception as e:
            raise ValueError("Set a valid MFA_ENCRYPTION_KEY using Fernet.generate_key()") from e
        if urlparse(self.public_origin).path not in {"", "/"}:
            raise ValueError("PUBLIC_ORIGIN must be an origin, not a URL path")