"""Kitchen input units; stock is always persisted in a canonical unit."""

import re
from enum import Enum
from fractions import Fraction
from math import isfinite

from AI.scaling import CHICKEN_EGG_CODE, CHICKEN_EGG_GRAMS


class KitchenUnit(str, Enum):
    TABLESPOON = "TABLESPOON"
    TEASPOON = "TEASPOON"
    FRUIT = "FRUIT"
    ROOT = "ROOT"


# Representative grams per level tablespoon from the catalog recipe rows.
# No general ml-to-g rule: density depends on the ingredient.
_TABLESPOON_G = {
    "6002": 13.6,  # cooking oil
    "13017": 18,  # fish sauce
    "13027": 18,  # oyster sauce
    "12014": 12.6,  # sugar
    "13022": 16,  # soy sauce
    "13021": 19.5,  # chili sauce
    "13026": 12,  # bouillon granules
    "20120": 13.6,  # annatto oil
    "13046": 8,  # tapioca starch
    "13005": 18,  # salt: 6 g per teaspoon
    "20002": 15,  # drinking water
}
# Whole produce, not juice, slices, cloves or packaged products.
_FRUIT_G = {CHICKEN_EGG_CODE: CHICKEN_EGG_GRAMS, "9007": 10, "4005": 110,
           "5003": 60, "4027": 150, "20014": 150, "5046": 10}
_ROOT_G = {"4037": 8, "4039": 150, "4007": 80, "4103": 40, "13003": 30,
           "2014": 120, "4021": 400, "13007": 20}
_GRAMS_BY_UNIT = {
    "PIECE": _FRUIT_G | _ROOT_G,
    "ML": {code: g / 15 for code, g in _TABLESPOON_G.items()},
    "LITER": {code: g * 1000 / 15 for code, g in _TABLESPOON_G.items()},
}


def gram_factor(unit: str, code: str | None) -> float | None:
    if unit == "GRAM":
        return 1
    if unit == "KG":
        return 1000
    factors = _GRAMS_BY_UNIT.get(unit)
    return factors.get(code) if factors and code else None


def canonical_measure(quantity: float, unit: KitchenUnit, code: str | None) -> tuple[float, str]:
    if unit in (KitchenUnit.TABLESPOON, KitchenUnit.TEASPOON):
        grams = _TABLESPOON_G.get(code) if code else None
        if grams is None:
            return quantity * (15 if unit == KitchenUnit.TABLESPOON else 5), "ML"
        return quantity * (grams if unit == KitchenUnit.TABLESPOON else grams / 3), "GRAM"
    grams = (_FRUIT_G if unit == KitchenUnit.FRUIT else _ROOT_G).get(code) if code else None
    return (quantity * grams, "GRAM") if grams is not None else (quantity, "PIECE")


_MEASURE = re.compile(
    r"(?<![\w./,-])(?P<amount>\d+/[1-9]\d*|\d+(?:[.,]\d+)?|nửa|½)\s*"
    r"(?:(?P<tb>(?:muỗng|thìa|muong|thia)\s+canh|tbsp)|"
    r"(?P<ts>(?:muỗng|thìa|muong|thia)\s+(?:cà\s*phê|ca\s*phe)|tsp)|"
    r"(?P<fruit>quả|trái|qua|trai)|(?P<root>củ|cu))\b", re.I,
)


def split_kitchen_measure(text: str) -> tuple[str, float, KitchenUnit] | None:
    """Only consume an explicit prefix or suffix for a single ingredient."""
    text = text.strip()
    match = _MEASURE.search(text)
    if not match or (match.start() and match.end() != len(text)):
        return None
    name = (text[:match.start()] + text[match.end():]).strip()
    if not name or re.search(r"[,;\n/]|\b(?:và|với)\b", name) or _MEASURE.search(name):
        return None
    raw = match['amount'].lower().replace(',', '.')
    try:
        amount = 0.5 if raw in ('nửa', '½') else float(Fraction(raw))
    except OverflowError:
        return None
    if amount <= 0 or not isfinite(amount * 1000):
        return None
    unit = {'tb': KitchenUnit.TABLESPOON, 'ts': KitchenUnit.TEASPOON,
            'fruit': KitchenUnit.FRUIT, 'root': KitchenUnit.ROOT}[match.lastgroup]
    return name, amount, unit
