"""Read-only meal proposals and atomic, revalidated confirmation."""
from datetime import UTC, datetime, timedelta
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from starlette.concurrency import run_in_threadpool

from AI.catalog.snapshot import load_snapshot
from AI.meal_planning.optimizer import Stock, requirements, solve
from AI.recommendation.engine import RecommendationEngine
from AI.recommendation.scenario_rules import candidate_is_safe
from src.core.setting import AI_MODEL_PATH
from src.model.enum_model import InventoryBatchStatus, InventoryBatchType, MealPlanItemStatus
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.module.meal_plans.meal_plan_dto import ConfirmProposalRequestDTO, MealPlanProposalDTO, MealPlanProposalRequestDTO
from src.module.meal_plans.meal_plan_safety import load_plan_profile


class MealPlanProposalService:
    def __init__(self, session: AsyncSession) -> None:
        self.session = session


    async def propose(self, user_id: UUID, body: MealPlanProposalRequestDTO) -> MealPlanProposalDTO:
        profile = await load_plan_profile(self.session, user_id)
        snapshot = await load_snapshot(self.session)
        result = await self.session.execute(select(InventoryBatchModel, MasterIngredientModel).join(MasterIngredientModel, InventoryBatchModel.master_ingredient_id == MasterIngredientModel.id).where(InventoryBatchModel.user_id == user_id, InventoryBatchModel.status == InventoryBatchStatus.ACTIVE, InventoryBatchModel.batch_type == InventoryBatchType.RAW_INGREDIENT, InventoryBatchModel.current_quantity > 0))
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
            stock.append(Stock(str(master.source_code), batch.unit.value, batch.current_quantity, expiry.astimezone(UTC).date()))
            pantry.append({"name": master.name, "master_ingredient_code": str(master.source_code), "quantity_g": batch.current_quantity if batch.unit.value == "GRAM" else 0, "hours_to_expire": max(0, (expiry - datetime.now(UTC)).total_seconds() / 3600)})
        return await run_in_threadpool(self._solve, snapshot, profile, stock, pantry, body, warnings)

    @staticmethod
    def _solve(snapshot, profile, stock, pantry, body, warnings):
        engine = RecommendationEngine(snapshot, model_path=AI_MODEL_PATH)
        candidates, needs = [], []
        for recipe in snapshot.recipes:
            rows = snapshot.ingredients_by_recipe.get(str(recipe.get("id")), [])
            if not candidate_is_safe(recipe, rows, engine.categories_map, profile):
                continue
            req = requirements(recipe, rows, body.servings)
            if req is not None:
                candidates.append(recipe)
                needs.append(req)
        if not candidates:
            return MealPlanProposalDTO(status="INFEASIBLE", items=[], warnings=sorted(set(warnings + ["NO_ACCOUNTABLE_SAFE_RECIPES"])))
        scores, _ = engine.ranker.score_candidates({"items": pantry, "household_size": body.servings, "scenario_type": profile["scenario_type"]}, candidates, snapshot.ingredients_by_recipe)
        styles = set(body.cooking_styles or [])
        loved = {s.strip().lower() for s in (body.loved_ingredients or []) if s.strip()}
        boosted_scores = []
        for idx, recipe in enumerate(candidates):
            s = float(scores[idx])
            if "quick_easy" in styles:
                total_min = int(recipe.get("prep_time_minutes") or 0) + int(recipe.get("cook_time_minutes") or 0)
                if 0 < total_min <= 25:
                    s += 0.35
            if loved:
                rows = snapshot.ingredients_by_recipe.get(str(recipe.get("id")), [])
                if any(str(row.get("name") or "").strip().lower() in loved for row in rows):
                    s += 0.25
            boosted_scores.append(s)

        ordered = sorted(range(len(candidates)), key=lambda i: boosted_scores[i], reverse=True)
        if len(ordered) > 50:
            ordered = ordered[:50]
            warnings.append("CANDIDATES_LIMITED_TO_TOP_50")

        recipe_nutrition = []
        has_partial_nutrition = False
        for i in ordered:
            r = candidates[i]
            kcal = r.get("calories_per_serving")
            prot = r.get("protein_g_per_serving")
            if isinstance(kcal, (int, float)) and isinstance(prot, (int, float)) and kcal > 0:
                recipe_nutrition.append((round(float(kcal)), round(float(prot))))
            else:
                recipe_nutrition.append(None)
                has_partial_nutrition = True
        if has_partial_nutrition and (body.target_daily_kcal is not None or body.target_daily_protein_g is not None):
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
            target_daily_kcal=body.target_daily_kcal,
            target_daily_protein_g=body.target_daily_protein_g,
            recipe_nutrition=recipe_nutrition,
        )
        warnings.append("PURCHASES_MAY_BE_REQUIRED")
        return MealPlanProposalDTO(status=status, items=items, warnings=sorted(set(warnings)))

    async def confirm(self, user_id: UUID, plan_id: UUID, body: ConfirmProposalRequestDTO) -> dict:
        try:
            plan = (await self.session.execute(select(MealPlanModel).where(MealPlanModel.id == plan_id, MealPlanModel.user_id == user_id).with_for_update())).scalar_one_or_none()
            if plan is None:
                raise HTTPException(404, "Meal plan was not found")
            profile = await load_plan_profile(self.session, user_id, lock=True)
            snapshot = await load_snapshot(self.session)
            categories = {code: str(row.get("category_vi") or "") for code, row in snapshot.master_by_code.items()}
            existing = (await self.session.execute(select(MealPlanItemModel.planned_for, MealPlanItemModel.meal_slot).where(MealPlanItemModel.meal_plan_id == plan_id))).all()
            occupied = set(existing)
            seen = set()
            for item in body.items:
                key = (item.planned_for, item.meal_slot)
                if key in occupied:
                    raise HTTPException(409, "Meal slot already contains items")
                if not plan.starts_on <= item.planned_for <= plan.ends_on:
                    raise HTTPException(422, "Date is outside the meal plan")
                if item.recommendation_run_id is not None:
                    raise HTTPException(422, "Proposal items cannot reference recommendation runs")
                identity = (*key, item.recipe_id)
                if identity in seen:
                    raise HTTPException(422, "Duplicate recipe in meal slot")
                seen.add(identity)
                recipe = snapshot.recipes_by_id.get(str(item.recipe_id))
                rows = snapshot.ingredients_by_recipe.get(str(item.recipe_id), [])
                if recipe is None or not candidate_is_safe(recipe, rows, categories, profile) or requirements(recipe, rows, item.servings) is None:
                    raise HTTPException(409, "Recipe no longer satisfies current profile or catalog")
            self.session.add_all([MealPlanItemModel(meal_plan_id=plan_id, recipe_id=item.recipe_id, planned_for=item.planned_for, meal_slot=item.meal_slot, servings=item.servings, status=MealPlanItemStatus.PLANNED) for item in body.items])
            await self.session.commit()
            return {"status": "CONFIRMED"}
        except IntegrityError as exc:
            await self.session.rollback()
            raise HTTPException(409, "Unable to insert all proposal items") from exc
        except Exception:
            await self.session.rollback()
            raise
