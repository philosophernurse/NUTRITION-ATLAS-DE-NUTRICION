# Production readiness / Release gates (NOT yet met)

This repository is **deployable source code**, not a live clinical system, privacy/security certification, or an executed 41-entity canonical migration.

## Required before internet exposure
- Hosting account, approved custom DNS, operational TLS, restricted admin access, and protected credentials/secret rotation.
- Apply/verify Alembic migrations on a backup-tested dedicated PostgreSQL database.
- Independent security review: penetration testing, MFA recovery workflow, replay resistance, DB privileges, rate limiting at the edge, monitoring, incident response, retention and deletion.
- Ensure deployment software, dependencies, and images are pinned and patched. Add network egress allowlist and request tracing without PHI or secrets.
- Time-synchronized MFA authenticators, standardized account recovery with identity verification; current CLI account provisioning is a development/operator workflow.
- Encrypted offsite backups, restore drills, disaster recovery plan, database TLS and encryption at rest, hardened secret manager.
- Assign accountable organization and review HIPAA, IRB/consent, DUA and local law as applicable. Secure appropriate BAAs where needed, complete security risk assessment before PHI.
- Before actual patient accounts: separate authorization policy, tenant scoping, privacy audit, patient consent workflow, accessibility and bilingual clinical validation. Patient activation is currently blocked in production.
- Acquire authoritative complete v0.3.3 spec and 5 pending decisions, map all 41 entities through peer-reviewed migration specification and fixtures. No E01-E41 IDs reused here.
- Validate FDC IDs, food preparation, nutrient IDs/units and versions per exact source; prevent medical device claims.

## Test matrix
Unit: TOTP/password/session and CSRF, USDA parsing, immutable history and mismatched IDs, unknown nutrient coverage, role isolation. These do not prove real-world production security.
Integration (outstanding): PostgreSQL 16 migration and concurrent sync race test, USDA live calls using privately configured key, TLS/domain, threat model, load test, disaster-recovery restore, patient access/tenant separation, clinical claims audit.
