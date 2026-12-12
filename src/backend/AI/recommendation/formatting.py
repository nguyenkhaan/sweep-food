"""Ingredient grouping, scaling, and feasibility formatting for recipe recommendations."""

from __future__ import annotations

import re
from decimal import Decimal, InvalidOperation
from typing import Any

from AI.catalog.master_index import get_effective_codes
from AI.ingredient_names import extract_pantry_name_aliases
from AI.recommendation.contextual_features import pantry_index
from AI.scaling import (
    DRINKING_WATER_CODE,
    NutritionLineInput,
    compute_nutrition_from_lines,
    is_excluded_scope,
    is_to_taste_line,
    scale_canonical_quantity,
    scale_culinary_display,
)

# Pantry stock within 5% of the scaled requirement counts as enough (cook-preview
# rounds quantities to cookable steps).
_ENOUGH_RATIO = 0.95


def _clean_code(code_val: object) -> str:
    if code_val is None:
        return ""
    c = str(code_val).strip().removesuffix(".0")
    return "" if c.lower() == "nan" else c


def _parse_dec(val: object) -> Decimal | None:
    if val is None or val == "":
        return None
    try:
        dec = Decimal(str(val).strip())
        return dec if dec.is_finite() else None
    except (InvalidOperation, ValueError):
        return None


def _canonical_line(
    row: dict[str, Any], scale: Decimal
) -> tuple[Decimal, str, Decimal]:
    """Scale the stored canonical quantity before converting it to pantry grams."""
    unit = str(row.get("unit") or "").upper()
    quantity = _parse_dec(row.get("required_quantity"))
    estimated = _parse_dec(row.get("estimated_weight_g"))
    # Bundle rows have not passed through the importer, which corrects mislabeled
    # kilogram/liter quantities before storing them in the database.
    if "display_quantity" not in row and quantity and quantity > 0:
        label = str(row.get("unit_vi") or "").strip().lower()
        if unit in {"GRAM", "ML"} and (
            (estimated is not None and estimated >= quantity * 100)
            or (not estimated and quantity < 20)
        ):
            if label == "kg":
                unit = "KG"
            elif label in {"l", "lít", "lit"}:
                unit = "LITER"
    if (
        quantity is None
        or quantity <= 0
        or unit not in {"GRAM", "KG", "ML", "LITER", "PIECE", "PACK", "OTHER"}
        or (unit == "OTHER" and "display_quantity" not in row)
    ):
        quantity = estimated or Decimal(0)
        unit = "GRAM"
    if quantity <= 0:
        return Decimal(0), unit, Decimal(0)
    role = str(row.get("ingredient_role") or "").strip().lower()
    scaled = scale_canonical_quantity(
        quantity,
        unit,
        scale,
        seasoning=role in {"seasoning", "garnish"},
        round_unscaled_fractional=True,
    )
    if unit in {"KG", "LITER"}:
        grams = scaled * Decimal(1000)
    elif unit in {"GRAM", "ML"}:
        grams = scaled
    else:
        grams = (
            scaled * estimated / quantity if estimated and estimated > 0 else Decimal(0)
        )
    return scaled, unit, grams


def _display_quantity(row: dict[str, Any]) -> Decimal | None:
    return _parse_dec(row.get("display_quantity", row.get("required_quantity")))


def _display_unit(row: dict[str, Any]) -> str:
    return str(row.get("display_unit") or row.get("unit_vi") or "")


def pantry_item_matches(
    p_item: dict[str, Any],
    groups: list[tuple[str, set[str]]],
) -> bool:
    """Return True if pantry item matches any group's code or aliases."""
    p_eff_codes = get_effective_codes(p_item)
    p_name = (p_item.get("name") or "").strip().lower()
    p_aliases = extract_pantry_name_aliases(p_name) | {p_name}
    return any(
        bool(g_code and g_code in p_eff_codes) or bool(p_aliases & g_aliases)
        for g_code, g_aliases in groups
    )


def format_candidate_recommendation(
    cand: dict[str, Any],
    full_rec: dict[str, Any],
    score: float,
    feats: dict[str, float],
    r_ings: list[dict[str, Any]],
    pantry_dict: dict[str, Any],
    household_size: float,
) -> dict[str, Any]:
    """Group ingredients, scale quantities, evaluate feasibility badges, and format recommendation."""
    r_id = str(cand["id"])

    try:
        raw_servings = float(full_rec.get("default_servings") or 4.0)
        default_servings = raw_servings if raw_servings > 0 else 4.0
    except (ValueError, TypeError):
        default_servings = 4.0

    target_servings = float(household_size if household_size > 0 else 4.0)
    scale_factor = target_servings / default_servings
    is_scaled = abs(scale_factor - 1.0) >= 0.01

    pantry_names: set[str] = set()
    pantry_codes: set[str] = set()
    for it in pantry_dict.get("items", []):
        pantry_codes.update(get_effective_codes(it))
        it_name = (it.get("name") or "").strip().lower()
        pantry_names.update(extract_pantry_name_aliases(it_name))
        pantry_names.add(it_name)

    by_name_grams, by_code_grams, _urgent = pantry_index(pantry_dict.get("items", []))

    grouped_ings: dict[str, dict[str, Any]] = {}
    for ing in r_ings:
        if is_excluded_scope(ing):
            continue
        clean_n = (
            ing.get("master_ingredient_name") or ing.get("cleaned_name") or ""
        ).strip()
        c = ing.get("master_ingredient_code")
        raw_t = (ing.get("raw_text") or "").strip()
        role = (ing.get("ingredient_role") or "").strip().lower()

        key = str(c) if c else clean_n
        if key not in grouped_ings:
            grouped_ings[key] = {
                "name": clean_n,
                "code": c,
                "raw_texts": [],
                "roles": [],
                "cleaned_names": set(),
                "rows": [],
            }
        if raw_t:
            grouped_ings[key]["raw_texts"].append(raw_t)
        if role:
            grouped_ings[key]["roles"].append(role)
        cleaned = (ing.get("cleaned_name") or "").strip().lower()
        if cleaned:
            grouped_ings[key]["cleaned_names"].add(cleaned)
        grouped_ings[key]["rows"].append(ing)

    matched_ings: list[dict[str, Any]] = []
    staple_ings: list[dict[str, Any]] = []
    missing_ings: list[dict[str, Any]] = []
    optional_ings: list[dict[str, Any]] = []
    matched_groups: list[tuple[str, set[str]]] = []
    matched_weights_g: list[float] = []

    scale_dec = Decimal(str(scale_factor))
    for g in grouped_ings.values():
        n = str(g["name"])
        c = _clean_code(g.get("code"))
        roles = g.get("roles", [])
        group_rows: list[dict[str, Any]] = g.get("rows", [])
        is_staple = any(r == "seasoning" for r in roles)
        is_optional_group = bool(roles) and all(
            r in {"garnish", "accompaniment"} for r in roles
        )
        sublinear = is_staple or (
            bool(roles) and all(r in {"seasoning", "garnish"} for r in roles)
        )
        is_to_taste = bool(group_rows) and all(
            is_to_taste_line(
                is_optional_or_sublinear=(is_staple or is_optional_group),
                display_qty=_display_quantity(row),
                display_unit=_display_unit(row),
                ai_attrs=row,
            )
            for row in group_rows
        )
        tot_g = float(
            sum((_canonical_line(row, scale_dec)[2] for row in group_rows), Decimal(0))
        )

        n_aliases = extract_pantry_name_aliases(n) | {n.strip().lower()}
        for cleaned in sorted(g["cleaned_names"]):
            n_aliases |= extract_pantry_name_aliases(cleaned)

        name_match = bool(
            (c and c in pantry_codes)
            or (n and n.strip().lower() in pantry_names)
            or bool(n_aliases & pantry_names)
        )

        available_g = max(
            [by_code_grams.get(c, 0.0) if c else 0.0]
            + [by_name_grams.get(a, 0.0) for a in n_aliases]
        )
        # Staples only need to exist; every other line needs enough quantity
        # (the cook preview rejects shortfalls). Unknown stock counts as enough.
        is_present = name_match and (is_staple or available_g >= tot_g * _ENOUGH_RATIO)
        is_accompaniment = is_optional_group
        first_raw = g["raw_texts"][0] if g["raw_texts"] else ""

        if not is_scaled and len(g["raw_texts"]) == 1:
            if re.search(
                r"\b\d+([.,]\d+)?\s*(g|gr|gam|gram|kg|ml|l|lít)\b",
                first_raw,
                re.IGNORECASE,
            ):
                display_str = first_raw
            else:
                display_str = (
                    f"{first_raw} (~{int(tot_g)}g)" if tot_g > 0 else first_raw
                )
        else:
            clean_label = ""
            if first_raw and len(g["raw_texts"]) == 1:
                clean_label = re.sub(
                    r"\b\d+([.,]\d+)?\s*(g|gr|gam|gram|kg|ml|l|lít|muỗng|thìa|quả|trái|tép|củ|gói|nhánh|hộp|lon|bát|chén|lát|miếng|bó)\b.*",
                    "",
                    first_raw,
                    flags=re.IGNORECASE,
                ).strip()
                clean_label = re.sub(r"[\s\d:,-]+$", "", clean_label).strip()

            if not clean_label or len(clean_label) < 3:
                clean_label = n.capitalize()
            if len(group_rows) == 1:
                row0 = group_rows[0]
                canonical_qty, canonical_unit, _ = _canonical_line(row0, scale_dec)
                disp_q, disp_u = scale_culinary_display(
                    display_qty=_display_quantity(row0),
                    display_unit=_display_unit(row0),
                    canonical_qty=canonical_qty,
                    canonical_unit=canonical_unit,
                    scale=scale_dec,
                    seasoning=sublinear,
                    is_optional_or_sublinear=(is_staple or is_optional_group),
                    ai_attrs=row0,
                    ingredient_name=n,
                    target_servings=Decimal(str(household_size)),
                )
                if disp_q is None:
                    display_str = f"{clean_label} ({disp_u})"
                else:
                    q_num = float(disp_q)
                    q_txt = str(int(q_num)) if q_num.is_integer() else f"{q_num:g}"
                    display_str = f"{clean_label} ({q_txt} {disp_u})"
            elif is_to_taste:
                display_str = f"{clean_label} (vừa đủ)"
            else:
                display_str = (
                    f"{clean_label} (~{int(tot_g) if tot_g.is_integer() else tot_g}g)"
                    if tot_g > 0
                    else clean_label
                )

        item_info: dict[str, Any] = {
            "name": n.capitalize(),
            "code": c if c else None,
            "display": display_str,
            "required_g": tot_g,
            "weight_g": tot_g,
            "unit": "g",
            "is_staple": is_staple or c == DRINKING_WATER_CODE,
            "is_present": is_present or c == DRINKING_WATER_CODE,
        }

        if c == DRINKING_WATER_CODE or (is_staple and is_to_taste):
            staple_ings.append(item_info)
        elif is_present:
            matched_ings.append(item_info)
            matched_groups.append((c, n_aliases))
            matched_weights_g.append(tot_g)
        elif is_accompaniment:
            opt_info = dict(item_info)
            opt_info["is_optional"] = True
            optional_ings.append(opt_info)
        elif is_staple:
            staple_ings.append(item_info)
        else:
            missing_ings.append(item_info)

    # Feasibility Badge: staples do not count against grocery gaps
    if len(missing_ings) == 0:
        if len(staple_ings) > 0:
            status_text = "Sẵn sàng nấu ngay 100% (Gia vị bếp có sẵn)"
        else:
            status_text = "Sẵn sàng nấu ngay 100%"
        status_badge = "ready"
    elif len(missing_ings) == 1 and (
        feats.get("raw_weight_ratio", 0.0) >= 0.75
        or feats.get("core_coverage", 0.0) >= 0.75
    ):
        status_text = f"Co giãn linh hoạt (Thiếu nhẹ {missing_ings[0]['name']})"
        status_badge = "elastic"
    else:
        status_text = f"Cần mua thêm {len(missing_ings)} thực phẩm chính"
        status_badge = "shopping"

    nutrition_lines = [
        NutritionLineInput(
            required_quantity=_parse_dec(ing.get("required_quantity"))
            or _parse_dec(ing.get("estimated_weight_g"))
            or Decimal(0),
            unit_code=str(ing.get("unit") or "GRAM"),
            is_optional=str(ing.get("ingredient_role") or "").strip().lower()
            == "seasoning",
            is_seasoning_category=str(ing.get("ingredient_role") or "").strip().lower()
            == "seasoning",
            ai_attrs=ing,
            per_100g_calories=None,
            per_100g_protein_g=None,
            per_100g_fat_g=None,
            per_100g_carbs_g=None,
            per_100g_sugar_g=None,
            per_100g_sodium_mg=None,
        )
        for ing in r_ings
    ]
    computed_nutrition = compute_nutrition_from_lines(nutrition_lines, scale_dec)

    def scaled_value(value: object, factor: float = 1.0) -> float | None:
        parsed = _parse_dec(value)
        return round(float(parsed) * factor, 1) if parsed is not None else None

    if computed_nutrition is not None:
        scaled_cal = scaled_value(computed_nutrition.calories)
        scaled_p = scaled_value(computed_nutrition.protein_g)
        scaled_f = scaled_value(computed_nutrition.fat_g)
        scaled_c = scaled_value(computed_nutrition.carbs_g)
        cal_per_serving = (
            round(scaled_cal / target_servings, 1) if scaled_cal is not None else None
        )
    else:
        scaled_cal = scaled_value(full_rec.get("total_calories"), scale_factor)
        scaled_p = scaled_value(full_rec.get("total_protein_g"), scale_factor)
        scaled_f = scaled_value(full_rec.get("total_fat_g"), scale_factor)
        scaled_c = scaled_value(full_rec.get("total_carbs_g"), scale_factor)
        cal_per_serving = scaled_value(
            full_rec.get("total_calories"), 1 / default_servings
        )

    used_items = [
        it
        for it in pantry_dict.get("items", [])
        if pantry_item_matches(it, matched_groups)
    ]
    pantry_used = len(used_items)
    rescued_requirements: dict[str, dict[str, Any]] = {}
    for it in used_items:
        hours = it.get("hours_to_expire")
        if it.get("is_staple") or hours is None or not 0 <= float(hours) <= 24.0:
            continue
        name = str(it["name"])
        key = name.strip().lower()
        if key in rescued_requirements:
            continue
        required_g = sum(
            weight_g
            for group, weight_g in zip(matched_groups, matched_weights_g)
            if pantry_item_matches(it, [group])
        )
        rescued_requirements[key] = {"name": name, "required_g": round(required_g, 1)}
    rescued_items = [str(item["name"]) for item in rescued_requirements.values()]
    is_zero_waste_hero = len(rescued_items) > 0

    return {
        "id": r_id,
        "name": full_rec["name"],
        "score": float(score),
        "rank_score": float(score),
        "cooking_time_min": int(float(full_rec.get("estimated_cooking_minutes") or 30)),
        "cooking_method": full_rec.get("cooking_method", "Khác"),
        "dish_type": full_rec.get("dish_type", "Món chính"),
        "source_url": full_rec.get("source_url") or "",
        "source_platform": full_rec.get("source_platform") or "Cookpad Việt Nam",
        "servings": int(target_servings),
        "default_servings": int(default_servings),
        "scale_factor": round(scale_factor, 2),
        "is_scaled": is_scaled,
        "calories_total": scaled_cal,
        "calories_per_serving": cal_per_serving,
        "protein_g": scaled_p,
        "fat_g": scaled_f,
        "carbs_g": scaled_c,
        "is_zero_waste_hero": is_zero_waste_hero,
        "rescued_items": rescued_items,
        "rescued_requirements": list(rescued_requirements.values()),
        "status_text": status_text,
        "status_badge": status_badge,
        "matched_ingredients": matched_ings,
        "pantry_used_count": pantry_used,
        "staple_ingredients": staple_ings,
        "missing_ingredients": missing_ings,
        "optional_ingredients": optional_ings,
        "ranking_features": feats,
    }
