import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, status
from sqlalchemy.orm import Session

from app.database import get_db
from app.schemas import (
    ConvergenceRunRead,
    DimensionRecordCreate,
    DimensionRecordRead,
    ParticipantCreate,
    ParticipantRead,
    StudyCreate,
    StudyRead,
)
from app.service import (
    create_dimension_record,
    create_participant,
    create_study,
    list_participants,
    list_studies,
    run_convergence,
)

router = APIRouter(prefix="/api/v1")
DbSession = Annotated[Session, Depends(get_db)]


@router.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@router.post("/studies", response_model=StudyRead, status_code=status.HTTP_201_CREATED)
def post_study(payload: StudyCreate, db: DbSession) -> StudyRead:
    return create_study(db, payload)


@router.get("/studies", response_model=list[StudyRead])
def get_studies(db: DbSession) -> list[StudyRead]:
    return list_studies(db)


@router.post(
    "/participants",
    response_model=ParticipantRead,
    status_code=status.HTTP_201_CREATED,
)
def post_participant(payload: ParticipantCreate, db: DbSession) -> ParticipantRead:
    return create_participant(db, payload)


@router.get("/participants", response_model=list[ParticipantRead])
def get_participants(
    db: DbSession, study_id: uuid.UUID | None = None
) -> list[ParticipantRead]:
    return list_participants(db, study_id)


@router.post(
    "/dimension-records",
    response_model=DimensionRecordRead,
    status_code=status.HTTP_201_CREATED,
)
def post_dimension_record(
    payload: DimensionRecordCreate, db: DbSession
) -> DimensionRecordRead:
    return create_dimension_record(db, payload)


@router.post(
    "/dimension-records/{record_id}/convergence-runs",
    response_model=ConvergenceRunRead,
    status_code=status.HTTP_201_CREATED,
)
def post_convergence_run(record_id: uuid.UUID, db: DbSession) -> ConvergenceRunRead:
    return run_convergence(db, record_id)
