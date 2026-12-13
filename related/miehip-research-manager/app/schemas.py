import uuid
from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.enums import Dimension, Zone


class ORMModel(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class StudyCreate(BaseModel):
    name: str = Field(min_length=1, max_length=200)
    site_code: str = Field(min_length=1, max_length=50)
    description: str | None = None


class StudyRead(ORMModel):
    id: uuid.UUID
    name: str
    site_code: str
    description: str | None
    created_at: datetime


class ParticipantCreate(BaseModel):
    study_id: uuid.UUID
    participant_code: str = Field(min_length=1, max_length=80)


class ParticipantRead(ORMModel):
    id: uuid.UUID
    study_id: uuid.UUID
    participant_code: str
    status: str
    created_at: datetime


class DimensionRecordCreate(BaseModel):
    participant_id: uuid.UUID
    dimension: Dimension
    qs: Decimal = Field(ge=0, le=1)
    qcs: Decimal = Field(ge=0, le=1)
    mw: Decimal = Field(ge=0, le=1)
    crs: Decimal | None = Field(default=None, ge=0, le=1)
    rw: Decimal | None = Field(default=None, ge=Decimal("0.80"), le=Decimal("1.20"))
    tension_flag: int = Field(default=0, ge=0, le=1)
    qcs_peer_review_complete: bool = False

    @model_validator(mode="after")
    def validate_reflexivity_input(self) -> "DimensionRecordCreate":
        if (self.crs is None) == (self.rw is None):
            raise ValueError("Provide exactly one of crs or rw.")
        return self


class DimensionRecordRead(ORMModel):
    id: uuid.UUID
    participant_id: uuid.UUID
    dimension: Dimension
    qs: Decimal
    qcs: Decimal
    mw: Decimal
    crs: Decimal | None
    rw: Decimal | None
    tension_flag: int
    qcs_peer_review_complete: bool
    created_at: datetime


class ConvergenceRunRead(ORMModel):
    id: uuid.UUID
    dimension_record_id: uuid.UUID
    ci: Decimal
    resolved_rw: Decimal
    zone: Zone
    required_protocol: str
    formula_version: str
    created_at: datetime
