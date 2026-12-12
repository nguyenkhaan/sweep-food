"""Post-LightGBM personalized profile re-ranker and explainability builder."""

from __future__ import annotations

from collections.abc import Iterable
from typing import Any

from AI.recommendation.culinary_adaptations import (
    CulinaryAdaptation,
    sodium_for_comparison,
)

_VEG_CATEGORIES = frozenset(
    {
        "Rau, quả, củ dùng làm rau",
        "Nấm",
        "Đậu, hạt và sản phẩm chế biến",
    }
)

_STYLE_LABELS_VI: dict[str, str] = {
    "home_rice": "Cơm nhà",
    "quick_easy": "Nhanh gọn",
    "batch_cooking": "Nấu một lần nhiều bữa",
    "spicy_bold": "Đậm đà",
    "light_veggie": "Thanh đạm nhiều rau",
    "eat_clean": "Eat Clean",
    "noodle_soup": "Món nước",
    "budget_friendly": "Tiết kiệm",
}


def _fnum(value: object, default: float = 0.0) -> float:
    try:
        if value in (None, ""):
            return default
        return float(value)  # type: ignore[arg-type]
    except (TypeError, ValueError):
        return default


def compute_cooking_style_match(
    recipe: dict[str, Any],
    rows: list[dict[str, Any]],
    missing_count: int,
    styles: Iterable[str],
) -> float:
    """Shared cooking style matcher used by both Recommendation and Meal Plan."""
    style_list = [s for s in styles if s]
    if not style_list:
        return 0.0
    text = " ".join(
        str(recipe.get(k) or "").casefold()
        for k in ("name", "cooking_method", "dish_type", "diet_tags")
    )
    ingredient_text = " ".join(
        str(row.get(k) or "").casefold()
        for row in rows
        for k in ("cleaned_name", "master_ingredient_name")
    )
    minutes = _fnum(recipe.get("estimated_cooking_minutes"), 0.0)
    servings = _fnum(recipe.get("default_servings"), 0.0)
    matches: dict[str, float] = {
        "home_rice": float(any(s in text for s in ("cơm gia đình", "món mặn", "canh", "rau"))),
        "quick_easy": float(0 < minutes <= 30),
        "batch_cooking": float(servings >= 2),
        "spicy_bold": float(
            any(s in text or s in ingredient_text for s in ("ớt", "tiêu", "sa tế"))
        ),
        "light_veggie": float(any(s in text for s in ("luộc", "hấp", "canh", "rau"))),
        "eat_clean": float(any(s in text for s in ("luộc", "hấp", "salad", "eat clean"))),
        "noodle_soup": float(any(s in text for s in ("bún", "phở", "miến"))),
        "budget_friendly": 1.0 / (1.0 + max(0, missing_count)),
    }
    return sum(matches.get(style, 0.0) for style in style_list) / len(style_list)


def compute_profile_adjustment(
    recipe: dict[str, Any],
    rows: list[dict[str, Any]],
    categories: dict[str, str],
    *,
    diet: str = "balanced",
    profile_ctx: dict[str, Any] | None = None,
    adaptations: list[CulinaryAdaptation] | tuple[CulinaryAdaptation, ...] = (),
    missing_count: int = 0,
    rescued_items: list[str] | None = None,
) -> tuple[float, list[str]]:
    """Compute bounded profile delta [-0.45, +0.45] minus adaptation penalty, plus fit reasons."""
    ctx = profile_ctx or {}
    goal = str(ctx.get("primary_goal") or "").strip().lower()
    styles = [str(s) for s in (ctx.get("cooking_styles") or ()) if str(s).strip()]
    loved = {
        str(s).strip().casefold()
        for s in (ctx.get("loved_ingredients") or ())
        if str(s).strip()
    }
    target_kcal = ctx.get("target_daily_kcal")
    target_prot = ctx.get("target_daily_protein_g")

    kcal = _fnum(recipe.get("calories_per_serving"), 0.0)
    prot = _fnum(recipe.get("protein_per_serving"), 0.0)
    fiber = _fnum(recipe.get("fiber_g_per_serving"), 0.0)
    method = str(recipe.get("cooking_method") or "")

    reasons: list[str] = []

    # 1. Diet / Goal alignment (-1..1)
    phi_diet = 0.0
    if diet == "high_protein" or goal == "build_muscle":
        if prot > 0:
            phi_diet = min(1.0, (prot - 18.0) / 18.0)
        if prot >= 25.0:
            reasons.append(f"Giàu đạm · {round(prot)} g/suất")
    elif diet == "low_calorie" or goal == "lose_weight":
        if 120.0 <= kcal <= 400.0:
            phi_diet = 1.0 - (kcal - 120.0) / 400.0
            reasons.append(f"Nhẹ calo · {round(kcal)} kcal/suất")
        elif kcal > 550.0 or method == "Chiên/Rán":
            phi_diet = -0.8
    elif diet == "more_veg" or goal == "eat_healthier":
        total_w = sum(_fnum(r.get("estimated_weight_g"), 0.0) for r in rows)
        veg_w = sum(
            _fnum(r.get("estimated_weight_g"), 0.0)
            for r in rows
            if categories.get(str(r.get("master_ingredient_code") or "").strip()) in _VEG_CATEGORIES
        )
        veg_share = (veg_w / total_w) if total_w > 0 else 0.0
        phi_diet = min(1.0, veg_share * 1.4 + min(0.4, fiber / 8.0))
        if veg_share >= 0.35 or fiber >= 2.5:
            reasons.append("Nhiều rau xanh & chất xơ")
    elif 150.0 <= kcal <= 550.0 and prot >= 15.0:
        sodium = sodium_for_comparison(recipe, rows)
        if sodium is not None and sodium <= 1100.0:
            phi_diet = 0.4

    # 2. Daily Kcal / Protein target alignment (0..1)
    phi_target = 0.0
    if isinstance(target_kcal, (int, float)) and target_kcal > 0 and kcal > 0:
        meal_kcal = float(target_kcal) * 0.35
        diff_ratio = abs(kcal - meal_kcal) / max(1.0, meal_kcal)
        phi_target = max(0.0, 1.0 - diff_ratio)
    if isinstance(target_prot, (int, float)) and target_prot > 0 and prot > 0:
        meal_prot = float(target_prot) * 0.35
        prot_score = min(1.0, prot / max(1.0, meal_prot))
        phi_target = 0.5 * phi_target + 0.5 * prot_score if phi_target > 0 else prot_score

    # 3. Cooking style alignment (0..1)
    phi_style = compute_cooking_style_match(recipe, rows, missing_count, styles)
    if phi_style >= 0.5 and styles:
        label = _STYLE_LABELS_VI.get(styles[0], styles[0])
        reasons.append(f"Hợp gu {label}")

    # 4. Loved ingredients (0 or 1)
    phi_loved = 0.0
    if loved and any(
        any(l in str(r.get(k) or "").strip().casefold() for l in loved)
        for r in rows
        for k in ("cleaned_name", "master_ingredient_name", "name")
    ):
        phi_loved = 1.0

    raw_delta = 0.18 * phi_diet + 0.12 * phi_target + 0.10 * phi_style + 0.05 * phi_loved
    bounded_delta = max(-0.45, min(0.45, raw_delta))

    # 5. Adaptation penalty so naturally FIT dishes rank above ADAPTABLE on ties
    adapt_list = list(adaptations)
    p_adapt = (
        0.0
        if not adapt_list
        else min(0.25, 0.12 + 0.06 * (len(adapt_list) - 1))
    )

    if adapt_list:
        first_ing = adapt_list[0].ingredient_name
        if adapt_list[0].action == "SUBSTITUTE":
            reasons.insert(0, f"Đổi {first_ing} sang gia vị chay")
        elif adapt_list[0].action == "OMIT":
            reasons.insert(0, f"Gợi ý bỏ {first_ing} khi nấu")
        else:
            reasons.insert(0, f"Gợi ý giảm {first_ing} khi nấu")

    if rescued_items:
        reasons.append(f"Cứu {', '.join(rescued_items[:2])} cận hạn")

    # Deduplicate while preserving order, cap at 3
    unique_reasons = list(dict.fromkeys(r for r in reasons if r))[:3]
    return round(bounded_delta - p_adapt, 4), unique_reasons
