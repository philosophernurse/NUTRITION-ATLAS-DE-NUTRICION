"""Static-only app for Vercel preview deployments that have no database configured.

Project secrets (DATABASE_URL, MFA key, USDA key) are scoped to production, so a
preview build cannot pass Settings.validate(). Rather than weaken production
validation or point previews at the live research database, previews serve only
the public web files. Every /api/ route answers 503, so sign-in, accounts and
USDA lookups are unavailable and no data is read or written.

Used only when VERCEL_ENV == "preview" and DATABASE_URL is unset (see app.py).
"""
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles

WEB = Path(__file__).resolve().parent.parent / "web"
CSP = ("default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; "
       "connect-src 'self'; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'")


def should_use(env) -> bool:
    return env.get("VERCEL_ENV") == "preview" and not env.get("DATABASE_URL")


def create_preview_app() -> FastAPI:
    app = FastAPI(title="Nourish Atlas preview (static only)", docs_url=None, redoc_url=None, openapi_url=None)

    @app.middleware("http")
    async def preview_headers(request: Request, call_next):
        if request.url.path.startswith("/api/") or request.url.path == "/api":
            response = JSONResponse(
                {"detail": "Preview deployment: server features are disabled (no database configured)."},
                status_code=503)
        else:
            response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=()"
        response.headers["Content-Security-Policy"] = CSP
        response.headers["X-Robots-Tag"] = "noindex"
        response.headers["Cache-Control"] = "no-store"
        return response

    @app.get("/healthz", include_in_schema=False)
    def healthz():
        return {"status": "ok", "mode": "preview-static", "database": "not configured"}

    app.mount("/static", StaticFiles(directory=WEB), name="static")

    @app.get("/", include_in_schema=False)
    def web_home():
        return FileResponse(WEB / "index.html")

    return app
