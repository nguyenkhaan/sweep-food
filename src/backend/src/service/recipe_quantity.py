"""Serving-scale policy shared by recipe detail, cooking, and shopping.

Recipes are stored for ``default_servings``. Scaling every line linearly gives
absurd results (0.3 g of an item, +1 g of fish sauce), so lines are rounded to a
cookable step and seasonings scale sub-linearly because taste does not grow in
proportion to portions.
"""

from __future__ import annotations

from collections.abc import Sequence
from decimal import Decimal

from sqlalchemy import inspect

from AI.scaling import (
    SEASONING_CATEGORY_NAME,
    NutritionLineInput,
    ScaledNutritionTotals,
    compute_nutrition_from_lines,
    is_excluded_scope,
    is_optional_ingredient,
    is_sublinear_scaling,
    scale_canonical_quantity,
    scale_culinary_display,
)
from src.model.enum_model import MeasurementUnit
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel


def is_seasoning(ingredient: MasterIngredientModel) -> bool:
    """Return whether the ingredient belongs to the pantry-staple seasoning category.

    The category relationship is read only when it was eagerly loaded, so this
    never triggers a lazy load on an async session.
    """
    if "category" in inspect(ingredient).unloaded:
        return False
    return ingredient.category.name == SEASONING_CATEGORY_NAME


def scale_quantity(
    quantity: Decimal,
    unit: MeasurementUnit,
    scale: Decimal,
    *,
    seasoning: bool,
) -> Decimal:
    """Scale one recipe line for a serving multiplier and round it to a usable step."""
    return scale_canonical_quantity(
        quantity,
        unit.value,
        scale,
        seasoning=seasoning,
        round_unscaled_fractional=False,
    )


def is_excluded_line(recipe_ingredient: RecipeIngredientModel) -> bool:
    """Return True when the line is excluded from dish display and deduction."""
    return is_excluded_scope(getattr(recipe_ingredient, "ai_attributes", None))


def is_seasoning_line(
    recipe_ingredient: RecipeIngredientModel,
    ingredient: MasterIngredientModel,
) -> bool:
    """Return True when the line is a seasoning or optional pantry staple."""
    return is_sublinear_line(recipe_ingredient, ingredient)


def is_sublinear_line(
    recipe_ingredient: RecipeIngredientModel,
    ingredient: MasterIngredientModel,
) -> bool:
    """Return True when the line scales sub-linearly (seasoning/garnish)."""
    return is_sublinear_scaling(
        is_optional=bool(recipe_ingredient.is_optional),
        is_seasoning_category=is_seasoning(ingredient),
        ai_attrs=getattr(recipe_ingredient, "ai_attributes", None),
    )


def is_optional_line(
    recipe_ingredient: RecipeIngredientModel,
    ingredient: MasterIngredientModel,
) -> bool:
    """Return True when missing stock must not block cooking or shopping."""
    return is_optional_ingredient(
        is_optional=bool(recipe_ingredient.is_optional),
        is_seasoning_category=is_seasoning(ingredient),
        ai_attrs=getattr(recipe_ingredient, "ai_attributes", None),
    )


def scale_recipe_ingredient_quantity(
    recipe_ingredient: RecipeIngredientModel,
    ingredient: MasterIngredientModel,
    scale: Decimal,
) -> Decimal:
    """Scale one ORM recipe-ingredient line using unified step rounding."""
    ai_attrs = getattr(recipe_ingredient, "ai_attributes", None)
    return scale_canonical_quantity(
        Decimal(str(recipe_ingredient.required_quantity)),
        recipe_ingredient.unit.value,
        scale,
        seasoning=is_sublinear_line(recipe_ingredient, ingredient),
        round_unscaled_fractional=bool(ai_attrs),
    )


def scale_recipe_display(
    recipe_ingredient: RecipeIngredientModel,
    ingredient: MasterIngredientModel,
    scaled_canonical_qty: Decimal,
    scale: Decimal,
    *,
    target_servings: Decimal | None = None,
) -> tuple[Decimal | None, str]:
    """Compute human-friendly (display_quantity, display_unit) for an ORM line."""
    return scale_culinary_display(
        display_qty=getattr(recipe_ingredient, "display_quantity", None),
        display_unit=getattr(recipe_ingredient, "display_unit", None),
        canonical_qty=scaled_canonical_qty,
        canonical_unit=recipe_ingredient.unit.value,
        scale=scale,
        seasoning=is_sublinear_line(recipe_ingredient, ingredient),
        is_optional_or_sublinear=is_optional_line(recipe_ingredient, ingredient),
        ai_attrs=getattr(recipe_ingredient, "ai_attributes", None),
        ingredient_name=getattr(ingredient, "name", None),
        target_servings=target_servings,
    )


def compute_recipe_nutrition(
    recipe: RecipeModel,
    ingredients: Sequence[tuple[RecipeIngredientModel, MasterIngredientModel]],
    scale: Decimal,
) -> ScaledNutritionTotals:
    """Compute ingredient-scaled nutrition, using recipe totals only without lines."""
    lines = [
        NutritionLineInput(
            required_quantity=(
                Decimal(str(ri.required_quantity))
                if ri.required_quantity is not None
                else None
            ),
            unit_code=ri.unit.value,
            is_optional=bool(ri.is_optional),
            is_seasoning_category=is_seasoning(ing),
            ai_attrs=getattr(ri, "ai_attributes", None),
            per_100g_calories=getattr(ing, "calories", None),
            per_100g_protein_g=getattr(ing, "protein_g", None),
            per_100g_fat_g=getattr(ing, "fat_g", None),
            per_100g_carbs_g=getattr(ing, "carbs_g", None),
            per_100g_sugar_g=getattr(ing, "sugar_g", None),
            per_100g_sodium_mg=getattr(ing, "sodium_mg", None),
            per_100g_other=getattr(ing, "other_nutrients", None),
        )
        for ri, ing in ingredients
    ]
    computed = compute_nutrition_from_lines(
        lines,
        scale,
        allowed_other_keys=frozenset((recipe.other_nutrients or {}).keys()),
    )
    if computed is not None:
        return computed

    def _scale_opt(val: Decimal | float | None) -> Decimal | None:
        return Decimal(str(val)) * scale if val is not None else None

    other_scaled: dict[str, object] = {
        k: (
            float(Decimal(str(v)) * scale)
            if isinstance(v, (int, float, Decimal))
            else v
        )
        for k, v in (recipe.other_nutrients or {}).items()
    }
    return ScaledNutritionTotals(
        calories=_scale_opt(recipe.total_calories),
        protein_g=_scale_opt(recipe.total_protein_g),
        fat_g=_scale_opt(recipe.total_fat_g),
        carbs_g=_scale_opt(recipe.total_carbs_g),
        sugar_g=_scale_opt(recipe.total_sugar_g),
        other_nutrients=other_scaled,
    )
