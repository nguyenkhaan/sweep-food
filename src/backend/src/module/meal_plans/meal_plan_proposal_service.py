"""Read-only meal proposals and atomic, revalidated confirmation."""

from datetime import UTC, datetime
from math import isfinite
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from starlette.concurrency import run_in_threadpool

from AI.catalog.snapshot import load_snapshot
from AI.meal_planning.optimizer import Stock, requirements, solve
from AI.recommendation.engine import RecommendationEngine
from AI.recommendation.restriction_decisions import safety_detail, safety_diagnostic
from AI.recommendation.scenario_rules import candidate_is_safe
from src.core.setting import AI_MODEL_PATH
from src.model.enum_model import (
    InventoryBatchStatus,
    InventoryBatchType,
    MealPlanItemStatus,
)
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.module.meal_plans.meal_plan_dto import (
    ConfirmProposalRequestDTO,
    MealPlanProposalDTO,
    MealPlanProposalRequestDTO,
)
from src.module.meal_plans.meal_plan_safety import load_plan_profile


def _style_matches(recipe, rows, needs, available_codes, styles):
    """Weak catalog-based taste proxies; none are dietary or price guarantees."""
    text = " ".join(
        str(recipe.get(k) or "").casefold()
        for k in (
            "name",
            "cooking_method",
            "dish_type",
            "diet_tags",
        )
    )
    ingredient_text = " ".join(
        str(row.get(k) or "").casefold()
        for row in rows
        for k in ("cleaned_name", "master_ingredient_name")
    )
    minutes = recipe.get("estimated_cooking_minutes")
    servings = recipe.get("default_servings")
    missing = {code for code, _ in needs if code not in available_codes}
    matches = {
        "home_rice": any(s in text for s in ("cơm gia đình", "món mặn", "canh", "rau")),
        "quick_easy": isinstance(minutes, (int, float)) and 0 < minutes <= 30,
        "batch_cooking": isinstance(servings, (int, float)) and servings >= 2,
        "spicy_bold": any(
            s in text or s in ingredient_text for s in ("ớt", "tiêu", "sa tế")
        ),
        "light_veggie": any(s in text for s in ("luộc", "hấp", "canh", "rau")),
        "eat_clean": any(s in text for s in ("luộc", "hấp", "salad", "eat clean")),
        "noodle_soup": any(s in text for s in ("bún", "phở", "miến")),
        # A shopping-gap proxy, not a price estimate.
        "budget_friendly": 1 / (1 + len(missing)),
    }
    return sum(float(matches.get(style, 0)) for style in styles)


def _nutrition(recipe):
    """Only use sufficiently evidenced per-serving values in soft targets."""
    kcal, protein = (
        recipe.get("calories_per_serving"),
        recipe.get("protein_per_serving"),
    )
    confidence = recipe.get("nutrition_confidence")
    if any(
        str(recipe.get(flag, "")).strip().lower() not in ("0", "false")
        for flag in (
            "incomplete_flag",
            "nutrition_anomaly_flag",
        )
    ):
        return None
    if (
        not isinstance(confidence, (int, float))
        or not isfinite(confidence)
        or confidence < 0.5
    ):
        return None
    if not all(isinstance(v, (int, float)) and isfinite(v) for v in (kcal, protein)):
        return None
    if kcal <= 0 or protein < 0:
        return None
    return round(kcal), round(protein)


class MealPlanProposalService:
    def __init__(self, session: AsyncSession) -> None:
        self.session = session

    async def propose(
        self, user_id: UUID, body: MealPlanProposalRequestDTO
    ) -> MealPlanProposalDTO:
        profile = await load_plan_profile(self.session, user_id)
        snapshot = await load_snapshot(self.session)
        result = await self.session.execute(
            select(InventoryBatchModel, MasterIngredientModel)
            .join(
                MasterIngredientModel,
                InventoryBatchModel.master_ingredient_id == MasterIngredientModel.id,
            )
            .where(
                InventoryBatchModel.user_id == user_id,
                InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
                InventoryBatchModel.batch_type == InventoryBatchType.RAW_INGREDIENT,
                InventoryBatchModel.current_quantity > 0,
            )
        )
        stock = []
        pantry = []
        warnings = []
        for batch, master in result.all():
            if not master.source_code or batch.expires_at is None:
                warnings.append("UNKNOWN_STOCK_EXCLUDED")
                continue
            expiry = batch.expires_at
            if expiry.tzinfo is None:
                expiry = expiry.replace(tzinfo=UTC)
            if expiry <= datetime.now(UTC):
                continue
            stock.append(
                Stock(
                    str(master.source_code),
                    batch.unit.value,
                    batch.current_quantity,
                    expiry.astimezone(UTC).date(),
                )
            )
            pantry.append(
                {
                    "name": master.name,
                    "master_ingredient_code": str(master.source_code),
                    "quantity_g": batch.current_quantity
                    if batch.unit.value == "GRAM"
                    else 0,
                    "hours_to_expire": max(
                        0, (expiry - datetime.now(UTC)).total_seconds() / 3600
                    ),
                }
            )
        return await run_in_threadpool(
            self._solve, snapshot, profile, stock, pantry, body, warnings
        )

    @staticmethod
    def _solve(snapshot, profile, stock, pantry, body, warnings):
        engine = RecommendationEngine(snapshot, model_path=AI_MODEL_PATH)
        candidates, needs = [], []
        blocked_diagnostic = None
        for recipe in snapshot.recipes:
            rows = snapshot.ingredients_by_recipe.get(str(recipe.get("id")), [])
            decisions = []
            if not candidate_is_safe(
                recipe, rows, engine.categories_map, profile, decisions
            ):
                if decisions and blocked_diagnostic is None:
                    blocked_diagnostic = safety_diagnostic(
                        str(recipe.get("id")), decisions
                    )
                continue
            req = requirements(recipe, rows, body.servings)
            if req is not None:
                candidates.append(recipe)
                needs.append(req)
        if not candidates:
            return MealPlanProposalDTO(
                status="INFEASIBLE",
                items=[],
                warnings=sorted(set(warnings + ["NO_ACCOUNTABLE_SAFE_RECIPES"])),
                safety_diagnostic=blocked_diagnostic,
            )
        scores, _ = engine.ranker.score_candidates(
            {
                "items": pantry,
                "household_size": body.servings,
                "scenario_type": profile["scenario_type"],
            },
            candidates,
            snapshot.ingredients_by_recipe,
        )
        styles = set(body.cooking_styles or [])
        loved = {
            s.strip().casefold() for s in (body.loved_ingredients or []) if s.strip()
        }
        available_codes = {batch.code for batch in stock}
        boosted_scores = []
        lunch_scores = []
        for idx, recipe in enumerate(candidates):
            rows = snapshot.ingredients_by_recipe.get(str(recipe.get("id")), [])
            # At most five score points after the optimizer's x100 scaling.
            style_score = _style_matches(
                recipe, rows, needs[idx], available_codes, styles
            )
            s = float(scores[idx]) + 0.05 * style_score / max(1, len(styles))
            if loved and any(
                str(row.get(key) or "").strip().casefold() in loved
                for row in rows
                for key in ("cleaned_name", "master_ingredient_name", "name")
            ):
                s += 0.02
            boosted_scores.append(s)
            text = " ".join(
                str(recipe.get(k) or "").casefold()
                for k in (
                    "name",
                    "cooking_method",
                    "dish_type",
                    "diet_tags",
                )
            )
            terms = (
                ("salad", "gỏi", "sandwich")
                if body.lunch_style == "cold_quick"
                else ("canh", "phở", "bún", "hấp", "luộc", "xào", "kho")
                if body.lunch_style == "warm"
                else ()
            )
            lunch_scores.append(int(any(term in text for term in terms)))

        ordered = sorted(
            range(len(candidates)), key=lambda i: boosted_scores[i], reverse=True
        )
        if len(ordered) > 50:
            ordered = ordered[:50]
            warnings.append("CANDIDATES_LIMITED_TO_TOP_50")

        recipe_nutrition = [_nutrition(candidates[i]) for i in ordered]
        has_partial_nutrition = any(value is None for value in recipe_nutrition)
        if has_partial_nutrition and (
            body.target_daily_kcal is not None
            or body.target_daily_protein_g is not None
        ):
            warnings.append("PARTIAL_NUTRITION_DATA")

        status, items = solve(
            [candidates[i] for i in ordered],
            [needs[i] for i in ordered],
            [boosted_scores[i] for i in ordered],
            stock,
            body.starts_on,
            body.days,
            [s.value for s in body.slots],
            body.servings,
            planned_dates=body.planned_dates,
            repeat_preference=body.repeat_preference or "balanced",
            target_daily_kcal=round(
                body.target_daily_kcal * (0.8 if body.breakfast_self_managed else 1)
            )
            if body.target_daily_kcal is not None
            else None,
            target_daily_protein_g=round(
                body.target_daily_protein_g
                * (0.8 if body.breakfast_self_managed else 1)
            )
            if body.target_daily_protein_g is not None
            else None,
            recipe_nutrition=recipe_nutrition,
            lunch_scores=[lunch_scores[i] for i in ordered],
        )
        warnings.append("PURCHASES_MAY_BE_REQUIRED")
        return MealPlanProposalDTO(
            status=status, items=items, warnings=sorted(set(warnings))
        )

    async def confirm(
        self, user_id: UUID, plan_id: UUID, body: ConfirmProposalRequestDTO
    ) -> dict:
        try:
            plan = (
                await self.session.execute(
                    select(MealPlanModel)
                    .where(
                        MealPlanModel.id == plan_id, MealPlanModel.user_id == user_id
                    )
                    .with_for_update()
                )
            ).scalar_one_or_none()
            if plan is None:
                raise HTTPException(404, "Meal plan was not found")
            profile = await load_plan_profile(self.session, user_id, lock=True)
            snapshot = await load_snapshot(self.session)
            categories = {
                code: str(row.get("category_vi") or "")
                for code, row in snapshot.master_by_code.items()
            }
            existing = (
                await self.session.execute(
                    select(
                        MealPlanItemModel.planned_for, MealPlanItemModel.meal_slot
                    ).where(MealPlanItemModel.meal_plan_id == plan_id)
                )
            ).all()
            occupied = set(existing)
            seen = set()
            for item in body.items:
                key = (item.planned_for, item.meal_slot)
                if key in occupied:
                    raise HTTPException(409, "Meal slot already contains items")
                if not plan.starts_on <= item.planned_for <= plan.ends_on:
                    raise HTTPException(422, "Date is outside the meal plan")
                if item.recommendation_run_id is not None:
                    raise HTTPException(
                        422, "Proposal items cannot reference recommendation runs"
                    )
                identity = (*key, item.recipe_id)
                if identity in seen:
                    raise HTTPException(422, "Duplicate recipe in meal slot")
                seen.add(identity)
                recipe = snapshot.recipes_by_id.get(str(item.recipe_id))
                rows = snapshot.ingredients_by_recipe.get(str(item.recipe_id), [])
                decisions = []
                if (
                    recipe is None
                    or not candidate_is_safe(
                        recipe, rows, categories, profile, decisions
                    )
                    or requirements(recipe, rows, item.servings) is None
                ):
                    detail = (
                        safety_detail(str(item.recipe_id), decisions)
                        if decisions
                        else "Recipe no longer satisfies current profile or catalog"
                    )
                    raise HTTPException(409, detail)
            self.session.add_all(
                [
                    MealPlanItemModel(
                        meal_plan_id=plan_id,
                        recipe_id=item.recipe_id,
                        planned_for=item.planned_for,
                        meal_slot=item.meal_slot,
                        servings=item.servings,
                        status=MealPlanItemStatus.PLANNED,
                    )
                    for item in body.items
                ]
            )
            await self.session.commit()
            return {"status": "CONFIRMED"}
        except IntegrityError as exc:
            await self.session.rollback()
            raise HTTPException(409, "Unable to insert all proposal items") from exc
        except Exception:
            await self.session.rollback()
            raise
