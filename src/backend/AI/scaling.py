"""Unified culinary scaling, display formatting, and bottom-up nutrition policy."""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from collections.abc import Set as AbstractSet
from dataclasses import dataclass
from decimal import ROUND_HALF_UP, Decimal, InvalidOperation

DRINKING_WATER_CODE = "20002"  # Plain cooking water, not stock or other liquids.
CHICKEN_EGG_CODE = "9001"
CHICKEN_EGG_GRAMS = 55  # Estimated mass of one whole chicken egg in the recipe catalog.
SEASONING_CATEGORY_NAME = "Gia vị, nước chấm"
SEASONING_EXPONENT = 0.7

_COUNT_UNITS = frozenset({"PIECE", "PACK", "OTHER"})
_BIG_UNITS = frozenset({"KG", "LITER"})
_MASS_VOLUME_UNITS = frozenset({"GRAM", "ML"})
_UNKNOWN_CONSUMED_MASS_SOURCES = frozenset({
    "unknown_edible_yield",
    "unknown_retained_wine",
    "unknown_retained_coating",
    "unknown_component_split",
    "unknown_stock_extraction",
    "unmatched_no_nutrition",
})
_VAGUE_UNIT_LABELS = frozenset({
    "",
    "phần ăn",
    "phần",
    "vừa đủ / chút ít",
    "vừa đủ",
    "ít",
    "một ít",
    "chút ít",
    "tùy thích",
})
_UNIT_ALIASES: dict[str, str] = {
    "tsbp": "muỗng canh",
    "tbsp": "muỗng canh",
    "thìa canh": "muỗng canh",
    "tsp": "muỗng cà phê",
    "thìa cà phê": "muỗng cà phê",
    "muỗng cf": "muỗng cà phê",
    "gr": "g",
    "gam": "g",
    "gram": "g",
    "l": "lít",
    "chén / cốc": "chén",
    "trái / quả": "quả",
}
_SPOON_UNITS = frozenset({"muỗng canh", "muỗng cà phê"})
_DISCRETE_SMALL_UNITS = frozenset({"tép", "nhánh", "lá", "cây", "lát"})
_CANONICAL_DISPLAY_LABELS: dict[str, str] = {
    "GRAM": "g",
    "KG": "kg",
    "ML": "ml",
    "LITER": "lít",
    "PIECE": "cái",
    "PACK": "gói",
    "OTHER": "phần",
}
_DIRECT_UNIT_TO_CANONICAL: dict[str, str] = {
    "g": "GRAM",
    "ml": "ML",
    "kg": "KG",
    "lít": "LITER",
}


@dataclass(frozen=True, slots=True)
class VuaDuProfile:
    """Calibrated 1-serving Vietnamese culinary baseline for 'vừa đủ' ingredients."""

    grams_per_serving: Decimal
    display_qty_per_serving: Decimal
    display_unit: str


# Grounded in Vietnamese home-cooking standards (1 muỗng cà phê = 5 ml; 1 muỗng canh = 15 ml).
# Ordered from most specific substring to most general so matching is deterministic.
_VUA_DU_KEYWORD_PROFILES: tuple[tuple[str, VuaDuProfile], ...] = (
    ("hạt nêm chay", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("hạt nêm", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("bột nêm", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("mì chính", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("bột ngọt", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("muối", VuaDuProfile(Decimal(2), Decimal("0.25"), "muỗng cà phê")),
    ("đường", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("hạt tiêu", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("tiêu", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("ớt khô bột", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("ớt bột", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("ngũ vị hương", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("bột nghệ", VuaDuProfile(Decimal(1), Decimal("0.25"), "muỗng cà phê")),
    ("bột cà ri", VuaDuProfile(Decimal(2), Decimal("0.5"), "muỗng cà phê")),
    ("nước mắm", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("nước tương", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("xì dầu", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("dầu hào", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("dầu mè", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("dầu điều", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("dầu ăn", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("giấm", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("dấm", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("tương ớt", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("tương cà", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("sa tế", VuaDuProfile(Decimal(4), Decimal(1), "muỗng cà phê")),
    ("mayonnaise", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("mắm ruốc", VuaDuProfile(Decimal(4), Decimal("0.5"), "muỗng cà phê")),
    ("mắm tôm", VuaDuProfile(Decimal(4), Decimal("0.5"), "muỗng cà phê")),
    ("nước màu", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("mật ong", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("rượu", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("nước cốt me", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("nước cốt chanh", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("bột năng", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("bột bắp", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("bột tẩm khô", VuaDuProfile(Decimal(10), Decimal(1), "muỗng canh")),
    ("bột chiên giòn", VuaDuProfile(Decimal(10), Decimal(1), "muỗng canh")),
    ("bột mì", VuaDuProfile(Decimal(5), Decimal(1), "muỗng cà phê")),
    ("hành tím phi", VuaDuProfile(Decimal(3), Decimal(1), "muỗng cà phê")),
    ("hành tỏi băm", VuaDuProfile(Decimal(4), Decimal(1), "muỗng cà phê")),
    ("hành lá", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("hành tím", VuaDuProfile(Decimal(5), Decimal("0.5"), "củ")),
    ("tỏi", VuaDuProfile(Decimal(3), Decimal(1), "tép")),
    ("gừng", VuaDuProfile(Decimal(3), Decimal(2), "lát")),
    ("sả", VuaDuProfile(Decimal(8), Decimal("0.5"), "cây")),
    ("ớt tươi", VuaDuProfile(Decimal(3), Decimal("0.5"), "trái")),
    ("ớt", VuaDuProfile(Decimal(3), Decimal("0.5"), "trái")),
    ("lá chanh", VuaDuProfile(Decimal(2), Decimal(2), "lá")),
    ("rau mùi tàu", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("rau mùi", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("ngò rí", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("rau ngổ", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("rau răm", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("húng lủi", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("rau thơm", VuaDuProfile(Decimal(5), Decimal(1), "nhánh")),
    ("hoa hồi", VuaDuProfile(Decimal(1), Decimal(1), "cái")),
    ("quế", VuaDuProfile(Decimal(1), Decimal(1), "nhánh")),
    ("vừng", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
    ("mè", VuaDuProfile(Decimal(3), Decimal("0.5"), "muỗng cà phê")),
)


def resolve_vua_du_profile(
    ingredient_name: str | None,
    role: str = "",
) -> VuaDuProfile | None:
    """Return a calibrated 1-serving culinary baseline for a 'vừa đủ' ingredient."""
    cleaned = " ".join((ingredient_name or "").strip().lower().split())
    if cleaned:
        for keyword, profile in _VUA_DU_KEYWORD_PROFILES:
            if keyword in cleaned:
                return profile
    role_lower = role.strip().lower()
    if role_lower == "garnish":
        return VuaDuProfile(Decimal(5), Decimal(1), "nhánh")
    if role_lower == "seasoning":
        return VuaDuProfile(Decimal(2), Decimal("0.5"), "muỗng cà phê")
    return None


@dataclass(frozen=True, slots=True)
class NutritionLineInput:
    """Normalized ingredient row input for bottom-up recipe nutrition scaling."""

    required_quantity: Decimal | None
    unit_code: str
    is_optional: bool
    is_seasoning_category: bool
    ai_attrs: Mapping[str, object] | None
    per_100g_calories: Decimal | None
    per_100g_protein_g: Decimal | None
    per_100g_fat_g: Decimal | None
    per_100g_carbs_g: Decimal | None
    per_100g_sugar_g: Decimal | None
    per_100g_sodium_mg: Decimal | None
    per_100g_other: Mapping[str, object] | None = None


@dataclass(frozen=True, slots=True)
class ScaledNutritionTotals:
    """Scaled recipe nutrition totals derived from ingredient rows."""

    calories: Decimal | None
    protein_g: Decimal | None
    fat_g: Decimal | None
    carbs_g: Decimal | None
    sugar_g: Decimal | None
    other_nutrients: dict[str, object]


def normalize_unit_label(raw_unit: str | None) -> str:
    """Normalize Vietnamese culinary unit labels into a consistent display form."""
    cleaned = " ".join((raw_unit or "").strip().lower().split())
    return _UNIT_ALIASES.get(cleaned, cleaned)


def extract_role(ai_attrs: Mapping[str, object] | None) -> str:
    """Return lowercased ingredient_role from AI attributes."""
    if not ai_attrs:
        return ""
    return str(ai_attrs.get("ingredient_role") or "").strip().lower()


def extract_scope(ai_attrs: Mapping[str, object] | None) -> str:
    """Return lowercased nutrition_scope from AI attributes."""
    if not ai_attrs:
        return ""
    return str(ai_attrs.get("nutrition_scope") or "").strip().lower()


def extract_weight_source(ai_attrs: Mapping[str, object] | None) -> str:
    """Return lowercased weight_source from AI attributes."""
    if not ai_attrs:
        return ""
    return str(ai_attrs.get("weight_source") or "").strip().lower()


def is_excluded_scope(ai_attrs: Mapping[str, object] | None) -> bool:
    """Return True when the ingredient row is excluded from dish & nutrition."""
    return extract_scope(ai_attrs) == "excluded"


def is_sublinear_scaling(
    *,
    is_optional: bool,
    is_seasoning_category: bool,
    ai_attrs: Mapping[str, object] | None = None,
) -> bool:
    """Return True when an ingredient scales sub-linearly (taste/seasoning)."""
    if is_optional:
        return True
    role = extract_role(ai_attrs)
    if role:
        return role == "seasoning"
    return is_seasoning_category


def is_optional_ingredient(
    *,
    is_optional: bool,
    is_seasoning_category: bool,
    ai_attrs: Mapping[str, object] | None = None,
) -> bool:
    """Return True when missing stock must not block cooking or shopping."""
    if is_excluded_scope(ai_attrs) or is_optional:
        return True
    role = extract_role(ai_attrs)
    if role:
        return role in {"seasoning", "accompaniment"}
    return is_seasoning_category


def is_to_taste_line(
    *,
    is_optional_or_sublinear: bool,
    display_qty: Decimal | None,
    display_unit: str | None,
    ai_attrs: Mapping[str, object] | None = None,
) -> bool:
    """Return True when an optional/seasoning line has no measured quantity."""
    if not is_optional_or_sublinear:
        return False
    ws = extract_weight_source(ai_attrs)
    attrs = ai_attrs or {}
    orig_qty = str(attrs.get("required_quantity") or "").strip()
    orig_unit = str(attrs.get("unit") or "").strip().upper()
    raw_u_vi = normalize_unit_label(display_unit or str(attrs.get("unit_vi") or ""))

    if orig_unit == "CHUT_IT" or raw_u_vi in (_VAGUE_UNIT_LABELS - {""}):
        return True
    if ws in {"vague_portion_fallback", "unknown_source_quantity"} and (
        not orig_qty or raw_u_vi in _VAGUE_UNIT_LABELS
    ):
        return True
    return bool(
        ai_attrs
        and display_qty is None
        and not orig_qty
        and raw_u_vi in _VAGUE_UNIT_LABELS
    )


def is_unmeasured_rule_seasoning(ai_attrs: Mapping[str, object] | None) -> bool:
    """Identify fallback seasoning quantities that were not measured at source."""
    if extract_role(ai_attrs) not in {"seasoning", "garnish"} and extract_scope(
        ai_attrs
    ) != "excluded_seasoning":
        return False
    if extract_weight_source(ai_attrs) not in {
        "vague_portion_fallback",
        "unknown_source_quantity",
    }:
        return False
    attrs = ai_attrs or {}
    return is_to_taste_line(
        is_optional_or_sublinear=True,
        display_qty=None,
        display_unit=str(attrs.get("unit_vi") or ""),
        ai_attrs=attrs,
    )


def _step_for(value: Decimal, unit_upper: str, *, seasoning: bool) -> Decimal:
    del seasoning
    if unit_upper in _COUNT_UNITS:
        return Decimal("0.5")
    if unit_upper in _BIG_UNITS:
        return Decimal("0.05")
    if value < 25:
        return Decimal(1)
    if value < 200:
        return Decimal(5)
    return Decimal(10)


def _round_to_step(value: Decimal, step: Decimal) -> Decimal:
    rounded = (value / step).quantize(Decimal(1), rounding=ROUND_HALF_UP) * step
    return max(rounded, step)


def scale_canonical_quantity(
    quantity: Decimal,
    unit_code: str,
    scale: Decimal,
    *,
    seasoning: bool,
    round_unscaled_fractional: bool = False,
) -> Decimal:
    """Scale one canonical recipe quantity and round to a cookable step."""
    quantity = Decimal(str(quantity))
    unit_upper = unit_code.upper()
    if scale == 1:
        return quantity
    effective = (
        Decimal(str(float(scale) ** SEASONING_EXPONENT)) if seasoning else scale
    )
    scaled = quantity * effective
    return _round_to_step(scaled, _step_for(scaled, unit_upper, seasoning=seasoning))


def _scale_culinary_unit_amount(
    base_qty: Decimal,
    norm_unit: str,
    effective: Decimal,
) -> tuple[Decimal, str]:
    """Scale a culinary (non-gram) quantity with spoon promotion and clean rounding."""
    val = Decimal(str(base_qty)) * effective
    if norm_unit == "muỗng canh" and val < Decimal("0.5"):
        val = val * Decimal(3)
        norm_unit = "muỗng cà phê"
    elif norm_unit == "muỗng cà phê" and val >= Decimal(3):
        val = val / Decimal(3)
        norm_unit = "muỗng canh"

    if norm_unit in _SPOON_UNITS:
        if val < 1:
            step = Decimal("0.25")
        elif val < 5:
            step = Decimal("0.5")
        else:
            step = Decimal(1)
    elif norm_unit in _DISCRETE_SMALL_UNITS:
        step = Decimal(1)
    else:
        step = Decimal("0.5")

    return (_round_to_step(val, step), norm_unit)


def scale_culinary_display(
    *,
    display_qty: Decimal | None,
    display_unit: str | None,
    canonical_qty: Decimal,
    canonical_unit: str,
    scale: Decimal,
    seasoning: bool,
    is_optional_or_sublinear: bool,
    ai_attrs: Mapping[str, object] | None = None,
    ingredient_name: str | None = None,
    target_servings: Decimal | None = None,
) -> tuple[Decimal | None, str]:
    """Return human-friendly (display_quantity, display_unit) for a scaled line."""
    if is_to_taste_line(
        is_optional_or_sublinear=is_optional_or_sublinear,
        display_qty=display_qty,
        display_unit=display_unit,
        ai_attrs=ai_attrs,
    ):
        role = extract_role(ai_attrs)
        if role == "accompaniment":
            return (None, "ăn kèm")
        if extract_weight_source(ai_attrs) != "wash_drain_discarded":
            lookup_name = ingredient_name or (
                str(ai_attrs.get("cleaned_name") or "").strip() if ai_attrs else ""
            )
            profile = resolve_vua_du_profile(lookup_name, role)
            if profile is not None:
                servings = (
                    target_servings
                    if target_servings is not None and target_servings > 0
                    else Decimal(1)
                )
                effective = Decimal(str(float(servings) ** SEASONING_EXPONENT))
                return _scale_culinary_unit_amount(
                    profile.display_qty_per_serving,
                    profile.display_unit,
                    effective,
                )
        return (None, "vừa đủ")

    norm_unit = normalize_unit_label(display_unit)
    if (
        display_qty is not None
        and display_qty > 0
        and norm_unit
        and norm_unit not in _VAGUE_UNIT_LABELS
    ):
        if scale == 1:
            return (display_qty, norm_unit)
        if norm_unit in _DIRECT_UNIT_TO_CANONICAL:
            scaled_val = scale_canonical_quantity(
                display_qty,
                _DIRECT_UNIT_TO_CANONICAL[norm_unit],
                scale,
                seasoning=seasoning,
            )
            return (scaled_val, norm_unit)

        effective = (
            Decimal(str(float(scale) ** SEASONING_EXPONENT)) if seasoning else scale
        )
        return _scale_culinary_unit_amount(display_qty, norm_unit, effective)

    fallback_label = _CANONICAL_DISPLAY_LABELS.get(canonical_unit.upper(), "phần")
    return (canonical_qty, fallback_label)


def _to_decimal(value: object) -> Decimal | None:
    if value is None or value == "":
        return None
    try:
        dec = Decimal(str(value).strip())
        return dec if dec.is_finite() else None
    except (InvalidOperation, ValueError):
        return None


def _base_grams_for_line(line: NutritionLineInput) -> Decimal | None:
    if extract_weight_source(line.ai_attrs) in _UNKNOWN_CONSUMED_MASS_SOURCES:
        return None
    if line.ai_attrs:
        est = _to_decimal(line.ai_attrs.get("estimated_weight_g"))
        if est is not None and est > 0:
            return est
    quantity = _to_decimal(line.required_quantity)
    if quantity is None or quantity <= 0:
        return None
    unit_upper = line.unit_code.upper()
    if unit_upper in {"GRAM", "ML"}:
        return quantity
    if unit_upper in {"KG", "LITER"}:
        return quantity * Decimal(1000)
    return None


def _line_nutrient_contribution(
    per_100g: Decimal | None,
    ai_attrs: Mapping[str, object] | None,
    attr_key: str,
    scaled_grams: Decimal,
    weight_ratio: Decimal,
) -> Decimal | None:
    if per_100g is not None:
        return per_100g * (scaled_grams / Decimal(100))
    if ai_attrs:
        row_val = _to_decimal(ai_attrs.get(attr_key))
        if row_val is not None:
            return row_val * weight_ratio
    return None


def compute_nutrition_from_lines(
    lines: Sequence[NutritionLineInput],
    scale: Decimal,
    *,
    allowed_other_keys: AbstractSet[str] = frozenset(),
) -> ScaledNutritionTotals | None:
    """Compute totals only where every included line has a known contribution.

    An empty input permits callers to use recipe-level totals. Nonempty inputs,
    even those entirely excluded or unknown, must not trigger that fallback.
    """
    if not lines:
        return None

    nutrient_fields = {
        "calories": "per_100g_calories",
        "protein_g": "per_100g_protein_g",
        "fat_g": "per_100g_fat_g",
        "carbs_g": "per_100g_carbs_g",
        "sugar_g": "per_100g_sugar_g",
    }
    sums: dict[str, Decimal | None] = {
        key: Decimal(0) for key in (*nutrient_fields, *allowed_other_keys)
    }
    included = False
    has_ai_attrs = any(bool(line.ai_attrs) for line in lines)

    for line in lines:
        if is_excluded_scope(line.ai_attrs):
            continue
        included = True
        base_grams = _base_grams_for_line(line)
        if is_unmeasured_rule_seasoning(line.ai_attrs) or base_grams is None:
            for key in sums:
                sums[key] = None
            continue

        sublinear = is_sublinear_scaling(
            is_optional=line.is_optional,
            is_seasoning_category=line.is_seasoning_category,
            ai_attrs=line.ai_attrs,
        )
        effective = (
            Decimal(str(float(scale) ** SEASONING_EXPONENT))
            if sublinear and scale > 1
            else scale
        )
        scaled_grams = base_grams * effective
        for key, total in sums.items():
            if total is None:
                continue
            field = nutrient_fields.get(key)
            if field:
                per_100g = getattr(line, field)
            elif key == "sodium_mg":
                per_100g = line.per_100g_sodium_mg
            else:
                per_100g = (
                    _to_decimal(line.per_100g_other.get(key))
                    if line.per_100g_other
                    else None
                )
            contribution = _line_nutrient_contribution(
                per_100g, line.ai_attrs, key, scaled_grams, effective
            )
            sums[key] = total + contribution if contribution is not None else None

    if not included:
        return ScaledNutritionTotals(None, None, None, None, None, {})

    quant = Decimal("0.1") if has_ai_attrs else Decimal("0.001")

    def rounded(key: str) -> Decimal | None:
        value = sums[key]
        return value.quantize(quant, rounding=ROUND_HALF_UP) if value is not None else None

    other_out: dict[str, object] = {
        key: float(value.quantize(Decimal("0.1"), rounding=ROUND_HALF_UP))
        for key in allowed_other_keys
        if (value := sums[key]) is not None
    }
    return ScaledNutritionTotals(
        calories=rounded("calories"),
        protein_g=rounded("protein_g"),
        fat_g=rounded("fat_g"),
        carbs_g=rounded("carbs_g"),
        sugar_g=rounded("sugar_g"),
        other_nutrients=other_out,
    )
