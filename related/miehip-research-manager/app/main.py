from fastapi import FastAPI

from app.api import router
from app.config import get_settings

settings = get_settings()
app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="MIEHIP v2.0 research workflow API.",
)
app.include_router(router)
