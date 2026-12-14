"""Independent research staging schema, not canonical E01–E41.

Revision ID: 0001_staging
Revises:
Create Date: 2026-11-03
"""
from alembic import op
from sqlalchemy import text
from mohim.models import Base
revision = "0001_staging"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    connection = op.get_bind()
    Base.metadata.create_all(bind=connection, checkfirst=True)
    # Immutable audit / USDA provenance at the database level, not only in API code.
    if connection.dialect.name == "postgresql":
        connection.execute(text("""
        CREATE OR REPLACE FUNCTION mohim_reject_provenance_mutation()
        RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN RAISE EXCEPTION 'Immutable research provenance: updates/deletes prohibited'; END
        $$;
        """))
        for table in ("food_snapshots", "food_nutrients", "audit_events", "usda_request_events"):
            connection.execute(text(f"CREATE TRIGGER immut_{table} BEFORE UPDATE OR DELETE ON {table} FOR EACH ROW EXECUTE FUNCTION mohim_reject_provenance_mutation()"))


def downgrade():
    # This destroys records and is not suitable as an automated production rollback.
    raise RuntimeError("Destructive downgrade disabled; restore from a verified backup instead")