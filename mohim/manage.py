"""Operator CLI: migrations + admin-controlled MFA onboarding, no public registration."""
import argparse
from getpass import getpass
import hashlib
import json
from pathlib import Path
from urllib.parse import quote
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session
from .config import Settings
from .models import Account, FoodAlias, EvidenceEntry, ConditionContext, SchemaContract
from .security import new_totp_secret, encrypt_secret, password_hash


def main():
    parser = argparse.ArgumentParser(description="MOHIM research operator commands")
    sub = parser.add_subparsers(dest="command", required=True)
    user_cmd = sub.add_parser("create-user")
    user_cmd.add_argument("--email", required=True)
    user_cmd.add_argument("--role", choices=["admin", "researcher", "reviewer", "patient"], required=True)
    seed_cmd = sub.add_parser("seed-public-research")
    seed_cmd.add_argument("--file", default=str(Path(__file__).resolve().parent.parent / "seed" / "research_public.json"))
    args = parser.parse_args()
    settings = Settings()
    settings.validate()
    engine = create_engine(settings.database_url, pool_pre_ping=True)
    with Session(engine) as db:
        if args.command == "create-user":
            if args.role == "patient" and not settings.patient_accounts_enabled:
                parser.error("Patient account enrollment disabled: not approved for clinical use")
            email = args.email.strip().lower()
            if not 4 <= len(email) <= 254 or "@" not in email:
                parser.error("Valid email required")
            if db.scalar(select(Account).where(Account.email == email)):
                parser.error("Account already exists")
            pwd = getpass("New password (14+ characters): ")
            if pwd != getpass("Repeat password: "):
                parser.error("Passwords did not match")
            secret = new_totp_secret()
            account = Account(email=email, role=args.role, password_hash=password_hash(pwd),
                              mfa_secret_encrypted=encrypt_secret(secret, settings.mfa_encryption_key))
            db.add(account)
            db.commit()
            # Operator must transfer one-time onboarding to user securely, never store this output in CI logs.
            print("Account provisioned. Enroll in authenticator app by scanning a secure QR generated from this URI:")
            print("otpauth://totp/MOHIM:" + quote(email, safe="") + "?secret=" + quote(secret) + "&issuer=MOHIM&digits=6&period=30")
            print("DO NOT paste the enrollment URI into a public issue, log, or chat.")
        if args.command == "seed-public-research":
            path = Path(args.file)
            payload = json.loads(path.read_text(encoding="utf-8"))
            for f in payload.get("food_aliases", []):
                if not db.scalar(select(FoodAlias).where(FoodAlias.internal_id == f["internal_id"])):
                    db.add(FoodAlias(**f))
            for r in payload.get("evidence_entries", []):
                if not db.scalar(select(EvidenceEntry).where(EvidenceEntry.source_id == r["source_id"])):
                    db.add(EvidenceEntry(**r))
            for r in payload.get("condition_contexts", []):
                if not db.scalar(select(ConditionContext).where(ConditionContext.source_id == r["source_id"])):
                    db.add(ConditionContext(**r))
            if not db.scalar(select(SchemaContract).where(SchemaContract.version == "v0.3.3")):
                db.add(SchemaContract(version="v0.3.3", designation="User-reported operative, full text not available",
                                      status="blocked_for_canonical_implementation",
                                      decision_state={"pending": 5, "full_source_available": False, "schema_generation": False}))
            db.commit()
            print("Imported curated, non-PHI research summaries. No claim of clinical review.")


if __name__ == "__main__":
    main()