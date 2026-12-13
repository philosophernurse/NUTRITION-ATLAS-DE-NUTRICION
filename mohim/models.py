"""Independent staging/research DB schema. NOT the unverified canonical E01-E41."""
from datetime import datetime, timezone
from decimal import Decimal
from sqlalchemy import (
    String, Integer, Boolean, DateTime, ForeignKey, Numeric, Text,
    JSON, UniqueConstraint, Index, CheckConstraint
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


def utcnow():
    return datetime.now(timezone.utc)


class Base(DeclarativeBase):
    pass


class Account(Base):
    __tablename__ = "accounts"
    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(254), unique=True, nullable=False, index=True)
    password_hash: Mapped[str] = mapped_column(Text, nullable=False)
    role: Mapped[str] = mapped_column(String(20), nullable=False)
    mfa_secret_encrypted: Mapped[str] = mapped_column(Text, nullable=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    failed_logins: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    last_totp_counter: Mapped[int | None] = mapped_column(Integer)
    locked_until: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)
    __table_args__ = (CheckConstraint("role IN ('admin','researcher','reviewer','patient','member','guest')", name="account_role_allowed"),)


class LoginSession(Base):
    __tablename__ = "login_sessions"
    id: Mapped[int] = mapped_column(primary_key=True)
    account_id: Mapped[int] = mapped_column(ForeignKey("accounts.id", ondelete="CASCADE"), index=True)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True, nullable=False)
    csrf_token: Mapped[str] = mapped_column(String(90), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    account: Mapped[Account] = relationship()


class FoodSnapshot(Base):
    __tablename__ = "food_snapshots"
    id: Mapped[int] = mapped_column(primary_key=True)
    fdc_id: Mapped[int] = mapped_column(Integer, nullable=False, index=True)
    description: Mapped[str] = mapped_column(Text, nullable=False)
    data_type: Mapped[str] = mapped_column(String(80), nullable=False)
    publication_date: Mapped[str | None] = mapped_column(String(32))
    source: Mapped[str] = mapped_column(String(50), default="USDA_FDC_API", nullable=False)
    payload_sha256: Mapped[str] = mapped_column(String(64), nullable=False)
    payload_json: Mapped[dict] = mapped_column(JSON, nullable=False)
    fetched_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)
    __table_args__ = (UniqueConstraint("fdc_id", "payload_sha256", name="uniq_fdc_payload"),)


class FoodNutrient(Base):
    __tablename__ = "food_nutrients"
    id: Mapped[int] = mapped_column(primary_key=True)
    snapshot_id: Mapped[int] = mapped_column(ForeignKey("food_snapshots.id", ondelete="RESTRICT"), nullable=False, index=True)
    nutrient_id: Mapped[int] = mapped_column(Integer, nullable=False)
    name: Mapped[str] = mapped_column(String(240), nullable=False)
    unit: Mapped[str] = mapped_column(String(32), nullable=False)
    amount_per_100g: Mapped[Decimal] = mapped_column(Numeric(18, 6), nullable=False)
    __table_args__ = (UniqueConstraint("snapshot_id", "nutrient_id", name="uniq_snapshot_nutrient"),)


class FoodAlias(Base):
    __tablename__ = "food_aliases"
    id: Mapped[int] = mapped_column(primary_key=True)
    internal_id: Mapped[str] = mapped_column(String(80), unique=True, nullable=False)
    name_en: Mapped[str] = mapped_column(String(200), nullable=False)
    name_es: Mapped[str] = mapped_column(String(200), nullable=False)
    expected_fdc_id: Mapped[int | None] = mapped_column(Integer)
    verification_state: Mapped[str] = mapped_column(String(32), default="pending", nullable=False)
    __table_args__ = (CheckConstraint("verification_state IN ('pending','verified','rejected')", name="food_alias_state"),)


class IntakeEntry(Base):
    __tablename__ = "intake_entries"
    id: Mapped[int] = mapped_column(primary_key=True)
    account_id: Mapped[int] = mapped_column(ForeignKey("accounts.id", ondelete="RESTRICT"), nullable=False, index=True)
    snapshot_id: Mapped[int] = mapped_column(ForeignKey("food_snapshots.id", ondelete="RESTRICT"), nullable=False)
    grams: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)
    eaten_on: Mapped[str] = mapped_column(String(10), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)
    __table_args__ = (CheckConstraint("grams > 0 AND grams <= 5000", name="valid_grams"),)


class USDARequestEvent(Base):
    __tablename__ = "usda_request_events"
    id: Mapped[int] = mapped_column(primary_key=True)
    actor_id: Mapped[int | None] = mapped_column(ForeignKey("accounts.id", ondelete="SET NULL"))
    fdc_id: Mapped[int | None] = mapped_column(Integer)
    operation: Mapped[str] = mapped_column(String(40), nullable=False)
    outcome: Mapped[str] = mapped_column(String(30), nullable=False)
    response_status: Mapped[int | None] = mapped_column(Integer)
    upstream_remaining: Mapped[int | None] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)


class AuditEvent(Base):
    __tablename__ = "audit_events"
    id: Mapped[int] = mapped_column(primary_key=True)
    actor_id: Mapped[int | None] = mapped_column(ForeignKey("accounts.id", ondelete="SET NULL"))
    operation: Mapped[str] = mapped_column(String(80), nullable=False)
    resource: Mapped[str] = mapped_column(String(80), nullable=False)
    reference: Mapped[str | None] = mapped_column(String(120))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)


class EvidenceEntry(Base):
    __tablename__ = "evidence_entries"
    id: Mapped[int] = mapped_column(primary_key=True)
    source_id: Mapped[str] = mapped_column(String(100), unique=True, nullable=False)
    topic: Mapped[str] = mapped_column(String(140), nullable=False)
    claim: Mapped[dict] = mapped_column(JSON, nullable=False)
    state: Mapped[str] = mapped_column(Text, nullable=False)
    source_url: Mapped[str | None] = mapped_column(Text)
    full_record: Mapped[dict] = mapped_column(JSON, nullable=False)
    reviewed_for_clinical_use: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)


class ConditionContext(Base):
    __tablename__ = "condition_contexts"
    id: Mapped[int] = mapped_column(primary_key=True)
    source_id: Mapped[str] = mapped_column(String(100), unique=True, nullable=False)
    label: Mapped[dict] = mapped_column(JSON, nullable=False)
    priorities: Mapped[dict | list] = mapped_column(JSON, nullable=False)
    guardrail: Mapped[dict | str] = mapped_column(JSON, nullable=False)
    reviewed_for_clinical_use: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)


class SchemaContract(Base):
    __tablename__ = "schema_contracts"
    id: Mapped[int] = mapped_column(primary_key=True)
    version: Mapped[str] = mapped_column(String(30), unique=True, nullable=False)
    designation: Mapped[str] = mapped_column(String(150), nullable=False)
    status: Mapped[str] = mapped_column(String(50), nullable=False)
    decision_state: Mapped[dict] = mapped_column(JSON, nullable=False)
    source_digest: Mapped[str | None] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)