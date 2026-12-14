"""Initial schema."""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None

dimension_enum = postgresql.ENUM(
    "MD_1", "MD_2", "MD_3", "MD_4", "MD_5", "MD_6", "MD_7", "MD_8", "MD_9",
    name="dimension",
    create_type=False,  # created explicitly in upgrade(); tables must not create it again
)
zone_enum = postgresql.ENUM("GREEN", "YELLOW", "RED", name="zone", create_type=False)


def upgrade() -> None:
    dimension_enum.create(op.get_bind(), checkfirst=True)
    zone_enum.create(op.get_bind(), checkfirst=True)

    op.create_table(
        "studies",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("name", sa.String(200), nullable=False),
        sa.Column("site_code", sa.String(50), nullable=False, unique=True),
        sa.Column("description", sa.Text()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.create_table(
        "participants",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("study_id", sa.Uuid(), sa.ForeignKey("studies.id"), nullable=False),
        sa.Column("participant_code", sa.String(80), nullable=False),
        sa.Column("status", sa.String(40), nullable=False, server_default="active"),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.UniqueConstraint("study_id", "participant_code"),
    )
    op.create_table(
        "dimension_records",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("participant_id", sa.Uuid(), sa.ForeignKey("participants.id"), nullable=False),
        sa.Column("dimension", dimension_enum, nullable=False),
        sa.Column("qs", sa.Numeric(6, 5), nullable=False),
        sa.Column("qcs", sa.Numeric(6, 5), nullable=False),
        sa.Column("mw", sa.Numeric(6, 5), nullable=False),
        sa.Column("crs", sa.Numeric(6, 5)),
        sa.Column("rw", sa.Numeric(6, 5)),
        sa.Column("tension_flag", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("qcs_peer_review_complete", sa.Boolean(), nullable=False, server_default=sa.false()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.UniqueConstraint("participant_id", "dimension"),
    )
    op.create_table(
        "convergence_runs",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("dimension_record_id", sa.Uuid(), sa.ForeignKey("dimension_records.id"), nullable=False),
        sa.Column("ci", sa.Numeric(7, 4), nullable=False),
        sa.Column("resolved_rw", sa.Numeric(6, 5), nullable=False),
        sa.Column("zone", zone_enum, nullable=False),
        sa.Column("required_protocol", sa.String(160), nullable=False),
        sa.Column("formula_version", sa.String(20), nullable=False, server_default="2.0.1"),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.create_table(
        "audit_events",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("entity_type", sa.String(60), nullable=False),
        sa.Column("entity_id", sa.String(80), nullable=False),
        sa.Column("action", sa.String(80), nullable=False),
        sa.Column("detail", sa.Text()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )


def downgrade() -> None:
    op.drop_table("audit_events")
    op.drop_table("convergence_runs")
    op.drop_table("dimension_records")
    op.drop_table("participants")
    op.drop_table("studies")
    zone_enum.drop(op.get_bind(), checkfirst=True)
    dimension_enum.drop(op.get_bind(), checkfirst=True)
