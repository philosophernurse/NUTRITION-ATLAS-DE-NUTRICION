from fastapi import Depends, FastAPI

from app.api import router
from app.auth import require_token
from app.config import get_settings

settings = get_settings()
app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="MIEHIP v2.0 research workflow API.",
)
app.include_router(router, dependencies=[Depends(require_token)])
