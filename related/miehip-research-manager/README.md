# MIEHIP Research Manager

FastAPI/PostgreSQL project plus a command-line prototype for the MIEHIP v2.0
Convergence Engine.

## Implemented

- Studies and anonymized participants
- Nine moral-dimension records per participant
- Validated QS, QCS, MW, CRS/RW, and tension-flag inputs
- Official CI formula and Green/Yellow/Red routing
- Immutable convergence runs
- Audit-event records
- CSV batch-processing CLI
- PostgreSQL, Alembic, Docker Compose, and tests

## Formula

```text
CI = [(QS × 0.40) + (QCS × 0.40) + (MW × 0.20)] × RW × (1 − 0.15 × TF)
RW = 0.80 + (CRS × 0.40)
```

Zones:

- Green: CI >= 0.72
- Yellow: 0.45 <= CI < 0.72
- Red: CI < 0.45

All QS, QCS, MW, and CRS values use the inclusive range 0–1. RW uses 0.80–1.20.
TF must be 0 or 1.

## Run with Docker

```bash
cp .env.example .env   # then set MIEHIP_API_TOKEN and POSTGRES_PASSWORD
docker compose up --build
```

Open `http://localhost:8000/docs`. Ports are bound to this machine only (127.0.0.1).
Every route except `/api/v1/health` needs `Authorization: Bearer <MIEHIP_API_TOKEN>`;
with no token set the API refuses requests. The token is one shared credential, not
per-study access control, so keep the service off public networks.

## Run locally

```bash
python -m venv .venv
source .venv/bin/activate
pip install -e ".[dev]"
cp .env.example .env
docker compose up -d db
alembic upgrade head
uvicorn app.main:app --reload
```

## CLI prototype

Single calculation:

```bash
miehip calculate --qs 0.82 --qcs 0.74 --mw 0.90 --crs 0.75 --tension-flag 0
```

Batch CSV:

```bash
miehip batch examples/convergence_input.csv --output convergence_output.csv
```

Required CSV columns:

```text
participant_code,dimension,qs,qcs,mw,crs,tension_flag
```

## Tests

```bash
pytest
ruff check .
```

## Production notes

Add authentication, field-level authorization, encrypted object storage for source
documents, IRB-specific retention rules, and managed secrets before handling real
participant data.
