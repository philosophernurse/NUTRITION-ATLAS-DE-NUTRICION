# Logical architecture

Browser (English/Spanish)
  --> HTTPS / Caddy
    --> FastAPI (CSRF + HttpOnly strict-session cookie + TOTP + role gates)
      --> PostgreSQL (users, salted Argon2 hashes, encrypted MFA enrollment secrets,
          sessions, append-only audit and USDA snapshots, food nutrients,
          self-owned non-clinical intake, curated reference entries)
      --> USDA FoodData Central over TLS (API key server-side only)

## Source-of-truth boundaries
- `food_snapshots` and `food_nutrients`: verified external FDC details, per-snapshot payload SHA-256; data changes create a new snapshot.
- `food_aliases`: archived names/FDC IDs are explicitly `pending` until synchronized and verified.
- `intake_entries`: tied to immutable food snapshot and authenticated owner; no automatic nutrient-gap substitution.
- `evidence_entries`, `condition_contexts`: imported *research references*, flags mark them NOT clinically reviewed.
- `schema_contracts`: v0.3.3 canonicalization explicitly blocked pending full authoritative source and decisions.

## Minimal security design
No public account signup; staff onboarding via separate operator command. Role gates restrict sync and reviewer mutation. Patient registration disabled on production; no clinical records/PHI collection or upload fields. Real patient use requires additional authorization and legal/clinical review, not merely deployment.
