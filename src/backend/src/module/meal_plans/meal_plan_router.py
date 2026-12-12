"""Authenticated meal-plan routes."""

from typing import Annotated
from uuid import UUID

from fastapi import Header, APIRouter, Depends, Query, Response, status

from src.middleware.auth_middleware import AuthenticatedUser, require_authentication
from src.module.meal_plans.meal_plan_dependency import (
    get_meal_plan_proposal_service,
    get_meal_plan_service,
)
from src.module.meal_plans.meal_plan_dto import (
    ConfirmProposalRequestDTO,
    CreateMealPlanItemRequestDTO,
    CreateMealPlanRequestDTO,
    MealPlanDTO,
    MealPlanItemDTO,
    MealPlanProposalDTO,
    MealPlanProposalRequestDTO,
    MealPlanViewDTO,
    UpdateMealPlanItemRequestDTO,
)
from src.module.meal_plans.meal_plan_proposal_service import MealPlanProposalService
from src.module.meal_plans.meal_plan_service import MealPlanService

meal_plan_router = APIRouter(prefix="/meal-plans", tags=["meal-plans"])


@meal_plan_router.post("/proposals", response_model=MealPlanProposalDTO)
async def post_meal_plan_proposal(
    body: MealPlanProposalRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[
        MealPlanProposalService, Depends(get_meal_plan_proposal_service)
    ],
) -> MealPlanProposalDTO:
    return await service.propose(user.user_id, body)


@meal_plan_router.post("/{meal_plan_id}/proposal-items")
async def confirm_meal_plan_proposal(
    meal_plan_id: UUID,
    body: ConfirmProposalRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[
        MealPlanProposalService, Depends(get_meal_plan_proposal_service)
    ],
) -> dict:
    return await service.confirm(user.user_id, meal_plan_id, body)


@meal_plan_router.post(
    "", response_model=MealPlanDTO, status_code=status.HTTP_201_CREATED
)
async def post_meal_plan(
    body: CreateMealPlanRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[MealPlanService, Depends(get_meal_plan_service)],
) -> MealPlanDTO:
    """Create one owned, bounded meal plan."""
    return await service.create(user.user_id, body)


@meal_plan_router.get("/", response_model=list[MealPlanViewDTO])
async def get_all_meal_plan(
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[MealPlanService, Depends(get_meal_plan_service)],
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[MealPlanViewDTO]:
    """List the caller's plans in a stable newest-first order."""
    return await service.get_all(user.user_id, limit, offset)


@meal_plan_router.get("/{meal_plan_id}", response_model=MealPlanDTO)
async def get_meal_plan(
    meal_plan_id: UUID,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[MealPlanService, Depends(get_meal_plan_service)],
) -> MealPlanDTO:
    """Read an owned plan and its selected recipe slots."""
    return await service.get(user.user_id, meal_plan_id)


@meal_plan_router.post(
    "/{meal_plan_id}/items",
    response_model=MealPlanItemDTO,
    status_code=status.HTTP_201_CREATED,
)
async def post_meal_plan_item(
    meal_plan_id: UUID,
    body: CreateMealPlanItemRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[MealPlanService, Depends(get_meal_plan_service)],
    request_id: Annotated[UUID | None, Header(alias="Idempotency-Key")] = None,
) -> MealPlanItemDTO:
    """Select one recipe for a date and meal slot."""
    if request_id is not None:
        return await service.add_item(user.user_id, meal_plan_id, body, request_id=request_id)
    return await service.add_item(user.user_id, meal_plan_id, body)


@meal_plan_router.patch(
    "/{meal_plan_id}/items/{item_id}", response_model=MealPlanItemDTO
)
async def patch_meal_plan_item(
    meal_plan_id: UUID,
    item_id: UUID,
    body: UpdateMealPlanItemRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[MealPlanService, Depends(get_meal_plan_service)],
) -> MealPlanItemDTO:
    """Replace or reschedule one selected recipe."""
    return await service.update_item(user.user_id, meal_plan_id, item_id, body)


@meal_plan_router.delete(
    "/{meal_plan_id}/items/{item_id}", status_code=status.HTTP_204_NO_CONTENT
)
async def delete_meal_plan_item(
    meal_plan_id: UUID,
    item_id: UUID,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[MealPlanService, Depends(get_meal_plan_service)],
) -> Response:
    """Remove one selected recipe from an owned plan."""
    await service.remove_item(user.user_id, meal_plan_id, item_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)
