# Review candidate: recovery, validation and release gates

This is a review branch, not a release, license change or clinical certification.

## Source identity

GitHub main was `014e866197f2863aecc0de6e560cee333ce2b10d` (README prototype and Apache-2.0 LICENSE). The live application had a different, substantially larger source tree. All 119 deployment source files were recovered on 2026-11-22. `docs/source-baseline.json` records their SHA-256 hashes. Existing repository files were byte-compared before restoration and not replaced. The supplied candidate inventory is archived unchanged at `docs/research/FEATURE_INVENTORY-2026-11-22-candidate.md`.

`FEATURE_INVENTORY.json` is the authoritative feature register for this candidate; `FEATURE_INVENTORY.md` and `/static/feature-inventory.html` are generated from it. This branch becomes canonical production source only after owner review, rights clearance, merge and a separately verified release. Research assets, including original protocols, manifests, null results and amendment ledgers, are preserved, not rewritten as new evidence.

## Scope implemented

- Restored the existing USDA search/sync/snapshot and guest/account journal code rather than inventing new source or replacing the live app.
- Extended navigation with Japanese, Armenian, Arabic, Persian, Hebrew and Hindi labels. Preserved English, Spanish, Dutch, German, French, Cantonese, Tagalog and Portuguese. Added explicit Nahuatl/Sanskrit English-fallback placeholders and an unspecified Indian-language selector. All additional translations are provisional and not medical-content localization.
- RTL direction is applied to translated labels, not to fallback English content. Locale-specific number/date display is added to journal entries and totals.
- Guest arithmetic separates units, skips absent/invalid amounts and retains true zero values. Empty and wholly unmeasured journals no longer claim complete coverage. Invalid calendar dates are rejected.
- Journal entries expose source snapshot IDs and fingerprints; new guest records retain the source fingerprint. Local guest storage remains editable and is not an immutable evidence ledger.
- Ledger claims without an HTTPS source URL and citation are withheld from the active ledger; archived research is retained. Supplied sources are explicitly marked **not independently verified**. This gate tests presence/safety, not DOI resolution, APA correctness or scientific truth. Static research documents still require source-by-source review.

## Deterministic checks

Use Python 3.12 (as in `.python-version`) and Node.js 22. Install Python dependencies from `requirements.txt` into an isolated environment. No production credentials or patient data are used by these checks.

```sh
python scripts/render_inventory.py
python scripts/check_api.py
node scripts/check_guest_journal.mjs
node scripts/check_navigation.mjs
node scripts/check_provenance.mjs
node scripts/check_diet_companion.mjs
python -m compileall -q mohim app.py alembic
```

- API check: in-memory SQLite plus synthetic USDA transport; search, sync/deduplication, mismatched record rejection, raw-payload hash, source snapshot linkage, 50g scaling, true zero/partial coverage, date/portion rejection, account isolation, CSRF and cross-origin rejection, health and inventory serving.
- Guest check: day isolation, source fingerprint retention, mixed units, missing versus zero, invalid dates/portions and partial energy.
- Navigation check: all 17 retained/requested selections, fallback behavior, RTL label direction and accepted number locales.
- Provenance check: missing citations and unsafe URLs withheld; provided sources never upgraded to validated.

Baseline reproduction: the recovered guest journal returned `status: complete` for an empty date. This candidate returns `no_entries`; journals with logged foods but no usable nutrients return `partial`.

## Not established by these checks

Live USDA availability/credentials and real record semantics; PostgreSQL migrations and production concurrency; account enrollment, MFA/recovery and cross-browser persistence; full EN/ES browser acceptance; screen-reader, keyboard, mobile and RTL layout acceptance; native-speaker translation review; offline/service-worker behavior; validity of scientific claims, DOI/source resolution and APA 7 correctness. Do not treat a READY build or these fixture checks as completion of those release gates.

## Rights and safety

The existing Apache-2.0 LICENSE is unchanged. No ownership, revocation or relicensing claim is made. Obtain an ownership and third-party-rights review before a release or redistribution. Patient-specific advice, diagnoses and patient-data collection are outside this research candidate. Public guest/account threat-model and retention decisions remain unresolved. Do not copy production database credentials into a preview for testing; provide isolated non-patient test resources through the existing configuration process.
