"""Authenticated shopping-list routes."""

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Header, Response, status

from src.middleware.auth_middleware import AuthenticatedUser, require_authentication
from src.module.shopping_lists.shopping_dependency import (
    ShoppingItemPath,
    get_shopping_item_path,
    get_shopping_service,
)
from src.module.shopping_lists.shopping_dto import (
    CartTargetDTO,
    CartSelectionDTO,
    CreateShoppingItemRequestDTO,
    GenerateShoppingListRequestDTO,
    GenerateShoppingListResponseDTO,
    ShoppingListCollectionResponseDTO,
    ShoppingListDTO,
    ShoppingListItemDTO,
    ShoppingListQueryDTO,
    ShoppingPreviewDTO,
    UpdateShoppingListItemRequestDTO,
)
from src.module.shopping_lists.shopping_service import ShoppingService

shopping_router = APIRouter(prefix="/shopping-lists", tags=["shopping-lists"])


@shopping_router.put("/{list_id}/selection", response_model=ShoppingListDTO)
async def set_cart_selection(
    list_id: UUID, body: CartSelectionDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
) -> ShoppingListDTO:
    return await service.set_selection(user.user_id, list_id, body)


@shopping_router.get("/active", response_model=ShoppingListDTO | None)
async def read_active_shopping_list(
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
) -> ShoppingListDTO | None:
    return await service.read_active(user.user_id)


@shopping_router.put("/active", response_model=ShoppingListDTO)
async def ensure_active_shopping_list(
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
    targets: list[CartTargetDTO] | None = None,
) -> ShoppingListDTO:
    """Ensure the basket covers the supplied totals, without reducing existing lines."""
    return await service.ensure_active(user.user_id, targets)


@shopping_router.post("/preview", response_model=ShoppingPreviewDTO)
async def preview_shopping_list(
    body: GenerateShoppingListRequestDTO,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
) -> ShoppingPreviewDTO:
    return await service.preview(user.user_id, body)


@shopping_router.post(
    "/generate",
    response_model=GenerateShoppingListResponseDTO,
    status_code=status.HTTP_201_CREATED,
)
async def post_shopping_list_generation(
    body: GenerateShoppingListRequestDTO,
    response: Response,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
    idempotency_key: Annotated[str, Header(alias="Idempotency-Key", min_length=1)],
) -> GenerateShoppingListResponseDTO:
    """Generate the active shopping list for one owned meal plan."""
    result = await service.generate(user.user_id, body, idempotency_key)
    response.status_code = result.status_code
    return result.body


@shopping_router.get("", response_model=ShoppingListCollectionResponseDTO)
async def get_shopping_lists(
    query: Annotated[ShoppingListQueryDTO, Depends()],
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
) -> ShoppingListCollectionResponseDTO:
    """List the caller's shopping-list summaries without loading their items."""
    return await service.list_lists(user.user_id, query)


@shopping_router.get("/{list_id}", response_model=ShoppingListDTO)
async def get_shopping_list(
    list_id: UUID,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
) -> ShoppingListDTO:
    """Read one owned shopping list and its source metadata."""
    return await service.get(user.user_id, list_id)


@shopping_router.post(
    "/{list_id}/items",
    response_model=ShoppingListItemDTO,
    status_code=status.HTTP_201_CREATED,
)
async def post_shopping_list_item(
    list_id: UUID,
    body: CreateShoppingItemRequestDTO,
    response: Response,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
    idempotency_key: Annotated[str, Header(alias="Idempotency-Key", min_length=1)],
) -> ShoppingListItemDTO:
    """Add an unchecked manual item without creating inventory."""
    result = await service.add_item(user.user_id, list_id, body, idempotency_key)
    response.status_code = result.status_code
    return result.body


@shopping_router.patch("/{list_id}/items/{item_id}", response_model=ShoppingListItemDTO)
async def patch_shopping_list_item(
    path: Annotated[ShoppingItemPath, Depends(get_shopping_item_path)],
    body: UpdateShoppingListItemRequestDTO,
    response: Response,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
    idempotency_key: Annotated[str, Header(alias="Idempotency-Key", min_length=1)],
) -> ShoppingListItemDTO:
    """Edit a manual item or atomically add a purchased item to inventory."""
    result = await service.update_item(
        user.user_id, path.list_id, path.item_id, body, idempotency_key
    )
    response.status_code = result.status_code
    return result.body


@shopping_router.delete(
    "/{list_id}/items/{item_id}", status_code=status.HTTP_204_NO_CONTENT
)
async def delete_shopping_list_item(
    list_id: UUID,
    item_id: UUID,
    user: Annotated[AuthenticatedUser, Depends(require_authentication)],
    service: Annotated[ShoppingService, Depends(get_shopping_service)],
    idempotency_key: Annotated[str, Header(alias="Idempotency-Key", min_length=1)],
) -> Response:
    """Remove an unchecked manual reminder from an active shopping list."""
    response_status = await service.remove_item(
        user.user_id, list_id, item_id, idempotency_key
    )
    return Response(status_code=response_status)
