from mohim.safe_logging import install_safe_logging

install_safe_logging()

import os

from mohim.preview_static import create_preview_app, should_use

if should_use(os.environ):
    # Vercel preview without a database: serve public web files only (see mohim/preview_static.py).
    app = create_preview_app()
else:
    from mohim.main import app
    from mohim.invitations import install_invitation_routes

    install_invitation_routes(app)

    from mohim.intake_energy import install_intake_energy_route

    install_intake_energy_route(app)

    from mohim.public_access import install_public_access

    install_public_access(app)

    from mohim.nutrient_guidance import install_nutrient_guidance

    install_nutrient_guidance(app)
