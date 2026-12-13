"""Vercel build step: bring the production database schema up to date before release.

Runs only for VERCEL_ENV=production. All pending Alembic revisions apply in one
PostgreSQL transaction (alembic/env.py), so a failure rolls everything back and
fails the build; the previous deployment then stays live. Never prints secrets.
"""
import os
import sys

from alembic import command
from alembic.config import Config
from alembic.script import ScriptDirectory
from sqlalchemy import create_engine, text

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KNOWN = {None, "0001_research_staging", "0002_evidence_state_text", "0003_account_recovery",
         "0004_staff_invitations", "0005_public_roles"}


def current_revision(engine):
    with engine.connect() as conn:
        has_table = conn.execute(text("SELECT to_regclass('public.alembic_version')")).scalar()
        if not has_table:
            return None
        return conn.execute(text("SELECT version_num FROM alembic_version")).scalar()


def role_summary(engine):
    with engine.connect() as conn:
        if not conn.execute(text("SELECT to_regclass('public.accounts')")).scalar():
            return {}
        return dict(conn.execute(text("SELECT role, count(*) FROM accounts GROUP BY role")).all())


def main():
    env = os.getenv("VERCEL_ENV", "")
    if env != "production":
        print(f"[migrate] VERCEL_ENV={env or 'unset'}: no database changes for non-production builds.")
        return 0
    url = os.getenv("DATABASE_URL")
    if not url or not url.startswith("postgresql+psycopg://"):
        print("[migrate] DATABASE_URL missing or not postgresql+psycopg; refusing to deploy.")
        return 1
    sys.path.insert(0, HERE)
    cfg = Config(os.path.join(HERE, "alembic.ini"))
    cfg.set_main_option("script_location", os.path.join(HERE, "alembic"))
    head = ScriptDirectory.from_config(cfg).get_current_head()
    engine = create_engine(url, pool_pre_ping=True)
    before = current_revision(engine)
    print(f"[migrate] database revision before: {before}; target head: {head}")
    print(f"[migrate] account roles before: {role_summary(engine)}")
    if before not in KNOWN:
        print("[migrate] unknown revision in database; refusing to migrate.")
        return 1
    if before != head:
        command.upgrade(cfg, "head")
    after = current_revision(engine)
    with engine.connect() as conn:
        missing = [t for t in ("account_invitations", "registration_enrollments")
                   if not conn.execute(text("SELECT to_regclass(:t)"), {"t": "public." + t}).scalar()]
        constraint = conn.execute(text(
            "SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname = 'account_role_allowed'")).scalar() or ""
    print(f"[migrate] database revision after: {after}")
    print(f"[migrate] account roles after: {role_summary(engine)}")
    if after != head or missing or "guest" not in constraint or "member" not in constraint:
        print(f"[migrate] verification failed (missing tables: {missing}).")
        return 1
    print("[migrate] schema verified: invitation tables present; guest/member roles allowed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
