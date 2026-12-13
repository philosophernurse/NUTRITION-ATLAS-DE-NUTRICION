import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import DateTime, Enum, ForeignKey, Numeric, String, Text, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.database import Base
from app.enums import Dimension, Zone


class TimestampMixin:
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )


class Study(TimestampMixin, Base):
    __tablename__ = "studies"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)
    name: Mapped[str] = mapped_column(String(200), nullable=False)
    site_code: Mapped[str] = mapped_column(String(50), nullable=False, unique=True)
    description: Mapped[str | None] = mapped_column(Text)

    participants: Mapped[list["Participant"]] = relationship(
        back_populates="study", cascade="all, delete-orphan"
    )


class Participant(TimestampMixin, Base):
    __tablename__ = "participants"
    __table_args__ = (UniqueConstraint("study_id", "participant_code"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)
    study_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("studies.id"), nullable=False)
    participant_code: Mapped[str] = mapped_column(String(80), nullable=False)
    status: Mapped[str] = mapped_column(String(40), default="active", nullable=False)

    study: Mapped[Study] = relationship(back_populates="participants")
    dimensions: Mapped[list["DimensionRecord"]] = relationship(
        back_populates="participant", cascade="all, delete-orphan"
    )


class DimensionRecord(TimestampMixin, Base):
    __tablename__ = "dimension_records"
    __table_args__ = (UniqueConstraint("participant_id", "dimension"),)

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)
    participant_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("participants.id"), nullable=False
    )
    dimension: Mapped[Dimension] = mapped_column(Enum(Dimension), nullable=False)
    qs: Mapped[Decimal] = mapped_column(Numeric(6, 5), nullable=False)
    qcs: Mapped[Decimal] = mapped_column(Numeric(6, 5), nullable=False)
    mw: Mapped[Decimal] = mapped_column(Numeric(6, 5), nullable=False)
    crs: Mapped[Decimal | None] = mapped_column(Numeric(6, 5))
    rw: Mapped[Decimal | None] = mapped_column(Numeric(6, 5))
    tension_flag: Mapped[int] = mapped_column(nullable=False, default=0)
    qcs_peer_review_complete: Mapped[bool] = mapped_column(nullable=False, default=False)

    participant: Mapped[Participant] = relationship(back_populates="dimensions")
    runs: Mapped[list["ConvergenceRun"]] = relationship(
        back_populates="dimension_record", cascade="all, delete-orphan"
    )


class ConvergenceRun(Base):
    __tablename__ = "convergence_runs"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)
    dimension_record_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("dimension_records.id"), nullable=False
    )
    ci: Mapped[Decimal] = mapped_column(Numeric(7, 4), nullable=False)
    resolved_rw: Mapped[Decimal] = mapped_column(Numeric(6, 5), nullable=False)
    zone: Mapped[Zone] = mapped_column(Enum(Zone), nullable=False)
    required_protocol: Mapped[str] = mapped_column(String(160), nullable=False)
    formula_version: Mapped[str] = mapped_column(String(20), default="2.0.1", nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )

    dimension_record: Mapped[DimensionRecord] = relationship(back_populates="runs")


class AuditEvent(Base):
    __tablename__ = "audit_events"

    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=uuid.uuid4)
    entity_type: Mapped[str] = mapped_column(String(60), nullable=False)
    entity_id: Mapped[str] = mapped_column(String(80), nullable=False)
    action: Mapped[str] = mapped_column(String(80), nullable=False)
    detail: Mapped[str | None] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), nullable=False
    )
