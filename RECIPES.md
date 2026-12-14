# Traditional recipes / Recetas tradicionales

The complete existing FastAPI application has been restored from its deployed source so this repository can reproduce the application rather than publish its JavaScript-only README as a site. The recovered backend, migrations, dependencies, and existing assets are unchanged. The original README is retained.

The public recipe collection is available at `/static/recipes.html`, linked from the Atlas sidebar and Community page. It supports English and Spanish preparation, accent-insensitive name/ingredient search, category filters, and expandable recipe cards. Ingredient names and safety notes remain in their original English and are identified as such.

`web/recipes.json` contains the first complete JSON object supplied by the user, without changing any recipe content. Trailing pasted documentation and patch text are not executed or imported. Its historical `draft_not_deployed` status is preserved as source metadata; deployment does not imply validation.

All 16 recipes remain drafts pending confirmation: 11 cold beverages, four hot beverages, and one stew. Amounts and servings remain null (unknown, not zero); nutrition remains not calculated. No diary entries, nutrient totals, medical claims, authentication changes, database migrations, or new dependencies are introduced by the recipe feature. Recipe pages are public educational content and do not require an account.

## Deployment

The application uses the existing `vercel.json` FastAPI configuration and `requirements.txt`. Runtime settings and credentials must be configured in the deployment environment, never committed. Production configuration is validated by `mohim/config.py`; keep the existing production settings. Do not run migrations merely to publish recipes.

Only Production has runtime variables configured in the connected project. Recipe UI preview verification therefore uses a static Build Output artifact of the exact committed `web/` assets. It does not exercise authentication, database, or USDA endpoints. Production uses the complete unchanged backend and existing environment, not the static preview artifact.

## Verification

The integration was checked for JSON equality with the supplied collection, all 16 unique IDs, preserved null amounts/servings, unchanged nutrition status and safety notes, and byte equality of all recovered existing files except the two navigation additions. JavaScript and Python syntax were checked. A focused DOM reproduction exercised initial rendering, category counts, accent-insensitive search, no results, EN/ES switching, offline failure, unknown nutrition, safety text, and safe text-only rendering.
