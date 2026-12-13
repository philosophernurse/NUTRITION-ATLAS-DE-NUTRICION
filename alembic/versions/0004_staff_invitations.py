"""Create staff invitation tables defined in mohim/invitations.py; revision: 0004_staff_invitations

Added during the 2026-12-12 consolidation. Before this revision no migration
created `account_invitations` or `registration_enrollments` (they use a separate
declarative base), so admin invitations failed on a freshly migrated PostgreSQL
database with `relation "account_invitations" does not exist`.

Idempotent: checkfirst=True leaves tables alone if a live database already has them.
"""
from alembic import op
import sqlalchemy as sa

revision = "0004_staff_invitations"
down_revision = "0003_account_recovery"
branch_labels = None
depends_on = None


def upgrade():
    from mohim.invitations import InvitationBase
    bind = op.get_bind()
    md = sa.MetaData()
    # Reflect the referenced table so the foreign keys resolve in one metadata.
    sa.Table("accounts", md, autoload_with=bind)
    tables = [t.to_metadata(md) for t in InvitationBase.metadata.sorted_tables]
    md.create_all(bind=bind, tables=tables, checkfirst=True)


def downgrade():
    raise RuntimeError("Destructive invitation-table rollback requires explicit approval.")
