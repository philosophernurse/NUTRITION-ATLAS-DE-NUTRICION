from dataclasses import dataclass
from decimal import Decimal, ROUND_HALF_UP

from app.enums import Zone

ZERO = Decimal("0")
ONE = Decimal("1")
RW_MIN = Decimal("0.80")
RW_MAX = Decimal("1.20")


class ConvergenceValidationError(ValueError):
    """Raised when Convergence Engine inputs violate protocol constraints."""


@dataclass(frozen=True, slots=True)
class ConvergenceInput:
    qs: Decimal
    qcs: Decimal
    mw: Decimal
    tension_flag: int
    crs: Decimal | None = None
    rw: Decimal | None = None

    def resolved_rw(self) -> Decimal:
        if (self.crs is None) == (self.rw is None):
            raise ConvergenceValidationError("Provide exactly one of crs or rw.")

        if self.crs is not None:
            _validate_unit_interval("crs", self.crs)
            return RW_MIN + (self.crs * Decimal("0.40"))

        assert self.rw is not None
        if not RW_MIN <= self.rw <= RW_MAX:
            raise ConvergenceValidationError("rw must be between 0.80 and 1.20.")
        return self.rw


@dataclass(frozen=True, slots=True)
class ConvergenceResult:
    ci: Decimal
    rw: Decimal
    zone: Zone
    required_protocol: str


def _validate_unit_interval(name: str, value: Decimal) -> None:
    if not ZERO <= value <= ONE:
        raise ConvergenceValidationError(f"{name} must be between 0 and 1.")


def classify_zone(ci: Decimal) -> tuple[Zone, str]:
    if ci >= Decimal("0.72"):
        return Zone.GREEN, "Proceed to MSE with high confidence"
    if ci >= Decimal("0.45"):
        return Zone.YELLOW, "Initiate Partial Convergence Elaboration (PCE)"
    return Zone.RED, "Initiate Divergence Deep-Dive (DDD)"


def calculate_convergence(data: ConvergenceInput) -> ConvergenceResult:
    """Calculate a dimension-level MIEHIP v2.0 Convergence Index."""

    _validate_unit_interval("qs", data.qs)
    _validate_unit_interval("qcs", data.qcs)
    _validate_unit_interval("mw", data.mw)
    if data.tension_flag not in (0, 1):
        raise ConvergenceValidationError("tension_flag must be 0 or 1.")

    rw = data.resolved_rw()
    weighted_base = (
        data.qs * Decimal("0.40")
        + data.qcs * Decimal("0.40")
        + data.mw * Decimal("0.20")
    )
    tension_multiplier = ONE - (Decimal("0.15") * data.tension_flag)
    ci = (weighted_base * rw * tension_multiplier).quantize(
        Decimal("0.0001"), rounding=ROUND_HALF_UP
    )
    zone, protocol = classify_zone(ci)
    return ConvergenceResult(ci=ci, rw=rw, zone=zone, required_protocol=protocol)
