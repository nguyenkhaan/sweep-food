"""Read-only FEFO balances shared by meal proposals and shopping projections."""
from collections import defaultdict
from collections.abc import Iterable
from dataclasses import dataclass, replace
from datetime import UTC, datetime
from decimal import ROUND_FLOOR, Decimal, InvalidOperation

from AI.kitchen_measures import gram_factor


@dataclass(frozen=True, slots=True)
class Stock:
    code: str
    unit: str
    quantity: float
    expires_at: datetime | None
    name: str = ""
    hours_to_expire: float = 999.0

    def usable_at(self, at: datetime) -> bool:
        return self.expires_at is None or self.expires_at > at


def normalized_amount(value: object, unit: str, rounding: str, code: str) -> tuple[str, int] | None:
    """Integer thousandths in a common unit; never assume an ingredient density."""
    try:
        amount = Decimal(str(value))
        if not amount.is_finite() or amount <= 0:
            return None
        unit = unit.upper()
        factor = gram_factor(unit, code)
        if factor is not None:
            unit, amount = "GRAM", amount * Decimal(str(factor))
        elif unit == "LITER":
            unit, amount = "ML", amount * 1000
        n = int((amount * 1000).to_integral_value(rounding=rounding))
        return (unit, n) if n > 0 else None
    except (InvalidOperation, ValueError, TypeError, OverflowError):
        return None


@dataclass(slots=True)
class _Balance:
    batch: Stock
    remaining: int


class ProjectedPantry:
    def __init__(self, stock: Iterable[Stock]) -> None:
        self._balances: dict[tuple[str, str], list[_Balance]] = defaultdict(list)
        last = datetime.max.replace(tzinfo=UTC)
        for batch in sorted(stock, key=lambda b: b.expires_at or last):
            parsed = normalized_amount(batch.quantity, batch.unit, ROUND_FLOOR, batch.code)
            if parsed is not None:
                unit, amount = parsed
                self._balances[batch.code, unit].append(_Balance(batch, amount))

    def allocate(self, at: datetime, key: tuple[str, str], needed: int) -> int:
        """Consume from this projection only; return the amount covered, not the shortfall."""
        left = needed
        for balance in self._balances.get(key, ()):
            if balance.remaining and balance.batch.usable_at(at):
                used = min(left, balance.remaining)
                balance.remaining -= used
                left -= used
                if not left:
                    break
        return needed - left

    def remaining_stock(self, at: datetime) -> list[Stock]:
        return [replace(b.batch, unit=unit, quantity=b.remaining / 1000)
                for (_, unit), balances in self._balances.items() for b in balances
                if b.remaining and b.batch.usable_at(at)]
