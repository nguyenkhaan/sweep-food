"""Tests for Dispatch Router, StockNormalizer (R13), Stratified Pool K=64 (R14), and R16."""

from __future__ import annotations

from datetime import UTC, datetime, timedelta

from AI.recommendation.dispatch_router import (
    build_stratified_solver_pool,
    normalize_stock_expiry,
    normalize_stock_quantity_g,
    select_dispatch_route,
)


def test_r13_stock_normalizer_handles_kg_liter_and_none_expiry():
    assert normalize_stock_quantity_g(1.5, "KG") == 1500.0
    assert normalize_stock_quantity_g(1.0, "LITER") == 1000.0
    assert normalize_stock_quantity_g(250.0, "GRAM") == 250.0
    assert normalize_stock_quantity_g(2.0, "PIECE") == 0.0

    now = datetime(2026, 12, 11, 12, 0, tzinfo=UTC)
    hours, exp_date = normalize_stock_expiry(None, now)
    assert hours == 999.0
    assert exp_date == (now + timedelta(days=365)).date()


def test_r16_dispatch_route_selection():
    assert select_dispatch_route(mode="recommendation", usable_stock_count=0) == "FAST_EMPTY"
    assert select_dispatch_route(mode="recommendation", usable_stock_count=3) == "SINGLE_MEAL_LTR"
    assert (
        select_dispatch_route(
            mode="recommendation", usable_stock_count=3, has_reserved_stock=True
        )
        == "RESIDUAL_SLOT_LTR"
    )
    assert select_dispatch_route(mode="meal_plan", usable_stock_count=0) == "COLD_START_CPSAT"
    assert select_dispatch_route(mode="meal_plan", usable_stock_count=5) == "HYBRID_STRATIFIED_CPSAT"


def test_r14_stratified_pool_prevents_urgent_monopolization():
    # 40 urgent chicken recipes with high scores + 40 horizon tofu/fish recipes with lower scores
    candidates = []
    scores = []
    tiers = []
    rows_by_id = {}
    for i in range(40):
        rid = f"chick-{i}"
        candidates.append({"id": rid, "dish_type": "Món chính"})
        scores.append(5.0 - i * 0.01)
        tiers.append("FIT")
        rows_by_id[rid] = [{"master_ingredient_code": "CHICK"}]
    for i in range(40):
        rid = f"fish-{i}"
        candidates.append({"id": rid, "dish_type": "Canh" if i % 2 == 0 else "Món chính"})
        scores.append(2.0 - i * 0.01)
        tiers.append("FIT")
        rows_by_id[rid] = [{"master_ingredient_code": "FISH"}]

    pantry_items = [
        {"master_ingredient_code": "CHICK", "hours_to_expire": 12.0},
        {"master_ingredient_code": "FISH", "hours_to_expire": 96.0},
    ]
    pool = build_stratified_solver_pool(
        candidates, scores, tiers, rows_by_id, pantry_items, k=64
    )
    assert len(pool) == 64
    chicken_count = sum(1 for idx in pool if idx < 40)
    fish_count = sum(1 for idx in pool if idx >= 40)
    assert chicken_count <= 36
    assert fish_count >= 20
