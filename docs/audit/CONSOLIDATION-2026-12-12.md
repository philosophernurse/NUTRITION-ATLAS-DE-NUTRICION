# Nourish Atlas — consolidated source tree (2026-12-12)

> In the repository, the app lives at the root, and this file and the audit are in `docs/audit/`.

Built from the 12 files uploaded on 2026-12-12. The base is the `nourish-atlas-review` build: the 22 Nov 2026 review commit `eb06155`, recovered from the live deployment. Nothing here has been pushed to GitHub or deployed.

## Layout

| Folder | What it is |
|---|---|
| repository root | **Canonical app.** FastAPI (`mohim/`) + static web (`web/`), Vercel or Docker. Start here. |
| `standalone/mohim-rde-nutricion-usda-v0.2.html` | Single-file browser tool (assessment, evidence register, follow-up, USDA day audit). Browser-only, localStorage. |
| `related/miehip-research-manager/` | Separate convergence-tracking service. Not part of the Atlas app; included unchanged. |
| `docs/audit/AUDIT-2026-12-12.md` | Security, secrets and release-gate audit with evidence. |

## Which version wins, per area

| Area | Winner | Superseded / duplicate copies |
|---|---|---|
| Backend core (auth, USDA, journal, evidence) | review build `mohim/` | v0.2 Docker `app/`, Vercel repo `app/` (same code, older; review differs by 2–14 lines per file) |
| Invitations, public/guest access, recovery, intake energy, safe logging | review build (only copy) | — |
| Web UI | review build `web/` (95 files) | v0.2/Vercel `web/` (3 files, early UI) |
| Migrations | review 0001–0003 **+ new 0004_staff_invitations** | v0.2/Vercel 0001 only |
| Automated tests | **restored** `tests/test_platform.py` from v0.2 (package path `app`→`mohim`, brand string updated) | review build had dropped them |
| Docker / Caddy / Postgres ops | **restored** from v0.2 into `Dockerfile`, `compose.yaml`, `ops/` | Dockerfile now runs `app:app`, the composed app; the old `app.main:app` skipped invitations and guest access |
| Vercel config | review `vercel.json` + `app.py` | Vercel repo copy |
| `.env.example` | **merged**: v0.2 + Vercel templates, plus `RESEND_API_KEY`/`RECOVERY_FROM_EMAIL` which the code reads | review build had none |
| Recipes (16 drafts) | `web/recipes.json` | recipe bundle zip, recetas-borrador zip, preview HTML: all byte-identical |
| Feature inventory | `FEATURE_INVENTORY.json` (authoritative), statuses annotated "Audit 2026-12-12" | uploaded `FEATURE_INVENTORY.md` is identical to `docs/research/FEATURE_INVENTORY-2026-11-22-candidate.md` (kept) |
| Standalone MOHIM–RDE tool | v0.2 | v0.1: identical except the USDA tab and version label |

## Changes made in this consolidation

1. `alembic/versions/0004_staff_invitations.py` (new). Creates `account_invitations` and `registration_enrollments`. Before this, no migration created them, so admin invitations failed on a fresh database. It is idempotent: it skips tables that already exist.
2. `web/breast-cancer-umbrella.html`: the inline script and styles were blocked by the app's own CSP, which broke the EN/ES toggle. They now live in `breast-cancer-umbrella.js` and `breast-cancer-umbrella.css`.
3. `web/research-watch-biohub-gates.html`: the CSP-blocked inline style block was moved to `research-watch-biohub-gates.css`.
4. Restored `tests/`, `requirements-dev.txt`, `Dockerfile`, `compose.yaml`, `ops/` (see table).
5. Public roles (follow-up). `mohim/public_access.py`, `mohim/main.py`, `mohim/models.py` and `mohim/config.py` changed; added `alembic/versions/0005_public_roles.py` and `tests/test_public_roles.py`. Guests are now `guest` and self-registered users are `member`, with cache-first USDA lookups and a shared public hourly cap. See AUDIT.md, Finding A.
6. Evidence (2026-12-13): added `INFL-AICR-2026` to `web/app.js`, covering AICR's "Anti-inflammatory foods: What dietitians recommend" (Rosenbloom, 16 Nov 2026). It is labelled as secondary guidance, not primary evidence, and passes the provenance gate as "source supplied; not independently verified".
7. `FEATURE_INVENTORY.json` statuses were annotated with today's evidence. `FEATURE_INVENTORY.md` and the in-app page were regenerated.

The `docs/source-baseline.json` hashes describe the recovered 22 Nov deployment, not this tree. Seven baseline files already differed in the review commit, and items 2–3 above add two more. Missing from the recovered tree: `mise.local.toml`.

## Left out

- `rstudio-export.zip`: an R Google Scholar scraper with crayfish/fish/insect searches. Unrelated to Nourish Atlas.
- `Nourish_Atlas_Admin_PWs.docx`: never copied anywhere. See AUDIT.md.
- `nourish-atlas-review.bundle` / `.patch` / `DELIVERY_STATUS.txt`: git transport files for commit `eb06155`. Keep your original zip if you need to replay that commit.

## Original uploads (SHA-256, first 16 hex)

```
56bd9126158f6e14  nourish-atlas-review.zip
79a138970f50fb21  MOHIM_Nutrition_Research_Platform_v0_2.zip
aef210c8a6669b03  mohim-vercel-fullstack-_nutrition_repository.zip
cbb4ccd8a60f946c  miehip-research-manager.zip
07b33be7aa1565d2  nourish-atlas-recetas-borrador.zip
a93b2da41b02bfb8  nourish_atlas_recipe_bundle.zip
eccda9b732e0792a  nourish_atlas_recipes_preview.html
de4fe39911f661c3  MOHIM_RDE___Nutrición__Cultura_y_Evidencia.html (v0.1)
54b486c1af8cf2a2  mohim_nutricion_usda_es_v02.html
a28ffdb0e53c37f7  FEATURE_INVENTORY.md
34cb35e597d51082  rstudio-export.zip
50048f32340cfa0e  Nourish_Atlas_Admin_PWs.docx
```

## Run the checks

```sh
python3.12 -m venv .venv && . .venv/bin/activate && pip install -r requirements-dev.txt
PYTHONPATH=. pytest -q tests                 # 13 tests
python scripts/check_api.py
node scripts/check_guest_journal.mjs && node scripts/check_navigation.mjs && node scripts/check_provenance.mjs
DATABASE_URL=postgresql+psycopg://... APP_ENV=test alembic upgrade head   # PostgreSQL only; 0002 uses ALTER ... TYPE
```

Copyright and licensing are unchanged: the existing Apache-2.0 `LICENSE` is kept as-is, and ownership review is still an open release gate.
