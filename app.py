from mohim.safe_logging import install_safe_logging

install_safe_logging()

import os

from mohim.preview_static import create_preview_app, should_use


def _build_app():
    if should_use(os.environ):
        # Vercel preview without a database: serve public web files only (see mohim/preview_static.py).
        return create_preview_app()

    from mohim.main import app as main_app
    from mohim.invitations import install_invitation_routes
    from mohim.intake_energy import install_intake_energy_route
    from mohim.public_access import install_public_access
    from mohim.nutrient_guidance import install_nutrient_guidance

    install_invitation_routes(main_app)
    install_intake_energy_route(main_app)
    install_public_access(main_app)
    install_nutrient_guidance(main_app)
    return main_app


# Vercel's FastAPI detector requires a top-level "app" assignment in this file.
app = _build_app()
