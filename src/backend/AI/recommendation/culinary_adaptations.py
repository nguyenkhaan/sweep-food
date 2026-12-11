"""3-tier culinary rule registry (FIT / ADAPTABLE / CONFLICT) for health & diet."""

from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Any, Literal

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
    r"\b(?:nước mắm|muối|hạt nêm|bột canh|bột nêm|xì dầu|nước tương|dầu hào|chao|tương hột)\b",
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


def _fnum(val: object, default: float = 0.0) -> float:
    try:
        if val in (None, ""):
            return default
        return float(val)  # type: ignore[arg-type]
    except (TypeError, ValueError):
        return default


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
    return " ".join(
        str(ing.get(k) or "").strip()
        for k in ("cleaned_name", "raw_text", "master_ingredient_name", "name")
    ).casefold()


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
            "Món tráng miệng ngọt chứa nhiều đường đơn, không phù hợp cho người tiểu đường.",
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
                    reason="Sữa đặc chứa nhiều đường đơn làm tăng đường huyết nhanh.",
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
                    reason="Giảm đường bổ sung giúp ổn định đường huyết sau ăn.",
                )
            )

    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_tieu_duong",
            "ADAPTABLE",
            "Phù hợp cho người tiểu đường khi giảm hoặc bỏ chất tạo ngọt nêm nếm.",
            adaptations=tuple(adaptations[:3]),
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_tieu_duong",
        "FIT",
        "Ít đường bổ sung, phù hợp cho người tiểu đường.",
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
                "Món chứa thực phẩm muối/khô hàm lượng natri rất cao.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )

    sodium = _fnum(cand.get("sodium_mg_per_serving"))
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
                    suggested_display="Giảm 30–50% lượng gia vị mặn; tăng hành, tỏi, gừng, sả",
                    reason="Hạn chế natri giúp kiểm soát huyết áp theo khuyến nghị DASH/Viện Dinh dưỡng.",
                )
            )
            if len(adaptations) >= 2:
                break

    if adaptations or sodium > 600.0:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_cao_huyet_ap",
            "ADAPTABLE",
            "Phù hợp khi giảm bớt gia vị mặn lúc nêm.",
            adaptations=tuple(adaptations),
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_cao_huyet_ap",
        "FIT",
        "Hàm lượng natri thấp, hợp người cao huyết áp.",
    )


def _eval_gout(recipe_ings: list[dict[str, Any]]) -> ConditionEvaluation:
    for ing in recipe_ings:
        cleaned_txt = _PLANT_MUSHROOMS.sub(" ", _ing_text(ing))
        if _HIGH_PURINE_RE.search(cleaned_txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_benh_gout",
                "CONFLICT",
                "Chứa thực phẩm giàu purine (nội tạng, thịt đỏ, hải sản có vỏ hoặc bia/rượu).",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_benh_gout",
        "FIT",
        "Không chứa nhóm thực phẩm giàu purine cao.",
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
            "Món chiên rán nhiều dầu hoặc muối chua dễ kích ứng niêm mạc dạ dày.",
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
                "Chứa thành phần chua/lên men làm tăng tiết axit dạ dày.",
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
                    reason="Tránh gia vị cay giúp bảo vệ niêm mạc dạ dày.",
                )
            )

    if adaptations:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_dau_da_day",
            "ADAPTABLE",
            "Phù hợp cho dạ dày khi bỏ gia vị cay nóng.",
            adaptations=tuple(adaptations[:2]),
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_dau_da_day",
        "FIT",
        "Món thanh nhẹ, không cay chua, êm dạ dày.",
    )


def _eval_keto(
    cand: dict[str, Any], recipe_ings: list[dict[str, Any]]
) -> ConditionEvaluation:
    carbs = _fnum(cand.get("carbs_per_serving"))
    adaptations: list[CulinaryAdaptation] = []
    for ing in recipe_ings:
        txt = _ing_text(ing)
        role = _ing_role(ing)
        if _STARCH_CORE_RE.search(txt) and role in {"core", "secondary"}:
            return ConditionEvaluation(
                "health_condition",
                "an_kieng_keto_lowcarb",
                "CONFLICT",
                "Món chứa tinh bột cốt lõi vượt ngưỡng chế độ Keto/Low-carb.",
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
                    reason="Giữ lượng tinh bột nạp vào ở mức thấp theo mục tiêu Low-carb.",
                )
            )

    if carbs > 25.0:
        return ConditionEvaluation(
            "health_condition",
            "an_kieng_keto_lowcarb",
            "CONFLICT",
            "Tổng carbohydrate mỗi khẩu phần vượt mức cho phép của Keto/Low-carb.",
            conflict_field="carbs_per_serving",
            conflict_text=f"{carbs:.1f} g",
        )
    if adaptations or carbs > 15.0:
        return ConditionEvaluation(
            "health_condition",
            "an_kieng_keto_lowcarb",
            "ADAPTABLE",
            "Phù hợp Low-carb khi bỏ đường và bột tạo sánh.",
            adaptations=tuple(adaptations[:2]),
        )
    return ConditionEvaluation(
        "health_condition",
        "an_kieng_keto_lowcarb",
        "FIT",
        "Ít tinh bột (≤ 15 g/suất), hợp Keto/Low-carb.",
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
                "Chứa thực phẩm giàu oxalat dễ kết tinh sỏi canxi-oxalat.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )
        if _ORGAN_MEAT_RE.search(txt) or _CURED_SALT_RE.search(txt):
            return ConditionEvaluation(
                "health_condition",
                "nguoi_soi_than",
                "CONFLICT",
                "Chứa nội tạng giàu purine hoặc đồ muối khô quá mặn.",
                conflict_ingredient_id=_ing_id(ing),
                conflict_field="cleaned_name",
                conflict_text=_ing_display(ing),
            )

    sodium = _fnum(cand.get("sodium_mg_per_serving"))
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
                    suggested_display="Giảm 30–50% muối/nước mắm khi nêm; uống đủ nước",
                    reason="Giảm muối giúp hạn chế đào thải canxi qua nước tiểu.",
                )
            )
            if len(adaptations) >= 2:
                break

    if adaptations or sodium > 500.0:
        return ConditionEvaluation(
            "health_condition",
            "nguoi_soi_than",
            "ADAPTABLE",
            "Phù hợp cho người sỏi thận khi giảm bớt gia vị mặn.",
            adaptations=tuple(adaptations),
        )
    return ConditionEvaluation(
        "health_condition",
        "nguoi_soi_than",
        "FIT",
        "Ít muối, ít oxalat, phù hợp người sỏi thận.",
    )


def vegetarian_seasoning_adaptations(
    swappable_ings: list[dict[str, Any]],
) -> tuple[CulinaryAdaptation, ...]:
    """Build SUBSTITUTE adaptations for plant-core dishes using fish/oyster sauce seasoning."""
    out: list[CulinaryAdaptation] = []
    for ing in swappable_ings:
        txt = _ing_text(ing)
        if _VEG_SWAP_SEASONING_RE.search(txt):
            out.append(
                CulinaryAdaptation(
                    restriction_type="diet",
                    restriction="vegetarian",
                    action="SUBSTITUTE",
                    ingredient_name=_ing_name(ing),
                    ingredient_code=_ing_code(ing),
                    original_display=_ing_display(ing),
                    suggested_display="Thay bằng nước tương hoặc nước mắm chay / dầu hào chay nấm hương",
                    reason="Món thuần thực vật, chỉ cần đổi gia vị mặn sang gia vị chay.",
                )
            )
    return tuple(out[:2])
