"""Recipe query and mutation service."""

from decimal import Decimal
from uuid import UUID

from fastapi import HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import joinedload
from sqlalchemy.sql.elements import ColumnElement
from sqlalchemy.sql.functions import count

from src.model.master_ingredient_model import MasterIngredientModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.meal_plans.meal_plan_safety import load_plan_profile, plan_recipe_conflicts
from src.module.recipes.recipe_dto import (
    CreateRecipeRequestDTO,
    RecipeDetailDTO,
    RecipeIngredientDTO,
    RecipeListItemDTO,
    RecipeListResponseDTO,
    RecipeNutritionDTO,
    UpdateRecipeRequestDTO,
)
from src.service.recipe_quantity import (
    compute_recipe_nutrition,
    is_excluded_line,
    is_optional_line,
    scale_recipe_display,
    scale_recipe_ingredient_quantity,
)


class RecipeNotFoundError(HTTPException):
    """Return a safe not-found response for an unknown seeded recipe."""

    def __init__(self) -> None:
        super().__init__(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Recipe was not found",
        )


class RecipeService:
    """Query recipes and apply administrator-managed mutations."""

    def __init__(self, db_session: AsyncSession) -> None:
        self.db_session = db_session

    async def list_recipes(
        self,
        *,
        query: str | None,
        tag: str | None,
        dish_type: str | None,
        max_cooking_minutes: int | None,
        page: int,
        per_page: int,
        plan_user_id: UUID | None = None,
    ) -> RecipeListResponseDTO:
        """Browse seeded recipes using deterministic filtering and ordering."""
        filters = self._filters(
            query=query,
            tag=tag,
            dish_type=dish_type,
            max_cooking_minutes=max_cooking_minutes,
        )
        count_statement = select(count()).select_from(RecipeModel)
        statement = (
            select(RecipeModel)
            .order_by(func.lower(RecipeModel.name), RecipeModel.id)
            .offset((page - 1) * per_page)
            .limit(per_page)
        )
        if filters:
            count_statement = count_statement.where(*filters)
            statement = statement.where(*filters)
        total = int((await self.db_session.execute(count_statement)).scalar_one())
        recipes = list((await self.db_session.execute(statement)).scalars().all())
        conflicts: dict[UUID, str | None] = {}
        if plan_user_id is not None and recipes:
            profile = await load_plan_profile(self.db_session, plan_user_id)
            conflicts = await plan_recipe_conflicts(
                self.db_session, profile, [recipe.id for recipe in recipes]
            )
        return RecipeListResponseDTO(
            plan_blocks={
                key: "PROFILE" if detail is not None else "CATALOG"
                for key, detail in conflicts.items()
            },
            items=[self._to_list_item(recipe) for recipe in recipes],
            total=total,
            page=page,
            per_page=per_page,
        )

    async def create_recipe(
        self,
        data: CreateRecipeRequestDTO,
    ) -> RecipeDetailDTO:
        """Create a recipe and return its public details."""
        try:
            recipe = RecipeModel(**data.model_dump(exclude_none=True))
            self.db_session.add(recipe)
            await self.db_session.commit()
            return await self.get_recipe(recipe.id, None)
        except IntegrityError as error:
            await self.db_session.rollback()
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Recipe conflicts with existing data",
            ) from error
        except SQLAlchemyError:
            await self.db_session.rollback()
            raise

    async def update_recipe(
        self,
        recipe_id: UUID,
        data: UpdateRecipeRequestDTO,
    ) -> RecipeDetailDTO:
        """Update explicitly supplied fields of one recipe."""
        try:
            recipe = await self._find_recipe(recipe_id, lock=True)
            for field_name, value in data.model_dump(exclude_unset=True).items():
                setattr(recipe, field_name, value)
            await self.db_session.commit()
            return await self.get_recipe(recipe.id, None)
        except IntegrityError as error:
            await self.db_session.rollback()
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Recipe update conflicts with existing data",
            ) from error
        except (HTTPException, SQLAlchemyError):
            await self.db_session.rollback()
            raise

    async def get_recipe(
        self,
        recipe_id: UUID,
        servings: Decimal | None,
    ) -> RecipeDetailDTO:
        """Return a recipe's scaled nutrition and sorted ingredient requirements."""
        recipe = await self._find_recipe(recipe_id)
        actual_servings = servings if servings is not None else recipe.default_servings
        scale = actual_servings / recipe.default_servings
        ingredients = await self._find_recipe_ingredients(recipe.id)
        visible_ingredients = [
            (recipe_ingredient, ingredient)
            for recipe_ingredient, ingredient in ingredients
            if not is_excluded_line(recipe_ingredient)
        ]
        nutrition = compute_recipe_nutrition(recipe, ingredients, scale)
        ingredient_dtos: list[RecipeIngredientDTO] = []
        for recipe_ingredient, ingredient in visible_ingredients:
            scaled_qty = scale_recipe_ingredient_quantity(
                recipe_ingredient, ingredient, scale
            )
            display_qty, display_unit = scale_recipe_display(
                recipe_ingredient,
                ingredient,
                scaled_qty,
                scale,
                target_servings=actual_servings,
            )
            ingredient_dtos.append(
                RecipeIngredientDTO(
                    recipe_ingredient_id=recipe_ingredient.id,
                    master_ingredient_id=ingredient.id,
                    name=ingredient.name,
                    required_quantity=scaled_qty,
                    unit=recipe_ingredient.unit,
                    display_quantity=display_qty,
                    display_unit=display_unit,
                    is_optional=is_optional_line(recipe_ingredient, ingredient),
                    preparation_note=recipe_ingredient.preparation_note,
                )
            )
        return RecipeDetailDTO(
            **self._to_list_item(recipe).model_dump(),
            servings=actual_servings,
            instructions=recipe.instructions,
            nutrition=RecipeNutritionDTO(
                calories=nutrition.calories,
                protein_g=nutrition.protein_g,
                fat_g=nutrition.fat_g,
                carbs_g=nutrition.carbs_g,
                sugar_g=nutrition.sugar_g,
                other_nutrients=nutrition.other_nutrients,
            ),
            # Keep the strict ingredient calculation separate from the chart estimate.
            catalog_nutrition=(
                self._scaled_nutrition(recipe, scale)
                if None in (nutrition.protein_g, nutrition.fat_g, nutrition.carbs_g)
                and any(value is not None for value in (
                    recipe.total_calories, recipe.total_protein_g,
                    recipe.total_fat_g, recipe.total_carbs_g,
                ))
                else None
            ),
            ingredients=ingredient_dtos,
        )

    async def _find_recipe(
        self,
        recipe_id: UUID,
        *,
        lock: bool = False,
    ) -> RecipeModel:
        """Fetch one recipe, optionally locking it for a mutation."""
        statement = select(RecipeModel).where(RecipeModel.id == recipe_id)
        if lock:
            statement = statement.with_for_update()
        recipe = (await self.db_session.execute(statement)).scalar_one_or_none()
        if recipe is None:
            raise RecipeNotFoundError()
        return recipe

    async def _find_recipe_ingredients(
        self,
        recipe_id: UUID,
    ) -> list[tuple[RecipeIngredientModel, MasterIngredientModel]]:
        """Fetch ingredients in the seed-defined creation order."""
        result = await self.db_session.execute(
            select(RecipeIngredientModel, MasterIngredientModel)
            .join(
                MasterIngredientModel,
                MasterIngredientModel.id == RecipeIngredientModel.master_ingredient_id,
            )
            .options(joinedload(MasterIngredientModel.category))
            .where(RecipeIngredientModel.recipe_id == recipe_id)
            .order_by(RecipeIngredientModel.created_at, RecipeIngredientModel.id),
        )
        return list(result.tuples().all())

    @staticmethod
    def _filters(
        *,
        query: str | None,
        tag: str | None,
        dish_type: str | None,
        max_cooking_minutes: int | None,
    ) -> list[ColumnElement[bool]]:
        """Build case-insensitive text, tag, and cooking-time filters."""
        filters: list[ColumnElement[bool]] = []
        if query is not None and (normalized_query := query.strip().casefold()):
            filters.append(
                func.lower(RecipeModel.name).contains(normalized_query, autoescape=True),
            )
        if dish_type and (category := dish_type.strip()):
            filters.append(RecipeModel.tags["dish_type"].as_string() == category)
        if tag is not None and (normalized_tag := tag.strip().casefold()):
            filters.append(RecipeModel.tags["values"].contains([normalized_tag]))
        if max_cooking_minutes is not None:
            filters.append(RecipeModel.estimated_cooking_minutes <= max_cooking_minutes)
        return filters

    @staticmethod
    def _to_list_item(recipe: RecipeModel) -> RecipeListItemDTO:
        """Map a loaded ORM recipe to its public browse representation."""
        return RecipeListItemDTO(
            id=recipe.id,
            name=recipe.name,
            description=recipe.description,
            media_url=recipe.media_url,
            default_servings=recipe.default_servings,
            estimated_cooking_minutes=recipe.estimated_cooking_minutes,
            estimated_cost=recipe.estimated_cost,
            tags=recipe.tags,
        )

    @staticmethod
    def _scaled_nutrition(recipe: RecipeModel, scale: Decimal) -> RecipeNutritionDTO:
        """Scale numeric nutrition values while retaining nonnumeric JSON metadata."""
        return RecipeNutritionDTO(
            calories=RecipeService._scale_decimal(recipe.total_calories, scale),
            protein_g=RecipeService._scale_decimal(recipe.total_protein_g, scale),
            fat_g=RecipeService._scale_decimal(recipe.total_fat_g, scale),
            carbs_g=RecipeService._scale_decimal(recipe.total_carbs_g, scale),
            sugar_g=RecipeService._scale_decimal(recipe.total_sugar_g, scale),
            other_nutrients={
                nutrient: RecipeService._scale_json_value(value, scale)
                for nutrient, value in recipe.other_nutrients.items()
            },
        )

    @staticmethod
    def _scale_decimal(value: Decimal | None, scale: Decimal) -> Decimal | None:
        """Scale one nullable database numeric value exactly."""
        return value * scale if value is not None else None

    @staticmethod
    def _scale_json_value(value: object, scale: Decimal) -> object:
        """Scale a numeric supplemental nutrient while preserving other JSON data."""
        if isinstance(value, int | float | Decimal):
            return float(Decimal(str(value)) * scale)
        return value
