from decimal import Decimal

import pytest

from app.convergence import (
    ConvergenceInput,
    ConvergenceValidationError,
    calculate_convergence,
)
from app.enums import Zone


def test_green_zone_without_tension() -> None:
    result = calculate_convergence(
        ConvergenceInput(
            qs=Decimal("0.90"),
            qcs=Decimal("0.90"),
            mw=Decimal("0.90"),
            crs=Decimal("0.50"),
            tension_flag=0,
        )
    )
    assert result.rw == Decimal("1.0000")
    assert result.ci == Decimal("0.9000")
    assert result.zone is Zone.GREEN


def test_tension_penalty_is_applied() -> None:
    result = calculate_convergence(
        ConvergenceInput(
            qs=Decimal("0.60"),
            qcs=Decimal("0.60"),
            mw=Decimal("0.60"),
            crs=Decimal("0.50"),
            tension_flag=1,
        )
    )
    assert result.ci == Decimal("0.5100")
    assert result.zone is Zone.YELLOW


def test_red_zone() -> None:
    result = calculate_convergence(
        ConvergenceInput(
            qs=Decimal("0.30"),
            qcs=Decimal("0.30"),
            mw=Decimal("0.30"),
            rw=Decimal("0.80"),
            tension_flag=1,
        )
    )
    assert result.ci == Decimal("0.2040")
    assert result.zone is Zone.RED


@pytest.mark.parametrize("field", ["qs", "qcs", "mw"])
def test_unit_interval_validation(field: str) -> None:
    values = {
        "qs": Decimal("0.5"),
        "qcs": Decimal("0.5"),
        "mw": Decimal("0.5"),
    }
    values[field] = Decimal("1.1")
    with pytest.raises(ConvergenceValidationError):
        calculate_convergence(
            ConvergenceInput(**values, crs=Decimal("0.5"), tension_flag=0)
        )


def test_requires_exactly_one_reflexivity_input() -> None:
    with pytest.raises(ConvergenceValidationError):
        calculate_convergence(
            ConvergenceInput(
                qs=Decimal("0.5"),
                qcs=Decimal("0.5"),
                mw=Decimal("0.5"),
                tension_flag=0,
            )
        )
