import uuid

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.convergence import ConvergenceInput, calculate_convergence
from app.models import AuditEvent, ConvergenceRun, DimensionRecord, Participant, Study
from app.schemas import DimensionRecordCreate, ParticipantCreate, StudyCreate


def _commit(db: Session) -> None:
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A record with the same unique key already exists.",
        ) from exc


def create_study(db: Session, payload: StudyCreate) -> Study:
    study = Study(**payload.model_dump())
    db.add(study)
    _commit(db)
    db.refresh(study)
    return study


def create_participant(db: Session, payload: ParticipantCreate) -> Participant:
    if db.get(Study, payload.study_id) is None:
        raise HTTPException(status_code=404, detail="Study not found.")
    participant = Participant(**payload.model_dump())
    db.add(participant)
    _commit(db)
    db.refresh(participant)
    return participant


def create_dimension_record(
    db: Session, payload: DimensionRecordCreate
) -> DimensionRecord:
    if db.get(Participant, payload.participant_id) is None:
        raise HTTPException(status_code=404, detail="Participant not found.")
    record = DimensionRecord(**payload.model_dump())
    db.add(record)
    _commit(db)
    db.refresh(record)
    return record


def run_convergence(db: Session, record_id: uuid.UUID) -> ConvergenceRun:
    record = db.get(DimensionRecord, record_id)
    if record is None:
        raise HTTPException(status_code=404, detail="Dimension record not found.")
    if not record.qcs_peer_review_complete:
        raise HTTPException(
            status_code=422,
            detail="QCS peer review must be complete before calculation.",
        )

    result = calculate_convergence(
        ConvergenceInput(
            qs=record.qs,
            qcs=record.qcs,
            mw=record.mw,
            crs=record.crs,
            rw=record.rw,
            tension_flag=record.tension_flag,
        )
    )
    run = ConvergenceRun(
        dimension_record_id=record.id,
        ci=result.ci,
        resolved_rw=result.rw,
        zone=result.zone,
        required_protocol=result.required_protocol,
    )
    db.add(run)
    db.add(
        AuditEvent(
            entity_type="dimension_record",
            entity_id=str(record.id),
            action="convergence_calculated",
            detail=f"CI={result.ci}; zone={result.zone}",
        )
    )
    _commit(db)
    db.refresh(run)
    return run


def list_studies(db: Session) -> list[Study]:
    return list(db.scalars(select(Study).order_by(Study.created_at.desc())))


def list_participants(db: Session, study_id: uuid.UUID | None) -> list[Participant]:
    query = select(Participant).order_by(Participant.created_at.desc())
    if study_id is not None:
        query = query.where(Participant.study_id == study_id)
    return list(db.scalars(query))
