"""3-tier culinary rule registry (FIT / ADAPTABLE / CONFLICT) for health & diet."""

from __future__ import annotations

import re
from collections.abc import Iterator
from dataclasses import dataclass
from math import isfinite
from typing import Any, Literal
from unicodedata import normalize

DecisionTier = Literal["FIT", "ADAPTABLE", "CONFLICT", "UNKNOWN"]
AdaptationAction = Literal["REDUCE", "OMIT", "SUBSTITUTE"]

SUPPORTED_HEALTH_CONDITIONS: frozenset[str] = frozenset(
    {
        "nguoi_tieu_duong",
        "nguoi_cao_huyet_ap",
        "nguoi_benh_gout",
        "nguoi_dau_da_day",
        "an_kieng_keto_lowcarb",
        "nguoi_soi_than",
    }
)


@dataclass(frozen=True, slots=True)
class CulinaryAdaptation:
    """Actionable cooking adjustment for an ADAPTABLE recipe line."""

    restriction_type: Literal["health_condition", "diet"]
    restriction: str
    action: AdaptationAction
    ingredient_name: str
    ingredient_code: str | None
    original_display: str
    suggested_display: str
    suggested_display_en: str
    reason: str

    def model_dump(self) -> dict[str, Any]:
        return {
            "restriction_type": self.restriction_type,
            "restriction": self.restriction,
            "action": self.action,
            "ingredient_name": self.ingredient_name,
            "ingredient_code": self.ingredient_code,
            "original_display": self.original_display,
            "suggested_display": self.suggested_display,
            "suggested_display_en": self.suggested_display_en,
            "reason": self.reason,
        }


@dataclass(frozen=True, slots=True)
class ConditionEvaluation:
    """Result of evaluating one health or diet restriction on a candidate recipe."""

    restriction_type: Literal["health_condition", "diet"]
    restriction: str
    tier: DecisionTier
    reason: str
    adaptations: tuple[CulinaryAdaptation, ...] = ()
    conflict_ingredient_id: str | None = None
    conflict_field: str | None = None
    conflict_text: str | None = None


_PLANT_MUSHROOMS = re.compile(
    r"\b(?:nấm\s+(?:bào ngư|sò|đùi gà|hủ đùi gà|mỡ|mối|rơm|kim châm))\b",
    re.IGNORECASE,
)

_SWEET_CORE_RE = re.compile(
    r"\b(?:đường|sữa đặc|luyện nhũ|mật ong|mạch nha|si-rô|siro|nước hàng|kẹo đắng)\b",
    re.IGNORECASE,
)
_CONDENSED_MILK_RE = re.compile(r"\b(?:sữa đặc|luyện nhũ)\b", re.IGNORECASE)
_DESSERT_NAME_RE = re.compile(r"\b(?:chè|bánh ngọt|mứt|kẹo|kem)\b", re.IGNORECASE)

_CURED_SALT_RE = re.compile(
    r"\b(?:cá khô|tôm khô|mực khô|mắm ruốc|mắm tôm|mắm nêm|mắm cá|"
    r"trứng muối|dưa muối|dưa chua|cà muối|củ cải muối|kim chi|thịt muối|lạp xưởng)\b",
    re.IGNORECASE,
)
_SALTY_SEASONING_RE = re.compile(
    r"\b(?:nước mắm|muối|hạt nêm|bột canh|bột nêm|bột ngọt|mì chính|xì dầu|nước tương|dầu hào|chao|tương hột|tương ớt)\b",
    re.IGNORECASE,
)

_HIGH_PURINE_RE = re.compile(
    r"\b(?:lòng|gan|cật|tim|phèo|óc|dạ dày|nội tạng|"
    r"bò|bê|dê|cừu|"
    r"tôm|cua|ghẹ|sò|ngao|nghêu|ốc|hến|hàu|mực|bạch tuộc|"
    r"cá cơm|cá trích|cá thu|cá mòi|bia|rượu)\b",
    re.IGNORECASE,
)

_SOUR_CORE_RE = re.compile(
    r"\b(?:me|giấm|chanh|khế|dưa chua|dưa muối|măng chua|cà muối|kim chi|dứa|thơm)\b",
    re.IGNORECASE,
)
_SPICY_RE = re.compile(
    r"\b(?:ớt|sa tế|tương ớt|tiêu|mù tạt|cà ri)\b",
    re.IGNORECASE,
)

_STARCH_CORE_RE = re.compile(
    r"\b(?:gạo|cơm|nếp|bún|phở|miến|mì|nui|bánh canh|bánh phở|bánh tráng|"
    r"bánh mì|khoai|bắp|ngô|bột mì|bột gạo|đậu xanh|đậu đỏ|đậu đen|hạt sen)\b",
    re.IGNORECASE,
)
_THICKENER_RE = re.compile(r"\b(?:bột năng|bột bắp)\b", re.IGNORECASE)

_OXALATE_HIGH_RE = re.compile(
    r"\b(?:cải bó xôi|rau bina|spinach|khế|củ dền|măng|bột cacao|sô cô la|chocolate|trà đặc)\b",
    re.IGNORECASE,
)
_ORGAN_MEAT_RE = re.compile(
    r"\b(?:lòng|gan|cật|tim|phèo|óc|dạ dày|nội tạng)\b",
    re.IGNORECASE,
)

_VEG_SWAP_SEASONING_RE = re.compile(r"\b(?:nước mắm|dầu hào)\b", re.IGNORECASE)


def _nonnegative(value: object) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float, str)):
        return None
    try:
        number = float(value)
    except (ValueError, OverflowError):
        return None
    return number if isfinite(number) and number >= 0 else None


def recipe_step_texts(recipe: dict[str, Any]) -> Iterator[str]:
    instructions = recipe.get("instructions")
    steps = instructions.get("steps") if isinstance(instructions, dict) else None
    if isinstance(steps, list):
        for step in steps:
            text = (step.get("text") or step.get("content")) if isinstance(step, dict) else step
            if isinstance(text, str) and text.strip():
                yield text


_SEASONING_SYNONYMS = {"xì dầu": "nước tương", "mì chính": "bột ngọt", "luyện nhũ": "sữa đặc", "si-rô": "siro"}


def _unlisted_in_steps(recipe: dict[str, Any], rows: list[dict[str, Any]], pattern: re.Pattern[str]) -> bool:
    """A coverage of 1 only covers listed rows, not a seasoning added in a step."""
    mentioned = {
        _SEASONING_SYNONYMS.get(term, term)
        for step in recipe_step_texts(recipe)
        for term in pattern.findall(normalize("NFC", step.casefold()))
    }
    if not mentioned:
        return False
    for row in rows:
        for term in pattern.findall(_ing_text(row)):
            mentioned.discard(_SEASONING_SYNONYMS.get(term, term))
        if not mentioned:
            return False
    return True


def sodium_for_comparison(recipe: dict[str, Any], rows: list[dict[str, Any]]) -> float | None:
    """Don't compare a subtotal or a guessed seasoning quantity with a per-serving limit."""
    if _nonnegative(recipe.get("sodium_mg_coverage")) != 1:
        return None
    if any(
        (ing.get("weight_source") in {"vague_portion_fallback", "unknown_source_quantity"} or ing.get("unit_vi") == "ít")
        and _SALTY_SEASONING_RE.search(_ing_text(ing))
        for ing in rows
    ):
        return None
    if _unlisted_in_steps(recipe, rows, _SALTY_SEASONING_RE):
        return None
    return _nonnegative(recipe.get("sodium_mg_per_serving"))


def _unknown_sodium(condition: str) -> ConditionEvaluation:
    return ConditionEvaluation(
        "health_condition", condition, "UNKNOWN",
        "Chưa đủ dữ liệu để so sánh lượng natri của cả khẩu phần.",
    )


def _ing_name(ing: dict[str, Any]) -> str:
    return str(
        ing.get("cleaned_name")
        or ing.get("master_ingredient_name")
        or ing.get("name")
        or ing.get("raw_text")
        or ""
    ).strip()


def _ing_display(ing: dict[str, Any]) -> str:
    raw = str(ing.get("raw_text") or "").strip()
    if raw:
        return raw
    return _ing_name(ing)


def _ing_code(ing: dict[str, Any]) -> str | None:
    code = str(ing.get("master_ingredient_code") or "").strip().removesuffix(".0")
    return code if code else None


def _ing_text(ing: dict[str, Any]) -> str:
    return normalize("NFC", " ".join(
        str(ing.get(k) or "").strip()
        for k in ("cleaned_name", "raw_text", "master_ingredient_name", "name")
    ).casefold())


def _ing_role(ing: dict[str, Any]) -> str:
    return str(ing.get("ingredient_role") or "").strip().lower()


def _ing_id(ing: dict[str, Any]) -> str | None:
    val = ing.get("id")
    return str(val) if val is not None else None


def evaluate_health_condition(
    condition: str,
    cand: dict[str, Any],
    recipe_ings: list[dict[str, Any]],
) -> ConditionEvaluation:
    """Evaluate one health condition using the 3-tier FIT / ADAPTABLE / CONFLICT model."""
    cond = condition.strip().casefold()
    if cond not in SUPPORTED_HEALTH_CONDITIONS:
        return ConditionEvaluation(
            restriction_type="health_condition",
            restriction=cond,
            tier="UNKNOWN",
            reason="Chưa có tiêu chí cá nhân và bằng chứng được duyệt để đánh giá tình trạng này.",
        )

    if cond == "nguoi_tieu_duong":
        return _eval_diabetes(cand, recipe_ings)
    if cond == "nguoi_cao_huyet_ap":
        return _eval_hypertension(cand, recipe_ings)
    if cond == "nguoi_benh_gout":
        return _eval_gout(recipe_ings)
    if cond == "nguoi_dau_da_day":
        return _eval_gastritis(cand, recipe_ings)
    if cond == "an_kieng_keto_lowcarb":
        return _eval_keto(cand, recipe_ings)
    return _eval_kidney_stone(cand, recipe_ings)


def _eval_diabetes(
    cand: dict[str, Any], recipe_ings: list[dict[str, Any]]
) -> ConditionEvaluation:
    rname = str(cand.get("name") or "").casefold()
    if _DESSERT_NAME_RE.search(rname):
        return ConditionEvaluation(
            "health_condition",
            "nguoi_tieu_duong",
            "CONFLICT",
            "Tên công thức khớp nhóm món ngọt mà bộ lọc loại trừ; không xác định lượng đường từ tên món.",
            conflict_field="recipe_name",
            conflict_text=str(cand.get("name") or ""),
        )

    adaptations: list[CulinaryAdaptation] = []
    for ing in recipe_ings:
        txt = _ing_text(ing)
        if not _SWEET_CORE_RE.search(txt):
            continue
        role = _ing_role(ing)
        if role == "core":
            return ConditionEvaluation(
                "health_condition",
                "nguoi_tieu_duong",
                "CONFLICT",
                "Chất tạo ngọt là thành phần cốt lõi của món ăn.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
        name = _ing_name(ing)
        if _CONDENSED_MILK_RE.search(txt):
            adaptations.append(
                CulinaryAdaptation(
                    restriction_type="health_condition",
                    restriction="nguoi_tieu_duong",
                    action="OMIT",
                    ingredient_name=name,
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Bỏ sữa đặc hoặc giảm tối đa khi ướp/pha xốt",
                    suggested_display_en="Omit condensed milk or use less in the marinade or sauce.",
                    reason="Bỏ sữa đặc sẽ bớt một nguồn đường thêm vào công thức.",
                )
            )
        else:
            adaptations.append(
                CulinaryAdaptation(
                    restriction_type="health_condition",
                    restriction="nguoi_tieu_duong",
                    action="REDUCE",
                    ingredient_name=name,
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Giảm 50–70% lượng đường/mật ong khi nêm (hoặc bỏ hẳn)",
                    suggested_display_en="Use 50–70% less added sugar or honey, or omit it.",
                    reason="Thay đổi lượng đường thêm vào lúc nêm; đây không phải ước tính đường huyết sau ăn.",
                )
            )

    if _unlisted_in_steps(cand, recipe_ings, _SWEET_CORE_RE):
        return ConditionEvaluation(
            "health_condition", "nguoi_tieu_duong", "UNKNOWN",
            "Bước nấu nhắc tới chất tạo ngọt không có dòng định lượng tương ứng.",
        )
    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_tieu_duong",
            "ADAPTABLE",
            "Công thức có chất tạo ngọt ở phần nêm nếm; có thể giảm hoặc bỏ khi nấu.",
            adaptations=tuple(adaptations[:3]),
        )
    sugar = _nonnegative(cand.get("sugar_g_per_serving"))
    if _nonnegative(cand.get("sugar_g_coverage")) != 1 or sugar is None or sugar > 5:
        return ConditionEvaluation(
            "health_condition", "nguoi_tieu_duong", "UNKNOWN",
            "Không đủ căn cứ xếp khẩu phần vào nhóm ít đường theo bộ lọc.",
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_tieu_duong",
        "FIT",
        f"Catalog ước tính {sugar:g} g đường mỗi phần; không nhận diện chất tạo ngọt thêm.",
    )


def _eval_hypertension(
    cand: dict[str, Any], recipe_ings: list[dict[str, Any]]
) -> ConditionEvaluation:
    for ing in recipe_ings:
        txt = _ing_text(ing)
        if _CURED_SALT_RE.search(txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_cao_huyet_ap",
                "CONFLICT",
                "Dòng nguyên liệu khớp nhóm thực phẩm muối hoặc phơi khô mà bộ lọc loại trừ.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )

    sodium = sodium_for_comparison(cand, recipe_ings)
    if sodium is None:
        return _unknown_sodium("nguoi_cao_huyet_ap")
    adaptations: list[CulinaryAdaptation] = []
    for ing in recipe_ings:
        txt = _ing_text(ing)
        if _SALTY_SEASONING_RE.search(txt) and (sodium > 500.0 or _ing_role(ing) == "seasoning"):
            adaptations.append(
                CulinaryAdaptation(
                    restriction_type="health_condition",
                    restriction="nguoi_cao_huyet_ap",
                    action="REDUCE",
                    ingredient_name=_ing_name(ing),
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Giảm lượng gia vị mặn khi nêm",
                    suggested_display_en="Use less salty seasoning when cooking.",
                    reason="Lượng natri sau khi điều chỉnh tùy lượng gia vị và sản phẩm thực dùng.",
                )
            )
            if len(adaptations) >= 2:
                break

    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_cao_huyet_ap",
            "ADAPTABLE",
            "Công thức có gia vị mặn có thể giảm khi nêm.",
            adaptations=tuple(adaptations),
        )
    if sodium > 500:
        return ConditionEvaluation(
            "health_condition", "nguoi_cao_huyet_ap", "UNKNOWN",
            "Natri vượt ngưỡng của bộ lọc nhưng không xác định được gia vị để điều chỉnh.",
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_cao_huyet_ap",
        "FIT",
        f"Catalog ước tính {sodium:g} mg natri mỗi phần.",
    )


def _eval_gout(recipe_ings: list[dict[str, Any]]) -> ConditionEvaluation:
    for ing in recipe_ings:
        cleaned_txt = _PLANT_MUSHROOMS.sub(" ", _ing_text(ing))
        if _HIGH_PURINE_RE.search(cleaned_txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_benh_gout",
                "CONFLICT",
                "Dòng nguyên liệu khớp danh sách đối chiếu purine; chưa đo lượng purine mỗi phần.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_benh_gout",
        "FIT",
        "Không nhận diện nguyên liệu thuộc danh sách bộ lọc purine trong các dòng đã xét.",
    )


def _eval_gastritis(
    cand: dict[str, Any], recipe_ings: list[dict[str, Any]]
) -> ConditionEvaluation:
    method = str(cand.get("cooking_method") or "").strip()
    rname = str(cand.get("name") or "").casefold()
    if method in {"Chiên/Rán", "Ngâm/Muối chua"} or any(
        w in rname for w in ("chiên", "rán", "muối", "ngâm", "chua")
    ):
        return ConditionEvaluation(
            "health_condition",
            "nguoi_dau_da_day",
            "CONFLICT",
            "Tên món hoặc cách chế biến khớp nhóm chiên, ngâm hoặc muối chua mà bộ lọc loại trừ.",
            conflict_field="recipe_name",
            conflict_text=str(cand.get("name") or ""),
        )

    adaptations: list[CulinaryAdaptation] = []
    for ing in recipe_ings:
        txt = _ing_text(ing)
        if _SOUR_CORE_RE.search(txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_dau_da_day",
                "CONFLICT",
                "Dòng nguyên liệu khớp nhóm vị chua hoặc lên men mà bộ lọc loại trừ.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
        if _SPICY_RE.search(txt) and "ớt chuông" not in txt:
            if _ing_role(ing) == "core":
                return ConditionEvaluation(
                    "health_condition",
                    "nguoi_dau_da_day",
                    "CONFLICT",
                    "Gia vị cay nóng là thành phần chính của món ăn.",
                    conflict_ingredient_id=_ing_id(ing),
                    conflict_field="cleaned_name",
                    conflict_text=_ing_display(ing),
                )
            adaptations.append(
                CulinaryAdaptation(
                    restriction_type="health_condition",
                    restriction="nguoi_dau_da_day",
                    action="OMIT",
                    ingredient_name=_ing_name(ing),
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Bỏ ớt/tiêu/sa tế khi nấu",
                    suggested_display_en="Omit chili, pepper or chili paste when cooking.",
                    reason="Bỏ gia vị này sẽ giảm độ cay của món.",
                )
            )

    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_dau_da_day",
            "ADAPTABLE",
            "Công thức có gia vị cay có thể bỏ khi nấu.",
            adaptations=tuple(adaptations[:2]),
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_dau_da_day",
        "FIT",
        "Không nhận diện dấu hiệu cay, chua hoặc chiên rán mà bộ lọc đang xét.",
    )


def _eval_keto(
    cand: dict[str, Any], recipe_ings: list[dict[str, Any]]
) -> ConditionEvaluation:
    adaptations: list[CulinaryAdaptation] = []
    for ing in recipe_ings:
        txt = _ing_text(ing)
        role = _ing_role(ing)
        if _STARCH_CORE_RE.search(txt) and role in {"core", "secondary"}:
            return ConditionEvaluation(
                "health_condition",
                "an_kieng_keto_lowcarb",
                "CONFLICT",
                "Công thức có nguồn tinh bột chính thuộc danh sách loại trừ của bộ lọc.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
        if _SWEET_CORE_RE.search(txt) or _THICKENER_RE.search(txt):
            adaptations.append(
                CulinaryAdaptation(
                    restriction_type="health_condition",
                    restriction="an_kieng_keto_lowcarb",
                    action="OMIT",
                    ingredient_name=_ing_name(ing),
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Bỏ đường nêm và bột tạo sánh để giảm tinh bột ẩn",
                    suggested_display_en="Omit added sugar and starch thickeners.",
                    reason="Bỏ nguyên liệu này khi nấu; chưa tính lại carbohydrate của phần ăn sau khi bỏ.",
                )
            )

    carbs = _nonnegative(cand.get("carbs_per_serving"))
    if carbs is None:
        return ConditionEvaluation(
            "health_condition", "an_kieng_keto_lowcarb", "UNKNOWN",
            "Chưa có lượng carbohydrate hợp lệ cho mỗi khẩu phần.",
        )
    if carbs > 25.0:
        return ConditionEvaluation(
            "health_condition",
            "an_kieng_keto_lowcarb",
            "CONFLICT",
            "Ước tính carbohydrate mỗi phần vượt ngưỡng 25 g của bộ lọc.",
            conflict_field="carbs_per_serving",
            conflict_text=f"{carbs:.1f} g",
        )
    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "an_kieng_keto_lowcarb",
            "ADAPTABLE",
            "Có thể bỏ chất tạo ngọt hoặc bột tạo sánh; chưa tính lại carbohydrate sau khi đổi.",
            adaptations=tuple(adaptations[:2]),
        )
    if carbs > 15:
        return ConditionEvaluation(
            "health_condition", "an_kieng_keto_lowcarb", "UNKNOWN",
            "Carbohydrate vượt ngưỡng của bộ lọc nhưng không xác định được nguyên liệu để giảm.",
        )
    return ConditionEvaluation(
        "health_condition",
        "an_kieng_keto_lowcarb",
        "FIT",
        f"Catalog ước tính {carbs:g} g carbohydrate mỗi phần.",
    )


def _eval_kidney_stone(
    cand: dict[str, Any], recipe_ings: list[dict[str, Any]]
) -> ConditionEvaluation:
    for ing in recipe_ings:
        txt = _ing_text(ing)
        if _OXALATE_HIGH_RE.search(txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_soi_than",
                "CONFLICT",
                "Dòng nguyên liệu khớp danh sách đối chiếu oxalat; chưa đo lượng oxalat mỗi phần.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
        if _ORGAN_MEAT_RE.search(txt) or _CURED_SALT_RE.search(txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_soi_than",
                "CONFLICT",
                "Dòng nguyên liệu khớp nhóm nội tạng hoặc thực phẩm muối khô mà bộ lọc loại trừ.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )

    sodium = sodium_for_comparison(cand, recipe_ings)
    if sodium is None:
        return _unknown_sodium("nguoi_soi_than")
    adaptations: list[CulinaryAdaptation] = []
    for ing in recipe_ings:
        txt = _ing_text(ing)
        if _SALTY_SEASONING_RE.search(txt) and (sodium > 500.0 or _ing_role(ing) == "seasoning"):
            adaptations.append(
                CulinaryAdaptation(
                    restriction_type="health_condition",
                    restriction="nguoi_soi_than",
                    action="REDUCE",
                    ingredient_name=_ing_name(ing),
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Dùng ít gia vị này hơn khi nêm.",
                    suggested_display_en="Use less of this seasoning.",
                    reason="Điều chỉnh gia vị mặn của công thức; lượng natri sau khi nêm còn tùy lượng thực dùng.",
                )
            )
            if len(adaptations) >= 2:
                break

    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_soi_than",
            "ADAPTABLE",
            "Công thức có gia vị mặn có thể giảm khi nêm.",
            adaptations=tuple(adaptations),
        )
    if sodium > 500:
        return ConditionEvaluation(
            "health_condition", "nguoi_soi_than", "UNKNOWN",
            "Natri vượt ngưỡng của bộ lọc nhưng không xác định được gia vị để điều chỉnh.",
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_soi_than",
        "FIT",
        f"Catalog ước tính {sodium:g} mg natri mỗi phần; bộ lọc không đo lượng oxalat.",
    )


def vegetarian_seasoning_adaptations(
    swappable_ings: list[dict[str, Any]],
    *,
    omit_only: bool,
) -> tuple[CulinaryAdaptation, ...]:
    """Omit rather than introduce an unchecked substitute for a restricted profile."""
    out: list[CulinaryAdaptation] = []
    for ing in swappable_ings:
        txt = _ing_text(ing)
        if _VEG_SWAP_SEASONING_RE.search(txt):
            out.append(
                CulinaryAdaptation(
                    restriction_type="diet",
                    restriction="vegetarian",
                    action="OMIT" if omit_only else "SUBSTITUTE",
                    ingredient_name=_ing_name(ing),
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display=(
                        "Bỏ gia vị này khi nấu" if omit_only else
                        "Thay bằng nước tương hoặc nước mắm chay / dầu hào chay nấm hương"
                    ),
                    suggested_display_en=(
                        "Leave out this seasoning." if omit_only else
                        "Use soy sauce, vegan fish sauce or vegetarian mushroom sauce instead."
                    ),
                    reason="Điều chỉnh gia vị để nấu theo chế độ chay.",
                )
            )
    return tuple(out)
