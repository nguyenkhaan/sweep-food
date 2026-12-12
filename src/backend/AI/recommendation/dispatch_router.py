"""Intent-based Dispatch Router, StockNormalizer, and Stratified 4-Bucket Pool (K=64)."""

from __future__ import annotations

from datetime import UTC, date, datetime, timedelta
from typing import Any, Literal

from AI.kitchen_measures import gram_factor

DispatchRoute = Literal[
    "SINGLE_MEAL_LTR",
    "RESIDUAL_SLOT_LTR",
    "HYBRID_STRATIFIED_CPSAT",
    "COLD_START_CPSAT",
    "FAST_EMPTY",
]

_UNIT_TO_GRAMS: dict[str, float] = {
    "GRAM": 1.0,
    "G": 1.0,
    "KG": 1000.0,
    "ML": 1.0,
    "LITER": 1000.0,
    "L": 1000.0,
}


def normalize_stock_quantity_g(quantity: float, unit: str, source_code: str | None = None) -> float:
    """Convert supported inventory quantities to gram-equivalents for ranking."""
    unit = unit.strip().upper()
    factor = gram_factor(unit, source_code) or _UNIT_TO_GRAMS.get(unit)
    if factor is None:
        return 0.0
    return max(0.0, float(quantity) * factor)


def normalize_stock_expiry(
    expires_at: datetime | None,
    now: datetime,
    *,
    fallback_days: int = 365,
) -> tuple[float, date]:
    """Normalize expiry for both LightGBM (hours) and CP-SAT (date), keeping None active."""
    if expires_at is None:
        return 999.0, (now + timedelta(days=fallback_days)).date()
    exp = expires_at if expires_at.tzinfo is not None else expires_at.replace(tzinfo=UTC)
    hours = max(0.0, (exp - now).total_seconds() / 3600.0)
    return round(hours, 1), exp.astimezone(UTC).date()


def select_dispatch_route(
    *,
    mode: Literal["recommendation", "meal_plan"],
    usable_stock_count: int,
    has_reserved_stock: bool = False,
) -> DispatchRoute:
    """Route requests across LightGBM LTR and OR-Tools CP-SAT without over-solving."""
    if mode == "recommendation":
        if usable_stock_count <= 0:
            return "FAST_EMPTY"
        return "RESIDUAL_SLOT_LTR" if has_reserved_stock else "SINGLE_MEAL_LTR"
    if usable_stock_count <= 0:
        return "COLD_START_CPSAT"
    return "HYBRID_STRATIFIED_CPSAT"


def build_stratified_solver_pool(
    candidates: list[dict[str, Any]],
    scores: list[float],
    tiers: list[str],
    rows_by_id: dict[str, list[dict[str, Any]]],
    pantry_items: list[dict[str, Any]],
    *,
    k: int = 64,
) -> list[int]:
    """Select a diverse K=64 candidate pool across 4 strata to prevent diversity starvation."""
    n = len(candidates)
    if n <= k:
        return list(range(n))

    ordered = sorted(range(n), key=lambda i: scores[i], reverse=True)
    selected: list[int] = []
    seen: set[int] = set()

    def _add(idx: int) -> None:
        if idx not in seen and len(selected) < k:
            seen.add(idx)
            selected.append(idx)

    # Cold-start: stratify FIT dishes evenly across dish types
    if not pantry_items:
        by_type: dict[str, list[int]] = {"main": [], "soup": [], "light": []}
        for idx in ordered:
            dt = str(candidates[idx].get("dish_type") or "").casefold()
            if "canh" in dt or "súp" in dt:
                by_type["soup"].append(idx)
            elif "khai vị" in dt or "gỏi" in dt or "ăn vặt" in dt:
                by_type["light"].append(idx)
            else:
                by_type["main"].append(idx)
        for bucket_name, quota in (("main", 36), ("soup", 18), ("light", 10)):
            fit_first = [i for i in by_type[bucket_name] if tiers[i] == "FIT"] + [
                i for i in by_type[bucket_name] if tiers[i] != "FIT"
            ]
            for idx in fit_first[:quota]:
                _add(idx)
        for idx in ordered:
            _add(idx)
        return selected

    urgent_codes = {
        str(it.get("master_ingredient_code") or it.get("code") or "").strip()
        for it in pantry_items
        if it.get("hours_to_expire") is not None and 0 <= float(it["hours_to_expire"]) <= 48.0
    } - {""}
    horizon_codes = {
        str(it.get("master_ingredient_code") or it.get("code") or "").strip()
        for it in pantry_items
        if it.get("hours_to_expire") is None or float(it["hours_to_expire"]) > 48.0
    } - {""}

    # Bucket 1: Urgent 0-48h (quota 20, max 6 per primary code)
    code_counts: dict[str, int] = {}
    for idx in ordered:
        if len(selected) >= 20:
            break
        rid = str(candidates[idx].get("id"))
        codes = {
            str(r.get("master_ingredient_code") or "").strip()
            for r in rows_by_id.get(rid, [])
        } & urgent_codes
        if not codes:
            continue
        primary = next(iter(sorted(codes)))
        if code_counts.get(primary, 0) >= 6:
            continue
        code_counts[primary] = code_counts.get(primary, 0) + 1
        _add(idx)

    # Bucket 2: Horizon 2-7d & non-expiring stock (quota 20)
    b2_added = 0
    for idx in ordered:
        if b2_added >= 20:
            break
        if idx in seen:
            continue
        rid = str(candidates[idx].get("id"))
        codes = {
            str(r.get("master_ingredient_code") or "").strip()
            for r in rows_by_id.get(rid, [])
        } & horizon_codes
        if codes:
            _add(idx)
            b2_added += 1

    # Bucket 3: Meal structure diversity (Soups & Light dishes, quota 12)
    b3_added = 0
    for idx in ordered:
        if b3_added >= 12:
            break
        if idx in seen:
            continue
        dt = str(candidates[idx].get("dish_type") or "").casefold()
        if any(w in dt for w in ("canh", "súp", "khai vị", "gỏi", "ăn vặt")):
            _add(idx)
            b3_added += 1

    # Bucket 4: Naturally FIT high-profile dishes (quota 12)
    b4_added = 0
    for idx in ordered:
        if b4_added >= 12:
            break
        if idx not in seen and tiers[idx] == "FIT":
            _add(idx)
            b4_added += 1

    # Fill any remaining quota up to k
    for idx in ordered:
        if len(selected) >= k:
            break
        _add(idx)

    return selected
