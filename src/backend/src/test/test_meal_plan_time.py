from datetime import date, datetime, timezone, timedelta

import pytest

from src.model.enum_model import MealSlot
from src.module.meal_plans.meal_plan_time import slot_is_past


@pytest.mark.parametrize(("hour", "minute", "slot", "expected"), [
    (11, 59, MealSlot.BREAKFAST, False),
    (12, 0, MealSlot.BREAKFAST, True),
    (18, 29, MealSlot.LUNCH, False),
    (18, 30, MealSlot.LUNCH, True),
    (23, 59, MealSlot.DINNER, False),
    (23, 59, MealSlot.SNACK, False),
])
def test_today_cutoffs(hour, minute, slot, expected):
    now = datetime(2026, 12, 13, hour, minute, tzinfo=timezone(timedelta(hours=7)))
    assert slot_is_past(date(2026, 12, 13), slot, now) is expected


def test_previous_and_future_days():
    now = datetime(2026, 12, 13, 10, tzinfo=timezone(timedelta(hours=7)))
    assert slot_is_past(date(2026, 12, 12), MealSlot.SNACK, now)
    assert not slot_is_past(date(2026, 12, 14), MealSlot.BREAKFAST, now)



def test_confirmation_rejects_expired_slots_before_inserting():
    import asyncio
    from types import SimpleNamespace
    from uuid import uuid4

    from fastapi import HTTPException
    from src.module.meal_plans.meal_plan_dto import ConfirmProposalRequestDTO
    from src.module.meal_plans.meal_plan_proposal_service import MealPlanProposalService

    # Full confirmation is exercised in proposal service tests. This asserts the
    # expired-slot guard with an owned plan and empty occupancy.
    from unittest.mock import AsyncMock, patch

    day = date(2000, 1, 1)
    plan = SimpleNamespace(starts_on=day, ends_on=day)
    result_plan = SimpleNamespace(scalar_one_or_none=lambda: plan)
    result_occupied = SimpleNamespace(all=lambda: [])
    session = SimpleNamespace(
        execute=AsyncMock(side_effect=[result_plan, result_occupied]),
        rollback=AsyncMock(),
        add_all=lambda _: pytest.fail("expired proposal must not be inserted"),
    )
    body = ConfirmProposalRequestDTO(items=[{
        "recipe_id": uuid4(), "planned_for": day,
        "meal_slot": "BREAKFAST", "servings": 1,
    }])

    async def run():
        with patch("src.module.meal_plans.meal_plan_proposal_service.load_plan_profile", new=AsyncMock(return_value={})), \
             patch("src.module.meal_plans.meal_plan_proposal_service.get_catalog_snapshot", new=AsyncMock(return_value=SimpleNamespace(master_by_code={}))):
            with pytest.raises(HTTPException) as error:
                await MealPlanProposalService(session).confirm(uuid4(), uuid4(), body)
            assert error.value.status_code == 409
            session.rollback.assert_awaited_once()

    asyncio.run(run())

def test_solver_excludes_elapsed_slots():
    from src.module.meal_plans.meal_plan_dto import MealPlanProposalRequestDTO
    from src.module.meal_plans.meal_plan_proposal_service import MealPlanProposalService

    day = date(2026, 12, 13)
    body = MealPlanProposalRequestDTO(
        starts_on=day, days=1, slots=["BREAKFAST", "LUNCH"], servings=1,
    )
    now = datetime(2026, 12, 13, 18, 30, tzinfo=timezone(timedelta(hours=7)))
    result = MealPlanProposalService._solve(
        engine=None, snapshot=None, profile={}, stock=[], body=body, warnings=[], now=now
    )
    assert result.items == []
    assert "ALL_MEAL_SLOTS_PASSED" in result.warnings
