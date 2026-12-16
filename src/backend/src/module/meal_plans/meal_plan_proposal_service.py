"""Read-only meal proposals and atomic, revalidated confirmation."""
from collections import defaultdict
from datetime import UTC, timedelta
from math import isfinite
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from starlette.concurrency import run_in_threadpool

from AI.catalog.snapshot import get_catalog_snapshot
from AI.meal_planning.optimizer import requirements, solve
from AI.meal_planning.pantry import ProjectedPantry, Stock
from AI.recommendation.culinary_adaptations import SUPPORTED_HEALTH_CONDITIONS
from AI.recommendation.dispatch_router import (
    build_stratified_solver_pool,
    normalize_stock_expiry,
    normalize_stock_quantity_g,
)
from AI.recommendation.engine_cache import engine_for_snapshot
from AI.recommendation.profile_reranker import compute_profile_adjustment
from AI.recommendation.restriction_decisions import safety_detail, safety_diagnostic
from AI.recommendation.scenario_rules import (
    candidate_is_safe,
    evaluate_candidate_restrictions,
)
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
from src.module.meal_plans import meal_plan_time
from src.module.meal_plans.meal_plan_dto import (
    ConfirmProposalRequestDTO,
    MealPlanProposalDTO,
    MealPlanProposalRequestDTO,
)
from src.module.meal_plans.meal_plan_safety import load_plan_profile, slot_allowed
from src.module.safety_dto import CulinaryAdaptationDTO


def _style_matches(recipe, rows, needs, available_codes, styles):
    """Weak catalog-based taste proxies; none are dietary or price guarantees."""
    text = " ".join(str(recipe.get(k) or "").casefold() for k in (
        "name", "cooking_method", "dish_type", "diet_tags",
    ))
    ingredient_text = " ".join(
        str(row.get(k) or "").casefold()
        for row in rows for k in ("cleaned_name", "master_ingredient_name")
    )
    minutes = recipe.get("estimated_cooking_minutes")
    servings = recipe.get("default_servings")
    missing = {code for code, _ in needs if code not in available_codes}
    matches = {
        "home_rice": any(s in text for s in ("cơm gia đình", "món mặn", "canh", "rau")),
        "quick_easy": isinstance(minutes, (int, float)) and 0 < minutes <= 30,
        "batch_cooking": isinstance(servings, (int, float)) and servings >= 2,
        "spicy_bold": any(s in text or s in ingredient_text for s in ("ớt", "tiêu", "sa tế")),
        "light_veggie": any(s in text for s in ("luộc", "hấp", "canh", "rau")),
        "eat_clean": any(s in text for s in ("luộc", "hấp", "salad", "eat clean")),
        "noodle_soup": any(s in text for s in ("bún", "phở", "miến")),
        # A shopping-gap proxy, not a price estimate.
        "budget_friendly": 1 / (1 + len(missing)),
    }
    return sum(float(matches.get(style, 0)) for style in styles)


def _nutrition(recipe):
    """Only use sufficiently evidenced per-serving values in soft targets."""
    kcal, protein = recipe.get("calories_per_serving"), recipe.get("protein_per_serving")
    confidence = recipe.get("nutrition_confidence")
    if any(str(recipe.get(flag, "")).strip().lower() not in ("0", "false") for flag in (
        "incomplete_flag", "nutrition_anomaly_flag",
    )):
        return None
    if not isinstance(confidence, (int, float)) or not isfinite(confidence) or confidence < 0.5:
        return None
    if not all(isinstance(v, (int, float)) and isfinite(v) for v in (kcal, protein)):
        return None
    if kcal <= 0 or protein < 0:
        return None
    return round(kcal), round(protein)


class MealPlanProposalService:
    def __init__(self, session: AsyncSession) -> None:
        self.session = session


    async def propose(self, user_id: UUID, body: MealPlanProposalRequestDTO) -> MealPlanProposalDTO:
        profile = await load_plan_profile(self.session, user_id)
        snapshot = await get_catalog_snapshot(self.session)
        result = await self.session.execute(
            select(InventoryBatchModel, MasterIngredientModel)
            .join(MasterIngredientModel, InventoryBatchModel.master_ingredient_id == MasterIngredientModel.id)
            .where(
                InventoryBatchModel.user_id == user_id,
                InventoryBatchModel.status == InventoryBatchStatus.ACTIVE,
                InventoryBatchModel.freshcheck_spoiled_at.is_(None),
                InventoryBatchModel.batch_type == InventoryBatchType.RAW_INGREDIENT,
                InventoryBatchModel.current_quantity > 0,
            )
        )
        now = meal_plan_time.meal_plan_now()
        stock = []
        warnings = []
        for batch, master in result.all():
            if not master.source_code:
                warnings.append("UNKNOWN_STOCK_EXCLUDED")
                continue
            expiry = batch.expires_at
            if expiry is not None:
                expiry = expiry if expiry.tzinfo is not None else expiry.replace(tzinfo=UTC)
                if expiry <= now:
                    continue
            hours_to_expire, _ = normalize_stock_expiry(expiry, now)
            stock.append(Stock(str(master.source_code), batch.unit.value, batch.current_quantity,
                               expiry, master.name, hours_to_expire))
        existing = list((await self.session.execute(
            select(MealPlanItemModel).join(MealPlanModel,
                MealPlanModel.id == MealPlanItemModel.meal_plan_id).where(
                MealPlanModel.user_id == user_id,
                MealPlanItemModel.planned_for >= min(body.starts_on, now.date()),
                or_(MealPlanItemModel.planned_for <= body.starts_on + timedelta(days=body.days - 1),
                    MealPlanItemModel.status == MealPlanItemStatus.PLANNED),
            ).order_by(MealPlanItemModel.created_at, MealPlanItemModel.id)
        )).scalars().all())
        engine = await run_in_threadpool(engine_for_snapshot, snapshot, AI_MODEL_PATH)
        return await run_in_threadpool(self._solve, engine, snapshot, profile, stock, body, warnings, existing, now)

    @staticmethod
    def _solve(engine, snapshot, profile, stock, body, warnings, existing=(), now=None):
        now = now or meal_plan_time.meal_plan_now()
        occupied = set()
        nutrition = {}
        demands = []
        for item in existing:
            if (body.replacing_item_id is not None and item.id == body.replacing_item_id
                    and item.planned_for == body.starts_on and item.meal_slot == body.slots[0]):
                continue
            occupied.add((item.planned_for, item.meal_slot.value))
            recipe = snapshot.recipes_by_id.get(str(item.recipe_id))
            rows = snapshot.ingredients_by_recipe.get(str(item.recipe_id), [])
            if item.status == MealPlanItemStatus.PLANNED and not meal_plan_time.slot_is_past(
                item.planned_for, item.meal_slot, now
            ):
                req = requirements(recipe, rows, item.servings) if recipe else None
                if req is None:
                    stock = []  # Existing demand cannot be quantified safely.
                    warnings.append("UNKNOWN_RESERVED_STOCK")
                else:
                    demands.append((meal_plan_time.planned_use_at(item.planned_for, item.meal_slot, now), req))
            if item.status != MealPlanItemStatus.SKIPPED:
                value = _nutrition(recipe) if recipe else None
                previous = nutrition.get(item.planned_for, (0, 0))
                nutrition[item.planned_for] = ((previous[0] + value[0], previous[1] + value[1])
                    if previous is not None and value is not None else None)
        dates = body.planned_dates or [body.starts_on + timedelta(days=i) for i in range(body.days)]
        elapsed = {(day, slot.value) for day in dates for slot in body.slots
                   if meal_plan_time.slot_is_past(day, slot, now)}
        if len(elapsed) == len(dates) * len(body.slots):
            return MealPlanProposalDTO(status="OPTIMAL", items=[], warnings=["ALL_MEAL_SLOTS_PASSED"])
        if body.slot_choices:
            occupied.clear()  # Additional dishes may share this slot, but not its stock.
        occupied.update((day, slot.value) for day in dates for slot in body.slots
                        if not slot_allowed(profile, day, slot))
        occupied.update(elapsed)
        if all((day, slot.value) in occupied for day in dates for slot in body.slots):
            return MealPlanProposalDTO(status="OPTIMAL", items=[], warnings=["NO_EMPTY_MEAL_SLOTS"])
        if any(value is None for value in nutrition.values()):
            warnings.append("PARTIAL_NUTRITION_DATA")
        pantry_projection = ProjectedPantry(stock)
        for at, req in demands:
            for key, amount in req.items():
                pantry_projection.allocate(at, key, amount)
        first_use = min(meal_plan_time.planned_use_at(day, slot, now) for day in dates
                        for slot in body.slots if (day, slot.value) not in occupied)
        stock = pantry_projection.remaining_stock(first_use)
        pantry = [{
            "name": batch.name, "master_ingredient_code": batch.code,
            "quantity_g": normalize_stock_quantity_g(batch.quantity, batch.unit, batch.code),
            "hours_to_expire": batch.hours_to_expire,
        } for batch in stock]
        if existing:
            warnings.append("EXISTING_MEALS_PRESERVED")
        if profile.get("allergies"):
            warnings = [*warnings, "ALLERGEN_CHECK_REQUIRED"]
        if any(s in SUPPORTED_HEALTH_CONDITIONS for s in (profile.get("scenario_types") or [])):
            warnings = [*warnings, "HEALTH_CONDITION_GUIDANCE_ONLY"]
        candidates, needs, adaptations_list, tiers_list = [], [], [], []
        blocked_diagnostic = None
        for recipe in snapshot.recipes:
            rows = snapshot.ingredients_by_recipe.get(str(recipe.get("id")), [])
            ok, decisions, adaptations, tier = evaluate_candidate_restrictions(
                recipe, rows, engine.categories_map, profile
            )
            if not ok:
                if decisions and blocked_diagnostic is None:
                    blocked_diagnostic = safety_diagnostic(str(recipe.get("id")), decisions)
                continue
            req = requirements(recipe, rows, body.servings)
            if req:  # Zero mandatory ingredients cannot anchor a meal suggestion.
                candidates.append(recipe)
                needs.append(req)
                adaptations_list.append(adaptations)
                tiers_list.append(tier)
        if not candidates:
            return MealPlanProposalDTO(status="INFEASIBLE", items=[], warnings=sorted(set(warnings + ["NO_ACCOUNTABLE_SAFE_RECIPES"])), safety_diagnostic=blocked_diagnostic)
        scores, _ = engine.ranker.score_candidates({"items": pantry, "household_size": body.servings, "scenario_type": profile["scenario_type"]}, candidates, snapshot.ingredients_by_recipe)
        p_ctx = dict(profile.get("personalization_context") or {})
        if body.cooking_styles:
            p_ctx["cooking_styles"] = list(body.cooking_styles)
        if body.loved_ingredients:
            p_ctx["loved_ingredients"] = list(body.loved_ingredients)
        if body.target_daily_kcal is not None:
            p_ctx["target_daily_kcal"] = body.target_daily_kcal
        if body.target_daily_protein_g is not None:
            p_ctx["target_daily_protein_g"] = body.target_daily_protein_g
        diet = str(profile.get("diet") or "balanced").strip().lower()
        available_codes = {batch.code for batch in stock}
        boosted_scores = []
        lunch_scores = []
        fit_reasons_list = []
        for idx, recipe in enumerate(candidates):
            rows = snapshot.ingredients_by_recipe.get(str(recipe.get("id")), [])
            missing_cnt = len({code for code, _ in needs[idx]} - available_codes)
            delta_profile, fit_reasons = compute_profile_adjustment(
                recipe,
                rows,
                engine.categories_map,
                diet=diet,
                profile_ctx=p_ctx,
                adaptations=adaptations_list[idx],
                missing_count=missing_cnt,
            )
            boosted_scores.append(float(scores[idx]) + delta_profile)
            fit_reasons_list.append(fit_reasons)
            text = " ".join(str(recipe.get(k) or "").casefold() for k in (
                "name", "cooking_method", "dish_type", "diet_tags",
            ))
            terms = (
                ("salad", "gỏi", "sandwich") if body.lunch_style == "cold_quick"
                else ("canh", "phở", "bún", "hấp", "luộc", "xào", "kho")
                if body.lunch_style == "warm" else ()
            )
            lunch_scores.append(int(any(term in text for term in terms)))

        if body.slot_choices:
            # Rank by mandatory ingredients after all open reservations.
            balances = defaultdict(int)
            for batch in stock:
                balances[(batch.code, batch.unit)] += round(batch.quantity * 1000)
            def coverage(i):
                req = needs[i]
                missing = sum(balances[key] < amount for key, amount in req.items())
                covered = sum(min(1, balances[key] / amount) for key, amount in req.items()) / len(req)
                return missing, -covered, -boosted_scores[i], str(candidates[i]["id"])
            choices = sorted((coverage(i), i) for i in range(len(candidates)))[:16]
            return MealPlanProposalDTO(status="FEASIBLE", warnings=sorted(set(warnings)), items=[{
                "recipe_id": candidates[i]["id"], "recipe_name": candidates[i]["name"],
                "media_url": candidates[i].get("media_url"),
                "planned_for": body.starts_on, "meal_slot": body.slots[0], "servings": body.servings,
                "missing_ingredients": key[0], "personalization_tier": tiers_list[i],
                "adaptations": [a.model_dump() for a in adaptations_list[i]], "fit_reasons": fit_reasons_list[i],
            } for key, i in choices])

        ordered = build_stratified_solver_pool(
            candidates,
            boosted_scores,
            tiers_list,
            snapshot.ingredients_by_recipe,
            pantry,
            k=64,
        )
        if len(candidates) > len(ordered):
            warnings.append("CANDIDATES_LIMITED_TO_STRATIFIED_64")

        recipe_nutrition = [_nutrition(candidates[i]) for i in ordered]
        has_partial_nutrition = any(value is None for value in recipe_nutrition)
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
            now=now,
            planned_dates=body.planned_dates,
            repeat_preference=body.repeat_preference or "balanced",
            target_daily_kcal=round(body.target_daily_kcal * (0.8 if body.breakfast_self_managed else 1)) if body.target_daily_kcal is not None else None,
            target_daily_protein_g=round(body.target_daily_protein_g * (0.8 if body.breakfast_self_managed else 1)) if body.target_daily_protein_g is not None else None,
            recipe_nutrition=recipe_nutrition,
            lunch_scores=[lunch_scores[i] for i in ordered],
            occupied_positions=occupied,
            existing_nutrition=nutrition,
        )
        idx_by_recipe_id = {str(candidates[i]["id"]): i for i in ordered}
        for item in items:
            c_idx = idx_by_recipe_id.get(str(item["recipe_id"]))
            if c_idx is not None:
                item["media_url"] = candidates[c_idx].get("media_url")
                item["personalization_tier"] = tiers_list[c_idx]
                item["fit_reasons"] = fit_reasons_list[c_idx]
                item["adaptations"] = [
                    CulinaryAdaptationDTO(**a.model_dump())
                    for a in adaptations_list[c_idx]
                ]
        warnings.append("PURCHASES_MAY_BE_REQUIRED")
        return MealPlanProposalDTO(status=status, items=items, warnings=sorted(set(warnings)))

    async def confirm(self, user_id: UUID, plan_id: UUID, body: ConfirmProposalRequestDTO) -> dict:
        try:
            plan = (await self.session.execute(select(MealPlanModel).where(MealPlanModel.id == plan_id, MealPlanModel.user_id == user_id).with_for_update())).scalar_one_or_none()
            if plan is None:
                raise HTTPException(404, "Meal plan was not found")
            profile = await load_plan_profile(self.session, user_id, lock=True)
            snapshot = await get_catalog_snapshot(self.session)
            categories = {code: str(row.get("category_vi") or "") for code, row in snapshot.master_by_code.items()}
            existing = (await self.session.execute(select(MealPlanItemModel.planned_for, MealPlanItemModel.meal_slot).where(MealPlanItemModel.meal_plan_id == plan_id))).all()
            occupied = set(existing)
            seen = set()
            for item in body.items:
                key = (item.planned_for, item.meal_slot)
                if meal_plan_time.slot_is_past(item.planned_for, item.meal_slot):
                    raise HTTPException(409, "Meal slot has already passed; generate a new proposal")
                if not slot_allowed(profile, item.planned_for, item.meal_slot):
                    raise HTTPException(409, "Meal schedule changed; generate a new proposal")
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
                decisions = []
                if recipe is None or not candidate_is_safe(recipe, rows, categories, profile, decisions) or not requirements(recipe, rows, item.servings):
                    detail = safety_detail(str(item.recipe_id), decisions) if decisions else "Recipe no longer satisfies current profile or catalog"
                    raise HTTPException(409, detail)
            self.session.add_all([MealPlanItemModel(meal_plan_id=plan_id, recipe_id=item.recipe_id, planned_for=item.planned_for, meal_slot=item.meal_slot, servings=item.servings, status=MealPlanItemStatus.PLANNED) for item in body.items])
            await self.session.commit()
            return {"status": "CONFIRMED"}
        except IntegrityError as exc:
            await self.session.rollback()
            raise HTTPException(409, "Unable to insert all proposal items") from exc
        except Exception:
            await self.session.rollback()
            raise
