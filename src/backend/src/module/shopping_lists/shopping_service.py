"""Database-backed shopping lists with atomic inventory synchronisation."""

import json
from dataclasses import dataclass, field
from datetime import UTC, datetime
from decimal import ROUND_CEILING, Decimal
from hashlib import sha256
from typing import Generic, TypeVar, cast
from uuid import UUID

from fastapi import HTTPException, status
from pydantic import BaseModel
from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload

from AI.meal_planning.pantry import ProjectedPantry, Stock, normalized_amount
from AI.scaling import DRINKING_WATER_CODE
from src.model.enum_model import (
    ExpirationSource,
    InventoryBatchStatus,
    InventoryBatchType,
    MealPlanItemStatus,
    MeasurementUnit,
    ShoppingListStatus,
)
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.shelf_life_rule_model import ShelfLifeRuleModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.model.shopping_list_item_model import ShoppingListItemModel
from src.model.shopping_list_model import ShoppingListModel
from src.model.shopping_mutation_receipt_model import ShoppingMutationReceiptModel
from src.model.user_model import UserModel
from src.module.inventory.inventory_dto import CreateInventoryBatchRequestDTO
from src.module.inventory.inventory_service import InventoryService
from src.module.meal_plans import meal_plan_time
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
    ShoppingListSummaryDTO,
    ShoppingPurchaseDTO,
    ShoppingMealScopeDTO,
    ShoppingPreviewDTO,
    ShoppingPreviewLineDTO,
    UpdateShoppingListItemRequestDTO,
)
from src.service.fefo_service import are_units_compatible, convert_quantity
from src.service.recipe_quantity import (
    is_optional_line,
    scale_recipe_ingredient_quantity,
)


class ShoppingListNotFoundError(HTTPException):
    """Hide whether an unknown list belongs to another user."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Shopping list was not found",
        )


class ShoppingListItemNotFoundError(HTTPException):
    """Hide whether an unknown item belongs to an owned shopping list."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Shopping list item was not found",
        )


class ShoppingMealPlanNotFoundError(HTTPException):
    """Reject a list generation request outside the current user's plans."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Meal plan was not found",
        )


class ShoppingIngredientNotFoundError(HTTPException):
    """Reject a manual item that names an unknown catalog ingredient."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Ingredient was not found",
        )


class ShoppingListConflictError(HTTPException):
    """Reject unsafe edits and lifecycle transitions."""

    def __init__(self, detail: str) -> None:
        super().__init__(status_code=status.HTTP_409_CONFLICT, detail=detail)


ReceiptDTO = TypeVar("ReceiptDTO", bound=BaseModel)


@dataclass(frozen=True, slots=True)
class ShoppingMutationResult(Generic[ReceiptDTO]):
    """A public mutation snapshot and the status code that created it."""

    status_code: int
    body: ReceiptDTO


@dataclass(frozen=True, slots=True)
class _MutationReceiptRequest:
    """Canonical receipt lookup scope derived before a shopping mutation."""

    user_id: UUID
    method: str
    request_path: str
    idempotency_key: str
    key_hash: str
    request_fingerprint: str


@dataclass(slots=True)
class _Requirement:
    """One mergeable recipe requirement before inventory subtraction."""

    master_ingredient_id: UUID
    name: str
    quantity: float
    unit: MeasurementUnit
    recipe_ids: list[str] = field(default_factory=list)
    source_code: str | None = None
    available: float = 0.0


class ShoppingService:
    """Generate and mutate owned lists while keeping inventory and ledger atomic."""

    def __init__(
        self,
        db_session: AsyncSession,
        inventory_service: InventoryService,
    ) -> None:
        self.db_session = db_session
        self.inventory_service = inventory_service

    async def _latest_active(self, user_id: UUID, *, lock: bool = False) -> ShoppingListModel | None:
        statement = (
            select(ShoppingListModel)
            .where(ShoppingListModel.user_id == user_id, ShoppingListModel.status == ShoppingListStatus.ACTIVE)
            .order_by(
                func.coalesce(ShoppingListModel.generated_at, ShoppingListModel.created_at).desc(),
                ShoppingListModel.id.desc(),
            )
            .limit(1)
        )
        return await self.db_session.scalar(statement.with_for_update() if lock else statement)

    async def read_active(self, user_id: UUID) -> ShoppingListDTO | None:
        cart = await self._latest_active(user_id)
        return await self._to_list_dto(cart) if cart is not None else None

    async def ensure_active(
        self, user_id: UUID, targets: list[CartTargetDTO] | None = None,
    ) -> ShoppingListDTO:
        """Reuse the newest active basket; serialize competing first adds by owner."""
        try:
            await self.db_session.execute(
                select(UserModel.id).where(UserModel.id == user_id).with_for_update()
            )
            shopping_list = await self._latest_active(user_id, lock=True)
            if shopping_list is None:
                shopping_list = ShoppingListModel(user_id=user_id, status=ShoppingListStatus.ACTIVE)
                self.db_session.add(shopping_list)
                await self.db_session.flush()
            if targets:
                await self._cover_targets(shopping_list, targets)
            result = await self._to_list_dto(shopping_list)
            await self.db_session.commit()
            return result
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def _cover_targets(self, cart: ShoppingListModel, targets: list[CartTargetDTO]) -> None:
        def base(unit: MeasurementUnit) -> MeasurementUnit:
            if unit == MeasurementUnit.KG:
                return MeasurementUnit.GRAM
            return MeasurementUnit.ML if unit == MeasurementUnit.LITER else unit

        totals: dict[tuple[str, MeasurementUnit], float] = {}
        names: dict[tuple[str, MeasurementUnit], str] = {}
        for target in targets:
            key = (target.name.lower(), base(target.unit))
            totals[key] = totals.get(key, 0.0) + convert_quantity(target.quantity, target.unit, key[1])
            names[key] = target.name

        editable: dict[tuple[str, MeasurementUnit], ShoppingListItemModel] = {}
        rows = await self.db_session.execute(
            select(ShoppingListItemModel, MasterIngredientModel.name)
            .outerjoin(MasterIngredientModel, MasterIngredientModel.id == ShoppingListItemModel.master_ingredient_id)
            .where(ShoppingListItemModel.shopping_list_id == cart.id, ShoppingListItemModel.is_checked.is_(False))
            .order_by(ShoppingListItemModel.id)
        )
        for item, catalog_name in rows.tuples():
            key = ((catalog_name or item.custom_name or "").strip().lower(), base(item.unit))
            if key in totals:
                totals[key] -= convert_quantity(item.missing_quantity, item.unit, key[1])
                if not self._is_generated(item) and not item.source_metadata.get("picked"):
                    editable.setdefault(key, item)

        for key, delta in totals.items():
            if delta <= 1e-9:
                continue
            if key in editable:
                item = editable[key]
                self._update_manual_quantity(item, item.missing_quantity + convert_quantity(delta, key[1], item.unit))
            else:
                self.db_session.add(ShoppingListItemModel(
                    shopping_list_id=cart.id, custom_name=names[key], unit=key[1],
                    required_quantity=delta, available_quantity=0, missing_quantity=delta,
                    is_checked=False, source_metadata={"generated": False, "recipe_ids": []},
                ))
        await self.db_session.flush()

    async def set_selection(self, user_id: UUID, list_id: UUID, body: CartSelectionDTO) -> ShoppingListDTO:
        """Pick without touching stock; transfer the selected source lines in one transaction."""
        try:
            cart = await self._find_list(user_id, list_id, lock=True)
            self._ensure_active(cart)
            rows = list((await self.db_session.scalars(select(ShoppingListItemModel).where(
                ShoppingListItemModel.shopping_list_id == list_id,
                ShoppingListItemModel.id.in_(body.item_ids),
            ).with_for_update())).all())
            if len(rows) != len(body.item_ids):
                raise ShoppingListItemNotFoundError()
            catalog = await self._named_ingredients(rows) if body.action == "transfer" else {}
            for item in rows:
                if item.is_checked or item.source_metadata.get("inventory_batch_id"):
                    if body.action == "transfer":
                        continue  # already transferred, including after a lost response
                    raise ShoppingListConflictError("Item already transferred")
                if item.missing_quantity <= 0:
                    raise ShoppingListConflictError("Nothing to purchase")
                if body.action == "remove":
                    if item.source_metadata.get("picked") or self._is_generated(item):
                        raise ShoppingListConflictError("Only unpurchased manual items can be removed")
                    await self.db_session.delete(item)
                    continue
                if body.action == "transfer":
                    if not item.source_metadata.get("picked"):
                        raise ShoppingListConflictError("Item is no longer selected")
                    ingredient = (await self._find_ingredient(item.master_ingredient_id)
                                  if item.master_ingredient_id else catalog.get(item.custom_name))
                    if ingredient is not None and item.master_ingredient_id is None:
                        item.master_ingredient_id, item.custom_name = ingredient.id, None
                    purchase = body.purchases[item.id]
                    await self._check_item(
                        user_id, item, ingredient, purchase, f"cart:{list_id}",
                        actual_quantity=body.amounts.get(item.id), expiry_origin=purchase.expiry_origin,
                    )
                item.source_metadata = {**item.source_metadata, "picked": body.action == "pick"}
            await self.db_session.flush()
            result = await self._to_list_dto(cart)
            await self.db_session.commit()
            return result
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def _named_ingredients(self, items) -> dict[str, MasterIngredientModel]:
        """Legacy custom lines: only an unambiguous exact catalog name provides identity."""
        names = {item.custom_name for item in items if not item.master_ingredient_id and item.custom_name}
        if not names:
            return {}
        matches = await self.db_session.scalars(select(MasterIngredientModel)
            .options(joinedload(MasterIngredientModel.category)).where(MasterIngredientModel.name.in_(names)))
        unique = {}
        for ingredient in matches:
            unique[ingredient.name] = None if ingredient.name in unique else ingredient
        return {name: ingredient for name, ingredient in unique.items() if ingredient is not None}

    async def generate(
        self,
        user_id: UUID,
        body: GenerateShoppingListRequestDTO,
        idempotency_key: str,
    ) -> ShoppingMutationResult[GenerateShoppingListResponseDTO]:
        """Reconcile unpurchased generated lines; preserve manual and purchased rows."""
        receipt_request = self._receipt_request(
            user_id,
            "POST",
            "/api/shopping-lists/generate",
            idempotency_key,
            body,
        )
        try:
            await self.db_session.execute(
                select(UserModel.id).where(UserModel.id == user_id).with_for_update()
            )
            plan = await self._find_plan(user_id, body.meal_plan_id, lock=True)
            self._validate_scope(plan, body.meal_scope)
            receipt = await self._find_receipt(receipt_request)
            if receipt is not None:
                return self._replay_receipt(receipt, GenerateShoppingListResponseDTO)
            shopping_list = await self._latest_active(user_id, lock=True)
            if shopping_list is None:
                shopping_list = ShoppingListModel(
                    user_id=user_id,
                    status=ShoppingListStatus.ACTIVE,
                )
                self.db_session.add(shopping_list)
                await self.db_session.flush()
            if "meal_scope" in body.model_fields_set:
                shopping_list.plan_scope = (
                    [entry.model_dump(mode="json") for entry in body.meal_scope]
                    if body.meal_scope is not None else None
                )
            elif shopping_list.meal_plan_id != plan.id:
                shopping_list.plan_scope = None
            shopping_list.meal_plan_id = plan.id
            await self._refresh_generated(user_id, shopping_list)
            result = GenerateShoppingListResponseDTO(
                id=shopping_list.id,
                meal_plan_id=shopping_list.meal_plan_id,
                status=shopping_list.status,
                generated_at=shopping_list.generated_at,
            )
            self._record_receipt(receipt_request, status.HTTP_201_CREATED, result)
            await self.db_session.commit()
            return ShoppingMutationResult(status.HTTP_201_CREATED, result)
        except IntegrityError as error:
            receipt = await self._receipt_after_integrity_error(receipt_request)
            if receipt is not None:
                return self._replay_receipt(receipt, GenerateShoppingListResponseDTO)
            raise ShoppingListConflictError("Shopping list generation conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    @staticmethod
    def _validate_scope(plan: MealPlanModel, scope: list[ShoppingMealScopeDTO] | None) -> None:
        if scope and any(not plan.starts_on <= item.planned_for <= plan.ends_on for item in scope):
            raise HTTPException(status_code=422, detail="Meal selection is outside the plan")

    async def preview(self, user_id: UUID, body: GenerateShoppingListRequestDTO) -> ShoppingPreviewDTO:
        plan = await self._find_plan(user_id, body.meal_plan_id, lock=False)
        self._validate_scope(plan, body.meal_scope)
        cart = await self._latest_active(user_id)
        _, lines = await self._prepare_requirements(user_id, plan.id, body.meal_scope, cart)
        return ShoppingPreviewDTO(items=[ShoppingPreviewLineDTO(
            name=req.name, required_quantity=req.quantity, available_quantity=in_stock,
            covered_by_cart=covered, missing_quantity=missing, unit=req.unit,
        ) for req, in_stock, covered, missing in lines])

    async def _prepare_requirements(self, user_id, plan_id, scope, cart, *, lock=False):
        requirements = await self._project_requirements(user_id, plan_id, scope)
        rows = []
        if cart is not None:
            statement = select(ShoppingListItemModel).where(ShoppingListItemModel.shopping_list_id == cart.id)
            rows = list((await self.db_session.execute(statement.with_for_update() if lock else statement)).scalars().all())
        editable = [row for row in rows if self._is_generated(row) and
                    not row.is_checked and not row.source_metadata.get("picked")]
        reserved = [row for row in rows if not row.is_checked and row not in editable]
        named = await self._named_ingredients(reserved)
        lines = []
        for req in requirements:
            in_stock = min(req.quantity, req.available)
            covered = sum(convert_quantity(row.missing_quantity, row.unit, req.unit, req.source_code)
                          for row in reserved if (row.master_ingredient_id or
                          (named[row.custom_name].id if row.custom_name in named else None)) == req.master_ingredient_id
                          and are_units_compatible(row.unit, req.unit, req.source_code))
            covered = min(covered, req.quantity - in_stock)
            lines.append((req, in_stock, covered, max(0.0, req.quantity - in_stock - covered)))
        return rows, lines

    async def _refresh_generated(self, user_id: UUID, cart: ShoppingListModel) -> None:
        # The plan lock serializes generation; the cart lock also serializes purchases.
        await self._find_list(user_id, cart.id, lock=True)
        saved_scope = getattr(cart, "plan_scope", None)
        scope = [ShoppingMealScopeDTO.model_validate(item) for item in saved_scope] if saved_scope else None
        rows, lines = await self._prepare_requirements(user_id, cart.meal_plan_id, scope, cart, lock=True)
        editable = [row for row in rows if self._is_generated(row) and
                    not row.is_checked and not row.source_metadata.get("picked")]
        used = set()
        for req, in_stock, covered, missing in lines:
            if missing <= 1e-9:
                continue
            row = next((row for row in editable if row.id not in used and
                        row.master_ingredient_id == req.master_ingredient_id and row.unit == req.unit), None)
            if row is None:
                row = ShoppingListItemModel(shopping_list_id=cart.id,
                    master_ingredient_id=req.master_ingredient_id, unit=req.unit,
                    is_checked=False)
                self.db_session.add(row)
            else:
                used.add(row.id)
            row.required_quantity = req.quantity
            row.available_quantity = in_stock
            row.missing_quantity = missing
            row.source_metadata = {"generated": True, "recipe_ids": req.recipe_ids,
                                   "covered_by_cart": min(covered, req.quantity - in_stock)}
        for row in editable:
            if row.id not in used:
                await self.db_session.delete(row)
        cart.generated_at = datetime.now(UTC)

    async def get(self, user_id: UUID, list_id: UUID) -> ShoppingListDTO:
        """Read one owned list and all of its traceable line items."""
        try:
            shopping_list = await self._find_list(user_id, list_id, lock=False)
            return await self._to_list_dto(shopping_list)
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def list_lists(
        self,
        user_id: UUID,
        query: ShoppingListQueryDTO,
    ) -> ShoppingListCollectionResponseDTO:
        """List one user's shopping-list metadata in deterministic newest-first order."""
        filters = [ShoppingListModel.user_id == user_id]
        if query.list_status is not None:
            filters.append(ShoppingListModel.status == query.list_status)
        if query.meal_plan_id is not None:
            filters.append(ShoppingListModel.meal_plan_id == query.meal_plan_id)
        try:
            total = int(
                (
                    await self.db_session.execute(
                        select(func.count())
                        .select_from(ShoppingListModel)
                        .where(*filters)
                    )
                ).scalar_one()
            )
            result = await self.db_session.execute(
                select(ShoppingListModel)
                .where(*filters)
                .order_by(
                    ShoppingListModel.created_at.desc(),
                    ShoppingListModel.id.desc(),
                )
                .offset(query.offset)
                .limit(query.limit)
            )
            return ShoppingListCollectionResponseDTO(
                items=[
                    self._to_summary_dto(shopping_list)
                    for shopping_list in result.scalars().all()
                ],
                total=total,
                limit=query.limit,
                offset=query.offset,
            )
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def add_item(
        self,
        user_id: UUID,
        list_id: UUID,
        body: CreateShoppingItemRequestDTO,
        idempotency_key: str,
    ) -> ShoppingMutationResult[ShoppingListItemDTO]:
        """Persist an unchecked manual reminder without changing inventory."""
        receipt_request = self._receipt_request(
            user_id,
            "POST",
            f"/api/shopping-lists/{list_id}/items",
            idempotency_key,
            body,
        )
        try:
            shopping_list = await self._find_list(user_id, list_id, lock=True)
            receipt = await self._find_receipt(receipt_request)
            if receipt is not None:
                return self._replay_receipt(receipt, ShoppingListItemDTO)
            self._ensure_active(shopping_list)
            ingredient = await self._find_ingredient(body.master_ingredient_id)
            item = ShoppingListItemModel(
                shopping_list_id=shopping_list.id,
                master_ingredient_id=body.master_ingredient_id,
                custom_name=body.custom_name,
                required_quantity=body.quantity,
                available_quantity=0.0,
                missing_quantity=body.quantity,
                unit=body.unit,
                estimated_cost=body.estimated_cost,
                is_checked=False,
                source_metadata={"generated": False, "recipe_ids": []},
            )
            self.db_session.add(item)
            await self.db_session.flush()
            result = self._to_item_dto(item, ingredient.name if ingredient else None)
            self._record_receipt(receipt_request, status.HTTP_201_CREATED, result)
            await self.db_session.commit()
            return ShoppingMutationResult(status.HTTP_201_CREATED, result)
        except IntegrityError as error:
            receipt = await self._receipt_after_integrity_error(receipt_request)
            if receipt is not None:
                return self._replay_receipt(receipt, ShoppingListItemDTO)
            raise ShoppingListConflictError("Shopping item creation conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def update_item(
        self,
        user_id: UUID,
        list_id: UUID,
        item_id: UUID,
        body: UpdateShoppingListItemRequestDTO,
        idempotency_key: str,
    ) -> ShoppingMutationResult[ShoppingListItemDTO]:
        """Edit an unchecked manual item or atomically sync a checked purchase."""
        receipt_request = self._receipt_request(
            user_id,
            "PATCH",
            f"/api/shopping-lists/{list_id}/items/{item_id}",
            idempotency_key,
            body,
        )
        try:
            shopping_list = await self._find_list(user_id, list_id, lock=True)
            receipt = await self._find_receipt(receipt_request)
            if receipt is not None:
                return self._replay_receipt(receipt, ShoppingListItemDTO)
            self._ensure_active(shopping_list)
            item = await self._find_item(shopping_list.id, item_id, lock=True)
            ingredient = await self._find_ingredient(item.master_ingredient_id)
            if body.quantity is not None:
                self._update_manual_quantity(item, body.quantity)
            if body.estimated_cost is not None:
                self._update_manual_cost(item, body.estimated_cost)
            if body.checked is True:
                await self._check_item(
                    user_id,
                    item,
                    ingredient,
                    body.purchase,
                    idempotency_key,
                )
            elif body.checked is False:
                if item.source_metadata.get("inventory_batch_id"):
                    raise ShoppingListConflictError(
                        "Purchased items already in inventory cannot be unchecked"
                    )
                item.is_checked = False
            result = self._to_item_dto(item, ingredient.name if ingredient else None)
            self._record_receipt(receipt_request, status.HTTP_200_OK, result)
            await self.db_session.commit()
            return ShoppingMutationResult(status.HTTP_200_OK, result)
        except IntegrityError as error:
            receipt = await self._receipt_after_integrity_error(receipt_request)
            if receipt is not None:
                return self._replay_receipt(receipt, ShoppingListItemDTO)
            raise ShoppingListConflictError("Shopping item update conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def remove_item(
        self,
        user_id: UUID,
        list_id: UUID,
        item_id: UUID,
        idempotency_key: str,
    ) -> int:
        """Remove only an unchecked manual reminder from an owned active list."""
        receipt_request = self._receipt_request(
            user_id,
            "DELETE",
            f"/api/shopping-lists/{list_id}/items/{item_id}",
            idempotency_key,
            None,
        )
        try:
            shopping_list = await self._find_list(user_id, list_id, lock=True)
            receipt = await self._find_receipt(receipt_request)
            if receipt is not None:
                return self._replay_delete_receipt(receipt)
            self._ensure_active(shopping_list)
            item = await self._find_item(shopping_list.id, item_id, lock=True)
            if self._is_generated(item):
                raise ShoppingListConflictError("Generated shopping items cannot be deleted")
            if item.is_checked:
                raise ShoppingListConflictError("Checked shopping items cannot be deleted")
            await self.db_session.delete(item)
            self._record_receipt(receipt_request, status.HTTP_204_NO_CONTENT, None)
            await self.db_session.commit()
            return status.HTTP_204_NO_CONTENT
        except IntegrityError as error:
            receipt = await self._receipt_after_integrity_error(receipt_request)
            if receipt is not None:
                return self._replay_delete_receipt(receipt)
            raise ShoppingListConflictError("Shopping item deletion conflicted") from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    @staticmethod
    def _receipt_request(
        user_id: UUID,
        method: str,
        request_path: str,
        idempotency_key: str,
        body: BaseModel | None,
    ) -> _MutationReceiptRequest:
        canonical_path = request_path.partition("?")[0]
        payload = body.model_dump(mode="json", exclude_unset=True) if body else {}
        serialized_payload = json.dumps(
            payload,
            sort_keys=True,
            separators=(",", ":"),
            ensure_ascii=True,
        )
        return _MutationReceiptRequest(
            user_id=user_id,
            method=method,
            request_path=canonical_path,
            idempotency_key=idempotency_key,
            key_hash=sha256(idempotency_key.encode()).hexdigest(),
            request_fingerprint=sha256(serialized_payload.encode()).hexdigest(),
        )

    async def _find_receipt(
        self,
        request: _MutationReceiptRequest,
    ) -> ShoppingMutationReceiptModel | None:
        receipt = (
            await self.db_session.execute(
                select(ShoppingMutationReceiptModel).where(
                    ShoppingMutationReceiptModel.user_id == request.user_id,
                    ShoppingMutationReceiptModel.method == request.method,
                    ShoppingMutationReceiptModel.request_path == request.request_path,
                    ShoppingMutationReceiptModel.key_hash == request.key_hash,
                )
            )
        ).scalar_one_or_none()
        if receipt is not None and (
            receipt.idempotency_key != request.idempotency_key
            or receipt.request_fingerprint != request.request_fingerprint
        ):
            raise ShoppingListConflictError(
                "Idempotency key was reused with a different request"
            )
        return receipt

    async def _receipt_after_integrity_error(
        self,
        request: _MutationReceiptRequest,
    ) -> ShoppingMutationReceiptModel | None:
        """Reset a failed transaction before reading a concurrent receipt winner."""
        await self.db_session.rollback()
        return await self._find_receipt(request)

    @staticmethod
    def _replay_receipt(
        receipt: ShoppingMutationReceiptModel,
        dto_type: type[ReceiptDTO],
    ) -> ShoppingMutationResult[ReceiptDTO]:
        if receipt.response_body is None:
            raise ShoppingListConflictError("Stored shopping receipt has no response body")
        return ShoppingMutationResult(
            receipt.response_status,
            dto_type.model_validate(receipt.response_body),
        )

    @staticmethod
    def _replay_delete_receipt(receipt: ShoppingMutationReceiptModel) -> int:
        if receipt.response_status != status.HTTP_204_NO_CONTENT:
            raise ShoppingListConflictError("Stored shopping receipt has an invalid status")
        return receipt.response_status

    def _record_receipt(
        self,
        request: _MutationReceiptRequest,
        response_status: int,
        response_body: BaseModel | None,
    ) -> None:
        self.db_session.add(
            ShoppingMutationReceiptModel(
                user_id=request.user_id,
                method=request.method,
                request_path=request.request_path,
                idempotency_key=request.idempotency_key,
                key_hash=request.key_hash,
                request_fingerprint=request.request_fingerprint,
                response_status=response_status,
                response_body=(
                    cast(dict[str, object], response_body.model_dump(mode="json"))
                    if response_body is not None
                    else None
                ),
            )
        )

    async def _check_item(
        self,
        user_id: UUID,
        item: ShoppingListItemModel,
        ingredient: MasterIngredientModel | None,
        purchase: ShoppingPurchaseDTO | None,
        idempotency_key: str,
        *, actual_quantity: float | None = None, expiry_origin: str | None = None,
    ) -> None:
        metadata = dict(item.source_metadata)
        if item.is_checked or metadata.get("inventory_batch_id") is not None:
            item.is_checked = True
            return
        if purchase is None:
            raise ValueError("purchase is required when checked is true")
        quantity = item.missing_quantity if self._is_generated(item) else item.required_quantity
        if actual_quantity is not None:
            quantity = actual_quantity
        metadata["purchased_quantity"] = quantity
        batch = await self.inventory_service.stage_batch(
            user_id,
            self._purchase_batch_request(item, ingredient, quantity, purchase),
            f"{idempotency_key}:{item.id}",
            reason="Shopping item purchase",
        )
        if expiry_origin and purchase.expires_at is not None:
            batch.expiration_source = ExpirationSource.USER_OVERRIDE if expiry_origin == "custom" else ExpirationSource.ESTIMATED
            metadata["expiry_origin"] = expiry_origin
        metadata["inventory_batch_id"] = str(batch.id)
        item.source_metadata = metadata
        item.is_checked = True

    async def _find_plan(
        self, user_id: UUID, plan_id: UUID, *, lock: bool
    ) -> MealPlanModel:
        statement = select(MealPlanModel).where(
            MealPlanModel.id == plan_id,
            MealPlanModel.user_id == user_id,
        )
        if lock:
            statement = statement.with_for_update()
        plan = (await self.db_session.execute(statement)).scalar_one_or_none()
        if plan is None:
            raise ShoppingMealPlanNotFoundError()
        return plan

    async def _find_active_list(
        self, user_id: UUID, plan_id: UUID
    ) -> ShoppingListModel | None:
        statement = (
            select(ShoppingListModel)
            .where(
                ShoppingListModel.user_id == user_id,
                ShoppingListModel.meal_plan_id == plan_id,
                ShoppingListModel.status == ShoppingListStatus.ACTIVE,
            )
            .order_by(ShoppingListModel.created_at.desc())
            .limit(1)
        )
        return (await self.db_session.execute(statement)).scalar_one_or_none()

    async def _find_list(
        self, user_id: UUID, list_id: UUID, *, lock: bool
    ) -> ShoppingListModel:
        statement = select(ShoppingListModel).where(
            ShoppingListModel.id == list_id,
            ShoppingListModel.user_id == user_id,
        )
        if lock:
            statement = statement.with_for_update()
        shopping_list = (await self.db_session.execute(statement)).scalar_one_or_none()
        if shopping_list is None:
            raise ShoppingListNotFoundError()
        return shopping_list

    async def _find_item(
        self, list_id: UUID, item_id: UUID, *, lock: bool
    ) -> ShoppingListItemModel:
        statement = select(ShoppingListItemModel).where(
            ShoppingListItemModel.id == item_id,
            ShoppingListItemModel.shopping_list_id == list_id,
        )
        if lock:
            statement = statement.with_for_update()
        item = (await self.db_session.execute(statement)).scalar_one_or_none()
        if item is None:
            raise ShoppingListItemNotFoundError()
        return item

    async def _find_ingredient(
        self, ingredient_id: UUID | None
    ) -> MasterIngredientModel | None:
        if ingredient_id is None:
            return None
        ingredient = (
            await self.db_session.execute(
                select(MasterIngredientModel).where(
                    MasterIngredientModel.id == ingredient_id,
                )
            )
        ).scalar_one_or_none()
        if ingredient is None:
            raise ShoppingIngredientNotFoundError()
        return ingredient

    async def _project_requirements(
        self, user_id: UUID, plan_id: UUID, scope: list[ShoppingMealScopeDTO] | None,
    ) -> list[_Requirement]:
        """Allocate all open reservations once; scope controls reporting, not stock ownership."""
        now = meal_plan_time.meal_plan_now()
        selected = {(entry.planned_for, entry.meal_slot) for entry in scope} if scope is not None else None
        result = await self.db_session.execute(
            select(
                MealPlanItemModel,
                RecipeModel,
                RecipeIngredientModel,
                MasterIngredientModel,
            )
            .join(MealPlanModel, MealPlanModel.id == MealPlanItemModel.meal_plan_id)
            .join(RecipeModel, RecipeModel.id == MealPlanItemModel.recipe_id)
            .join(
                RecipeIngredientModel,
                RecipeIngredientModel.recipe_id == RecipeModel.id,
            )
            .join(
                MasterIngredientModel,
                MasterIngredientModel.id == RecipeIngredientModel.master_ingredient_id,
            )
            .options(joinedload(MasterIngredientModel.category))
            .where(
                MealPlanModel.user_id == user_id,
                MealPlanItemModel.planned_for >= now.date(),
                MealPlanItemModel.status == MealPlanItemStatus.PLANNED,
            ).order_by(MealPlanItemModel.created_at, MealPlanItemModel.id, RecipeIngredientModel.id)
        )
        demands = []
        codes = {}
        for item, recipe, ingredient, master in result.tuples().all():
            if meal_plan_time.slot_is_past(item.planned_for, item.meal_slot, now):
                continue
            if master.source_code == DRINKING_WATER_CODE or is_optional_line(ingredient, master):
                continue
            quantity = float(
                scale_recipe_ingredient_quantity(
                    ingredient,
                    master,
                    Decimal(str(item.servings)) / recipe.default_servings,
                )
            )
            key = master.source_code or str(master.id)
            codes[master.id] = key
            include = item.meal_plan_id == plan_id and (
                selected is None or (item.planned_for, item.meal_slot) in selected
            )
            demands.append((meal_plan_time.planned_use_at(item.planned_for, item.meal_slot, now),
                            include, key, master, recipe.id, ingredient.unit, quantity))
        if not any(demand[1] for demand in demands):
            return []
        batches = (await self.db_session.execute(select(InventoryBatchModel).where(
            InventoryBatchModel.user_id == user_id,
            InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
            InventoryBatchModel.batch_type == InventoryBatchType.RAW_INGREDIENT,
            InventoryBatchModel.freshcheck_spoiled_at.is_(None),
            InventoryBatchModel.current_quantity > 0,
            InventoryBatchModel.master_ingredient_id.in_(codes),
            or_(InventoryBatchModel.expires_at.is_(None), InventoryBatchModel.expires_at > now),
        ))).scalars().all()
        projection = ProjectedPantry(
            Stock(codes[b.master_ingredient_id], b.unit.value, b.current_quantity,
                  b.expires_at.replace(tzinfo=UTC) if b.expires_at and b.expires_at.tzinfo is None else b.expires_at)
            for b in batches
        )
        requirements: list[_Requirement] = []
        for at, include, code, master, recipe_id, unit, quantity in demands:
            parsed = normalized_amount(quantity, unit.value, ROUND_CEILING, code)
            covered = 0.0
            if parsed is not None:
                base_unit, needed = parsed
                used = projection.allocate(at, (code, base_unit), needed)
                if include and used:
                    covered = quantity if used == needed else convert_quantity(
                        used / 1000, MeasurementUnit(base_unit), unit, master.source_code
                    )
            if include:
                self._merge_requirement(requirements, _Requirement(
                    master.id, master.name, quantity, unit, [str(recipe_id)], master.source_code, covered
                ))
        return requirements

    async def _to_list_dto(self, shopping_list: ShoppingListModel) -> ShoppingListDTO:
        result = await self.db_session.execute(
            select(ShoppingListItemModel, MasterIngredientModel)
            .options(joinedload(MasterIngredientModel.category))
            .outerjoin(
                MasterIngredientModel,
                MasterIngredientModel.id == ShoppingListItemModel.master_ingredient_id,
            )
            .where(ShoppingListItemModel.shopping_list_id == shopping_list.id)
            .order_by(ShoppingListItemModel.created_at, ShoppingListItemModel.id)
        )
        rows = result.tuples().all()
        named = await self._named_ingredients(item for item, _ in rows)
        masters = [m for item, ingredient in rows if (m := ingredient or named.get(item.custom_name))]
        rules: dict[UUID, dict] = {}
        if masters:
            applicable = select(ShelfLifeRuleModel).where(or_(
                ShelfLifeRuleModel.master_ingredient_id.in_({m.id for m in masters}),
                ShelfLifeRuleModel.category_id.in_({m.category_id for m in masters}),
            ))
            for rule in await self.db_session.scalars(applicable):
                rules.setdefault(rule.master_ingredient_id or rule.category_id, {})[rule.storage_mode] = rule.default_days
        return ShoppingListDTO(
            id=shopping_list.id,
            meal_plan_id=shopping_list.meal_plan_id,
            status=shopping_list.status,
            generated_at=shopping_list.generated_at,
            items=[
                self._to_item_dto(item, resolved.name if resolved else None).model_copy(update={
                    "category": resolved.category.name if resolved else "",
                    "default_storage_mode": resolved.default_storage_mode if resolved else None,
                    "storage_days": (rules.get(resolved.category_id, {}) | rules.get(resolved.id, {})) if resolved else {},
                    "master_ingredient_id": resolved.id if resolved else item.master_ingredient_id,
                })
                for item, ingredient in rows
                for resolved in (ingredient or named.get(item.custom_name),)
            ],
        )

    @staticmethod
    def _merge_requirement(
        requirements: list[_Requirement], candidate: _Requirement
    ) -> None:
        for requirement in requirements:
            if (
                requirement.master_ingredient_id == candidate.master_ingredient_id
                and are_units_compatible(candidate.unit, requirement.unit, requirement.source_code)
            ):
                requirement.quantity += convert_quantity(
                    candidate.quantity, candidate.unit, requirement.unit, requirement.source_code
                )
                requirement.available += convert_quantity(
                    candidate.available, candidate.unit, requirement.unit, requirement.source_code
                )
                requirement.recipe_ids.extend(candidate.recipe_ids)
                return
        requirements.append(candidate)

    @staticmethod
    def _ensure_active(shopping_list: ShoppingListModel) -> None:
        if shopping_list.status is not ShoppingListStatus.ACTIVE:
            raise ShoppingListConflictError("Shopping list is archived")

    @staticmethod
    def _is_generated(item: ShoppingListItemModel) -> bool:
        return item.source_metadata.get("generated") is True

    @staticmethod
    def _update_manual_quantity(item: ShoppingListItemModel, quantity: float) -> None:
        if item.is_checked or ShoppingService._is_generated(item):
            raise ShoppingListConflictError("Only unchecked manual items can be edited")
        item.required_quantity = quantity
        item.missing_quantity = quantity

    @staticmethod
    def _update_manual_cost(item: ShoppingListItemModel, cost: float) -> None:
        if item.is_checked or ShoppingService._is_generated(item):
            raise ShoppingListConflictError("Only unchecked manual items can be edited")
        item.estimated_cost = cost

    @staticmethod
    def _purchase_batch_request(
        item: ShoppingListItemModel,
        ingredient: MasterIngredientModel | None,
        quantity: float,
        purchase: ShoppingPurchaseDTO,
    ) -> CreateInventoryBatchRequestDTO:
        storage_mode = purchase.storage_mode
        if storage_mode is None and ingredient is not None:
            storage_mode = ingredient.default_storage_mode
        if storage_mode is None:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
                detail="purchase.storage_mode is required when no catalog default exists",
            )
        return CreateInventoryBatchRequestDTO(
            master_ingredient_id=item.master_ingredient_id,
            custom_name=item.custom_name,
            quantity=quantity,
            unit=item.unit,
            storage_mode=storage_mode,
            **purchase.model_dump(exclude={"storage_mode", "expiry_origin"}),
        )

    @staticmethod
    def _to_summary_dto(
        shopping_list: ShoppingListModel,
    ) -> ShoppingListSummaryDTO:
        """Map only collection fields so list reads never load item rows."""
        return ShoppingListSummaryDTO(
            id=shopping_list.id,
            meal_plan_id=shopping_list.meal_plan_id,
            status=shopping_list.status,
            generated_at=shopping_list.generated_at,
            created_at=shopping_list.created_at,
            updated_at=shopping_list.updated_at,
        )

    @staticmethod
    def _to_item_dto(
        item: ShoppingListItemModel, ingredient_name: str | None
    ) -> ShoppingListItemDTO:
        metadata = item.source_metadata
        raw_recipe_ids = metadata.get("recipe_ids", [])
        source_recipe_ids = (
            [recipe_id for recipe_id in raw_recipe_ids if isinstance(recipe_id, str)]
            if isinstance(raw_recipe_ids, list)
            else []
        )
        raw_batch_id = metadata.get("inventory_batch_id")
        try:
            inventory_batch_id = (
                UUID(raw_batch_id) if isinstance(raw_batch_id, str) else None
            )
        except ValueError:
            inventory_batch_id = None
        return ShoppingListItemDTO(
            id=item.id,
            master_ingredient_id=item.master_ingredient_id,
            custom_name=item.custom_name,
            name=ingredient_name or item.custom_name or "Unknown ingredient",
            required_quantity=item.required_quantity,
            available_quantity=item.available_quantity,
            missing_quantity=item.missing_quantity,
            unit=item.unit,
            estimated_cost=item.estimated_cost,
            is_checked=item.is_checked,
            picked=bool(metadata.get("picked")) and not item.is_checked,
            purchased_quantity=metadata.get("purchased_quantity"),
            is_generated=ShoppingService._is_generated(item),
            source_recipe_ids=source_recipe_ids,
            inventory_batch_id=inventory_batch_id,
        )
