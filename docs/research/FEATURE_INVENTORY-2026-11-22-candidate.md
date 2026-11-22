# Nourish Atlas — Feature Source-of-Truth Register

**Baseline:** 2026-11-22. **Classification:** candidate; not production verified. **Repository:** https://github.com/philosophernurse/NUTRITION-ATLAS-DE-NUTRICION

## Evidence and governance
- Main branch observed: `README.md` and `LICENSE` only. README contains prototype JavaScript, not a deployable source tree. The existing LICENSE is Apache 2.0.
- PR #1 adds `COPYRIGHT.md` but was open and unmerged when inspected.
- GitHub write attempt to create a review branch returned HTTP 403; **no repository changes were made**.
- This static preview is isolated from the live Nourish Atlas project. It never connects to, collects or stores patient data.

## Status schema
`specified` = requested/outlined; `prototype` = static demonstration; `reported_issue` = malfunction reported previously; `unverified` = cannot confirm deployed functionality; `validated` = independently tested. **No feature is classified as validated here.**

| Feature | Current status | Next test or build gate |
|---|---|---|
| USDA FoodData Central search/sync and FDC snapshots | reported_issue | API credentials, precise record IDs, response/provenance tests |
| Meal journal, dates, grams/portions, nutrient arithmetic | reported_issue | Account persistence, nutrient coverage and zero-vs-missing tests |
| Daily DRI/RDI comparison and food history | specified | Versioned DRI metadata and individualized assumptions |
| Aguas frescas, horchata, atoles, verdolagas, botanicals | specified | Ingredient/recipe source records, bilingual safety notes |
| BP Today/Trend/Review/Learn; DASH and exercise | specified | Risk/clinical guardrails and longitudinal accuracy tests |
| Inflammation pathways and early/late clinical signs | specified | Evidence grading, timing, organ- and context-specific caveats |
| Breast cancer, mushrooms, food-exercise evidence | specified | APA 7 source reviews, evidence quality and counterevidence |
| Chinese Medicine/Ayurveda crosswalk | specified | Qualified traditional terminology review; no untested equivalence |
| Evidence ledger/DOI/APA 7/MOHIM RDE | specified | Append-only provenance and falsification unit/integration tests |
| Community food programs, social integration, QR codes | specified | Privacy and authorization, platform-specific acceptance tests |
| Optional signup, guest sessions, secure researcher roles | conflicting_specification | Decide public guest vs account boundaries and threat model |
| Multilingual module navigation | prototype | Native-speaker review, full content localization, accessibility |
| Offline/production deployment | unverified | Confirm canonical app/branch, deploy target and health checks |
| Copyright and licensing | unresolved | Obtain rights review; avoid claims that Apache permissions have been revoked |

## Language roadmap
Preview navigation provides selectable labels for **English, Spanish, Dutch, German, French, Cantonese (Traditional Chinese), Japanese, Tagalog, Armenian, Arabic, Persian, Hebrew and Hindi**. These are provisional translations, not certified linguistic reviews. **Nahuatl and Sanskrit** are available as explicit navigation placeholders with English fallback pending qualified translation. **Indian** is not a single language; it is exposed as a selection placeholder until a specific Indian language (e.g., Tamil, Telugu, Bengali, Punjabi, Marathi) is chosen. A separate native-language review must address clinically precise vocabulary.

## Release requirements
1. Resolve the canonical source repository and actual deployment before claiming live integration.
2. Confirm copyright ownership and licensing with counsel before relicensing or distribution. Do not silently replace LICENSE.
3. Preserve existing research versions and evidence state, including contradictory and null results.
4. Audit USDA/FDC usage, snapshots, and traceable nutrient calculations.
5. Complete EN/ES functional and translation tests before extending medical content to other locales.
6. Prohibit patient-specific medical advice, diagnoses, or patient data in a research-only prototype.
7. Run keyboard, screen-reader and right-to-left UI checks; use true localized number/date formats.
8. Require verified source URLs/DOIs and provenance for every scientific/clinical claim.

© 2026 Rene Martinez Rivera, RN, BSN, PHN. All rights reserved for original content in this new candidate inventory, subject to applicable existing third-party rights and licenses.
