"""AI-backed recommendation orchestration for authenticated users."""

from collections.abc import Callable
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from uuid import UUID

from sqlalchemy import and_, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from starlette.concurrency import run_in_threadpool

from AI.catalog.master_index import URGENT_HOURS, merge_pantry_items
from AI.ingredient_names import normalize_text
from AI.recommendation.culinary_adaptations import SUPPORTED_HEALTH_CONDITIONS
from AI.recommendation.engine import (
    EngineRescuedItem,
    RecommendationEngine,
)
from src.model.enum_model import InventoryBatchStatus, MeasurementUnit
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.recipe_model import RecipeModel
from src.model.user_model import UserModel
from src.module.recommendations.recommendation_dto import (
    MockRecommendationAnalysisDTO,
    RecommendationItemDTO,
    RecommendationListResponseDTO,
    RecommendationPantryItemDTO,
    RecommendationRequestDTO,
    RecommendationRescuedItemDTO,
    RecommendationTimingsDTO,
)
from src.module.recommendations.recommendation_mapper import to_recommendation_item
from src.module.user.nutrition_profile import (
    INVALID_STORED_SAFETY_VALUE,
    PersonalizationContext,
    UserNutritionProfile,
    parse_nutrition_profile,
    parse_personalization_context,
)
from src.service.fefo_service import (
    FEFOCandidate,
    FEFOService,
    are_units_compatible,
    convert_quantity,
)

# Batches expiring inside the AI urgency window count as rescued when cooked.
_RESCUE_WINDOW = timedelta(hours=URGENT_HOURS)


@dataclass(frozen=True, slots=True)
class _StockBatch:
    """One active batch reduced to what pantry enrichment and rescue need."""

    batch_id: UUID
    source_code: str | None
    grams: float | None
    expires_at: datetime | None
    created_at: datetime


_StockByName = dict[str, list[_StockBatch]]


class _RankerPantryItem(RecommendationPantryItemDTO):
    """Internal enrichment, never accepted from the HTTP client."""

    expiring_g: float


class _RankerRequest(RecommendationRequestDTO):
    items: list[_RankerPantryItem]


class RecommendationAIService:
    """Forward structured requests and map AI rankings to backend recipes."""

    def __init__(
        self,
        db_session: AsyncSession,
        engine: RecommendationEngine,
        clock: Callable[[], datetime] | None = None,
    ) -> None:
        self._db_session = db_session
        self._engine = engine
        self._clock = clock or (lambda: datetime.now(UTC))
        self._fefo = FEFOService()

    async def recommend(
        self,
        _user_id: UUID,
        body: RecommendationRequestDTO,
    ) -> RecommendationListResponseDTO:
        """Return calibrated AI rankings backed by the backend recipe catalog."""
        now = self._clock()
        stock, effective_request, profile_ctx = await self._prepare_request(
            _user_id, body, now
        )
        ai_response = await run_in_threadpool(
            lambda: self._engine.recommend(
                effective_request,
                profile_context=profile_ctx.as_dict(),
            )
        )

        warnings: list[str] = []
        if effective_request.allergies:
            warnings.append("ALLERGEN_CHECK_REQUIRED")
        if ai_response.status == "empty" and effective_request.items:
            if ai_response.empty_reason == "filtered":
                warnings.append("NO_MATCH_AFTER_FILTERS")
            elif ai_response.empty_reason == "no_candidates":
                warnings.append("NO_CANDIDATE_MATCH")
        if INVALID_STORED_SAFETY_VALUE in (
            *effective_request.scenario_types,
            *effective_request.allergies,
            effective_request.diet,
        ):
            warnings.append("INVALID_STORED_SAFETY_PROFILE")
        has_supported_health = any(
            scenario in SUPPORTED_HEALTH_CONDITIONS
            for scenario in effective_request.scenario_types
        )
        if has_supported_health:
            warnings.append("HEALTH_CONDITION_GUIDANCE_ONLY")
        if effective_request.allergies or any(
            scenario
            not in {
                "an_chay",
                "chay",
                "an_chay_ram_mung_mot",
                "custom",
                *SUPPORTED_HEALTH_CONDITIONS,
            }
            for scenario in effective_request.scenario_types
        ):
            warnings.append("SAFETY_VERIFICATION_UNAVAILABLE")
        recipes = await self._load_recipes(
            [recommendation.id for recommendation in ai_response.recommendations]
        )
        recipe_by_id = {recipe.id: recipe for recipe in recipes}
        pantry_by_name = {
            normalize_text(item.name): item for item in effective_request.items
        }
        items: list[RecommendationItemDTO] = []
        for recommendation in ai_response.recommendations:
            recipe = recipe_by_id.get(recommendation.id)
            if recipe is None:
                warnings.append(f"UNKNOWN_RECIPE_ID:{recommendation.id}")
                continue
            rescued_details = [
                detail
                for requirement in recommendation.rescued_requirements
                if (
                    detail := self._rescue_detail(
                        requirement,
                        pantry_by_name,
                        stock,
                        now,
                    )
                )
                is not None
            ]
            items.append(
                to_recommendation_item(
                    recommendation,
                    recipe,
                    rescued_details,
                    rank=len(items) + 1,
                )
            )

        summary = (
            ai_response.message
            if ai_response.status == "empty" and ai_response.message
            else (
                "Recommendations were ranked from the supplied pantry and preferences."
            )
        )

        return RecommendationListResponseDTO(
            request=effective_request,
            contract_version=ai_response.contract_version,
            model_version=ai_response.model_version,
            catalog_revision=ai_response.catalog_revision,
            ranker_model=ai_response.ranker_model,
            timings=RecommendationTimingsDTO(**ai_response.timings.model_dump()),
            analysis=MockRecommendationAnalysisDTO(
                intent="meal_recommendation",
                summary=summary,
                is_mock=False,
            ),
            items=items,
            warnings=warnings,
            safety_diagnostic=getattr(ai_response, "safety_diagnostic", None),
        )

    async def _prepare_request(
        self,
        user_id: UUID,
        body: RecommendationRequestDTO,
        now: datetime,
    ) -> tuple[_StockByName, RecommendationRequestDTO, PersonalizationContext]:
        """Enrich pantry stock and attach authoritative nutrition preferences."""
        if not body.items:
            return {}, body, PersonalizationContext()
        preferences = await self._load_user_preferences(user_id)
        profile = parse_nutrition_profile(preferences)
        profile_ctx = parse_personalization_context(preferences)
        stock = await self._load_stock(user_id)
        snapshot = getattr(self._engine, "snapshot", None)
        effective_request = _with_user_profile(
            _with_saved_stock(body, stock, now, snapshot),
            profile,
        )
        return stock, effective_request, profile_ctx

    async def _load_user_preferences(self, user_id: UUID) -> dict[str, object]:
        """Read the authenticated user's persisted preferences JSONB."""
        result = await self._db_session.execute(
            select(UserModel.preferences).where(UserModel.id == user_id)
        )
        raw = result.scalar_one_or_none()
        return raw if isinstance(raw, dict) else {}

    async def _load_stock(self, user_id: UUID) -> _StockByName:
        """Group the user's active batches by normalized pantry name."""
        result = await self._db_session.execute(
            select(
                InventoryBatchModel.id,
                InventoryBatchModel.custom_name,
                MasterIngredientModel.name,
                MasterIngredientModel.source_code,
                InventoryBatchModel.current_quantity,
                InventoryBatchModel.unit,
                # Keep unusable rows as evidence: absence would trigger the manual-item fallback.
                func.coalesce(
                    InventoryBatchModel.freshcheck_spoiled_at,
                    InventoryBatchModel.expires_at,
                ),
                InventoryBatchModel.created_at,
            )
            .outerjoin(
                MasterIngredientModel,
                MasterIngredientModel.id == InventoryBatchModel.master_ingredient_id,
            )
            .where(
                InventoryBatchModel.user_id == user_id,
                or_(
                    and_(
                        InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
                        InventoryBatchModel.current_quantity > 0,
                    ),
                    # A stale pantry request after disposal must not revive a spoiled ingredient.
                    InventoryBatchModel.freshcheck_spoiled_at.is_not(None),
                ),
            )
        )
        stock: _StockByName = {}
        for (
            batch_id,
            custom_name,
            ingredient_name,
            source_code,
            quantity,
            unit,
            expires_at,
            created_at,
        ) in result.all():
            pantry_name = custom_name or ingredient_name
            if pantry_name is None:
                continue
            stock.setdefault(normalize_text(pantry_name), []).append(
                _StockBatch(
                    batch_id=batch_id,
                    source_code=source_code,
                    grams=_grams(quantity, unit, source_code),
                    expires_at=expires_at,
                    created_at=created_at,
                )
            )
        return stock

    async def _load_recipes(self, recipe_ids: list[UUID]) -> list[RecipeModel]:
        if not recipe_ids:
            return []
        result = await self._db_session.execute(
            select(RecipeModel).where(RecipeModel.id.in_(recipe_ids))
        )
        return list(result.scalars().all())

    def _rescue_detail(
        self,
        requirement: EngineRescuedItem,
        pantry_by_name: dict[str, RecommendationPantryItemDTO],
        stock: _StockByName,
        now: datetime,
    ) -> RecommendationRescuedItemDTO | None:
        """Split the recipe's need over batches FEFO-first and keep the urgent part."""
        key = normalize_text(requirement.name)
        pantry_item = pantry_by_name.get(key)
        name = pantry_item.name if pantry_item is not None else requirement.name
        code = pantry_item.code if pantry_item is not None else None
        deadline = now + _RESCUE_WINDOW
        candidates = [
            FEFOCandidate(
                batch_id=batch.batch_id,
                current_quantity=batch.grams,
                unit=MeasurementUnit.GRAM,
                expires_at=batch.expires_at,
                created_at=batch.created_at,
            )
            for batch in stock.get(key, [])
            if batch.grams is not None
        ]
        if candidates:
            allocation = self._fefo.allocate(
                requirement.required_g,
                MeasurementUnit.GRAM,
                candidates,
                now,
            )
            urgent_allocations = [
                item
                for item in allocation.allocations
                if item.expires_at is not None and item.expires_at <= deadline
            ]
            rescued_g = sum(item.recipe_quantity for item in urgent_allocations)
            expiring_g = sum(
                candidate.current_quantity
                for candidate in candidates
                if candidate.expires_at is not None
                and now < candidate.expires_at <= deadline
            )
            expires_at = min(
                (item.expires_at for item in urgent_allocations if item.expires_at),
                default=None,
            )
        elif (
            pantry_item is not None
            and isinstance(pantry_item, _RankerPantryItem)
            and pantry_item.hours_to_expire is not None
            and 0 <= pantry_item.hours_to_expire <= URGENT_HOURS
        ):
            # Items without saved stock keep the client-supplied urgency.
            expiring_g = pantry_item.expiring_g
            rescued_g = min(requirement.required_g, expiring_g)
            expires_at = now + timedelta(hours=pantry_item.hours_to_expire)
        else:
            return None
        if rescued_g <= 0:
            return None
        return RecommendationRescuedItemDTO(
            name=name,
            code=code,
            required_g=round(requirement.required_g, 1),
            rescued_g=round(rescued_g, 1),
            expiring_g=round(expiring_g, 1),
            expires_at=expires_at,
        )


def _with_user_profile(
    request: RecommendationRequestDTO,
    profile: UserNutritionProfile,
) -> RecommendationRequestDTO:
    """Populate authoritative nutrition profile fields from `users.preferences`."""
    return request.model_copy(
        update={
            "household_size": float(profile.household_size),
            "diet": profile.diet,
            "scenario_types": profile.scenario_types(),
            "scenario_type": profile.primary_scenario_type(),
            "dietary_restrictions": [profile.diet],
            "allergies": list(profile.allergies),
            "disliked_ingredients": list(profile.disliked_ingredients),
        }
    )


def _with_saved_stock(
    request: RecommendationRequestDTO,
    stock: _StockByName,
    now: datetime,
    snapshot: object | None = None,
) -> RecommendationRequestDTO:
    """Merge per-batch pantry entries and apply server-authoritative stock."""
    if not request.items:
        return request
    merged_items = merge_pantry_items(item.model_dump() for item in request.items)
    alias_index = getattr(snapshot, "master_alias_index", {})
    masters = getattr(snapshot, "master_by_code", {})
    codes_by_master_id: dict[str, set[str]] = {}
    for code, master in masters.items():
        codes_by_master_id.setdefault(str(master.get("id") or ""), set()).add(code)
    items = []
    for item in merged_items:
        name_key = normalize_text(item["name"])
        batches: list[_StockBatch] = []
        if snapshot is not None:
            explicit = str(item.get("code") or "")
            codes: set[str] = set()
            if explicit:
                # An explicit identity may be a master code or a master id.
                if explicit in masters:
                    codes.add(explicit)
                codes |= codes_by_master_id.get(explicit, set())
            if not codes:
                codes = set(alias_index.get(name_key, ()))
            matching = [
                batch
                for group in stock.values()
                for batch in group
                if batch.source_code in codes
            ]
            if len({batch.source_code for batch in matching}) == 1:
                batches = list({batch.batch_id: batch for batch in matching}.values())
        if not batches:
            batches = stock.get(name_key, [])
        if batches:
            stock[name_key] = batches
        enriched = _with_saved_batches(
            _RankerPantryItem(**item),
            batches,
            now,
        )
        if enriched is not None:
            items.append(enriched)
    return _RankerRequest(**request.model_dump(exclude={"items"}), items=items)


def _with_saved_batches(
    item: _RankerPantryItem,
    batches: list[_StockBatch],
    now: datetime,
) -> _RankerPantryItem | None:
    """Omit known exhausted stock; preserve manual items without saved batches."""
    if not batches:
        return (
            None
            if item.hours_to_expire is not None and item.hours_to_expire <= 0
            else item
        )
    usable = [
        batch for batch in batches if batch.expires_at is None or batch.expires_at > now
    ]
    if not usable:
        return None
    update: dict[str, object] = {
        "hours_to_expire": _hours_until(_earliest_expiry(usable), now),
        "expiring_g": sum(
            batch.grams
            for batch in usable
            if not item.is_staple
            and batch.grams is not None
            and batch.expires_at is not None
            and batch.expires_at <= now + _RESCUE_WINDOW
        ),
    }
    grams = sum(batch.grams for batch in usable if batch.grams is not None)
    update["quantity_g"] = round(grams, 1) if grams > 0 else None
    source_code = next(
        (batch.source_code for batch in usable if batch.source_code), None
    )
    if source_code is not None:
        update["code"] = source_code
    return item.model_copy(update=update)


def _earliest_expiry(batches: list[_StockBatch]) -> datetime | None:
    """Select the earliest known batch expiry."""
    return min(
        (batch.expires_at for batch in batches if batch.expires_at is not None),
        default=None,
    )


def _hours_until(expires_at: datetime | None, now: datetime) -> float | None:
    if expires_at is None:
        return None
    return round(max(0.0, (expires_at - now).total_seconds() / 3600), 1)


def _grams(
    quantity: float, unit: MeasurementUnit, source_code: str | None = None
) -> float | None:
    """Return gram-equivalent stock only for supported units and catalog conversions."""
    for reference_unit in (MeasurementUnit.GRAM, MeasurementUnit.ML):
        if are_units_compatible(unit, reference_unit, source_code):
            return convert_quantity(quantity, unit, reference_unit, source_code)
    return None
