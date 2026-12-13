import csv
from decimal import Decimal, InvalidOperation
from pathlib import Path
from typing import Annotated

import typer

from app.convergence import (
    ConvergenceInput,
    ConvergenceValidationError,
    calculate_convergence,
)

app = typer.Typer(no_args_is_help=True, help="MIEHIP v2.0 Convergence Engine CLI.")


def _decimal(value: str, field: str) -> Decimal:
    try:
        return Decimal(value)
    except InvalidOperation as exc:
        raise typer.BadParameter(f"{field} must be numeric.") from exc


@app.command()
def calculate(
    qs: Annotated[str, typer.Option(help="Normalized philosopher-scale score, 0–1.")],
    qcs: Annotated[str, typer.Option(help="Qualitative Coherence Score, 0–1.")],
    mw: Annotated[str, typer.Option(help="MMIM module weight, 0–1.")],
    tension_flag: Annotated[int, typer.Option(help="Tension flag: 0 or 1.")] = 0,
    crs: Annotated[str | None, typer.Option(help="Composite Reflexivity Score, 0–1.")] = None,
    rw: Annotated[str | None, typer.Option(help="Direct Reflexivity Weight, 0.80–1.20.")] = None,
) -> None:
    """Calculate one dimension-level Convergence Index."""

    try:
        result = calculate_convergence(
            ConvergenceInput(
                qs=_decimal(qs, "qs"),
                qcs=_decimal(qcs, "qcs"),
                mw=_decimal(mw, "mw"),
                crs=_decimal(crs, "crs") if crs is not None else None,
                rw=_decimal(rw, "rw") if rw is not None else None,
                tension_flag=tension_flag,
            )
        )
    except ConvergenceValidationError as exc:
        raise typer.BadParameter(str(exc)) from exc

    typer.echo(f"CI: {result.ci}")
    typer.echo(f"RW: {result.rw}")
    typer.echo(f"Zone: {result.zone.value}")
    typer.echo(f"Action: {result.required_protocol}")


@app.command()
def batch(
    input_csv: Annotated[Path, typer.Argument(exists=True, dir_okay=False)],
    output: Annotated[Path, typer.Option("--output", "-o")],
) -> None:
    """Calculate Convergence Indices for a CSV file."""

    required = {
        "participant_code",
        "dimension",
        "qs",
        "qcs",
        "mw",
        "crs",
        "tension_flag",
    }
    with input_csv.open(newline="", encoding="utf-8-sig") as source:
        reader = csv.DictReader(source)
        missing = required - set(reader.fieldnames or [])
        if missing:
            raise typer.BadParameter(f"Missing CSV columns: {', '.join(sorted(missing))}")
        rows = list(reader)

    output.parent.mkdir(parents=True, exist_ok=True)
    fieldnames = list(rows[0].keys()) + ["rw", "ci", "zone", "required_protocol"] if rows else []
    with output.open("w", newline="", encoding="utf-8") as target:
        writer = csv.DictWriter(target, fieldnames=fieldnames)
        writer.writeheader()
        for line_number, row in enumerate(rows, start=2):
            try:
                result = calculate_convergence(
                    ConvergenceInput(
                        qs=_decimal(row["qs"], "qs"),
                        qcs=_decimal(row["qcs"], "qcs"),
                        mw=_decimal(row["mw"], "mw"),
                        crs=_decimal(row["crs"], "crs"),
                        tension_flag=int(row["tension_flag"]),
                    )
                )
            except (ConvergenceValidationError, ValueError) as exc:
                raise typer.BadParameter(f"CSV line {line_number}: {exc}") from exc
            writer.writerow(
                {
                    **row,
                    "rw": result.rw,
                    "ci": result.ci,
                    "zone": result.zone.value,
                    "required_protocol": result.required_protocol,
                }
            )
    typer.echo(f"Wrote {len(rows)} result(s) to {output}")


if __name__ == "__main__":
    app()
