from alembic import op
from sqlalchemy import String,Text
revision="0002_evidence_state_text"
down_revision="0001_staging"
branch_labels=None
depends_on=None
def upgrade():
    op.alter_column("evidence_entries","state",existing_type=String(70),type_=Text(),existing_nullable=False)
def downgrade():
    raise RuntimeError("Lossy evidence-state narrowing prohibited")
