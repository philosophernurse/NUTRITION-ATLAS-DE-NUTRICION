"""Nourish Atlas recovery schema; revision: 0003_account_recovery"""
from alembic import op
import sqlalchemy as sa
revision="0003_account_recovery"
down_revision="0002_evidence_state_text"
branch_labels=None
depends_on=None
def upgrade():
    op.create_table("password_reset_requests",sa.Column("id",sa.Integer,primary_key=True),sa.Column("account_id",sa.Integer,sa.ForeignKey("accounts.id",ondelete="CASCADE"),nullable=False),sa.Column("token_hash",sa.String(64),nullable=False,unique=True),sa.Column("created_at",sa.DateTime(timezone=True),nullable=False,server_default=sa.text("now()")),sa.Column("expires_at",sa.DateTime(timezone=True),nullable=False),sa.Column("used_at",sa.DateTime(timezone=True)))
    op.create_index("ix_password_reset_requests_account_id","password_reset_requests",["account_id"])
    op.create_table("recovery_request_attempts",sa.Column("id",sa.Integer,primary_key=True),sa.Column("subject_hash",sa.String(64),nullable=False),sa.Column("created_at",sa.DateTime(timezone=True),nullable=False,server_default=sa.text("now()")))
    op.create_index("ix_recovery_request_attempts_subject_hash","recovery_request_attempts",["subject_hash"])
    op.create_table("mfa_recovery_codes",sa.Column("id",sa.Integer,primary_key=True),sa.Column("account_id",sa.Integer,sa.ForeignKey("accounts.id",ondelete="CASCADE"),nullable=False),sa.Column("code_hash",sa.String(64),nullable=False,unique=True),sa.Column("created_at",sa.DateTime(timezone=True),nullable=False,server_default=sa.text("now()")),sa.Column("used_at",sa.DateTime(timezone=True)))
    op.create_index("ix_mfa_recovery_codes_account_id","mfa_recovery_codes",["account_id"])
def downgrade():
    raise RuntimeError("Destructive recovery-table rollback requires explicit approval.")
