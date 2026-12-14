from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application configuration loaded from environment variables."""

    app_name: str = "MIEHIP Research Manager"
    app_env: str = "development"
    database_url: str = "postgresql+psycopg://miehip:miehip@localhost:5432/miehip"
    log_level: str = "INFO"
    # Shared bearer token for every API route except /api/v1/health. Unset = API refuses requests.
    miehip_api_token: str = ""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


@lru_cache
def get_settings() -> Settings:
    return Settings()
