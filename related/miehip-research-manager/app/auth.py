"""Bearer-token gate for the research API.

Every route except /api/v1/health requires `Authorization: Bearer <MIEHIP_API_TOKEN>`.
With no token configured the API refuses requests (fail closed) instead of running open.
This is a single shared credential for a local, single-team tool; it is not per-study
authorization. Run it on loopback or a private network only.
"""
import secrets

from fastapi import HTTPException, Request, status

from app.config import get_settings

OPEN_PATHS = {"/api/v1/health"}


def require_token(request: Request) -> None:
    if request.url.path in OPEN_PATHS:
        return
    expected = get_settings().miehip_api_token
    if not expected:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, "API token not configured; set MIEHIP_API_TOKEN")
    supplied = request.headers.get("authorization", "")
    scheme, _, token = supplied.partition(" ")
    if scheme.lower() != "bearer" or not secrets.compare_digest(token.encode(), expected.encode()):
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Valid bearer token required",
                            headers={"WWW-Authenticate": "Bearer"})
