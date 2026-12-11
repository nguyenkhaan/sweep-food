"""Shared recommendation response mappings."""

from AI.ingredient_names import normalize_text
from AI.recommendation.engine import EngineRecommendation
from src.model.recipe_model import RecipeModel
from src.module.recipes.recipe_dto import RecipeNutritionDTO
from src.module.recommendations.recommendation_dto import (
    RecommendationIngredientDTO,
    RecommendationItemDTO,
    RecommendationRankingFeaturesDTO,
    RecommendationRecipeSummaryDTO,
    RecommendationRescuedItemDTO,
)
from src.module.safety_dto import CulinaryAdaptationDTO


def to_recipe_summary(recipe: RecipeModel) -> RecommendationRecipeSummaryDTO:
    """Map a catalog recipe to the recommendation card contract."""
    return RecommendationRecipeSummaryDTO(
        id=recipe.id,
        name=recipe.name,
        media_url=recipe.media_url,
        estimated_cooking_minutes=recipe.estimated_cooking_minutes,
        default_servings=recipe.default_servings,
        nutrition=RecipeNutritionDTO(
            calories=recipe.total_calories,
            protein_g=recipe.total_protein_g,
            fat_g=recipe.total_fat_g,
            carbs_g=recipe.total_carbs_g,
            sugar_g=recipe.total_sugar_g,
            other_nutrients=recipe.other_nutrients,
        ),
    )


def to_recommendation_item(
    recommendation: EngineRecommendation,
    recipe: RecipeModel,
    rescued_details: list[RecommendationRescuedItemDTO],
    *,
    rank: int,
) -> RecommendationItemDTO:
    """Project one ranked engine result and its stock details onto the API contract."""
    return RecommendationItemDTO(
        recipe_id=recipe.id,
        recipe_name=recipe.name,
        rank=rank,
        rank_score=recommendation.rank_score,
        ranking_features=RecommendationRankingFeaturesDTO(
            **recommendation.ranking_features.model_dump()
        ),
        matched_ingredients=[
            RecommendationIngredientDTO(**item.model_dump())
            for item in recommendation.matched_ingredients
        ],
        missing_ingredients=[
            RecommendationIngredientDTO(**item.model_dump())
            for item in recommendation.missing_ingredients
        ],
        optional_ingredients=[
            RecommendationIngredientDTO(**item.model_dump())
            for item in recommendation.optional_ingredients
        ],
        staple_ingredients=[
            RecommendationIngredientDTO(**item.model_dump())
            for item in recommendation.staple_ingredients
        ],
        servings=recommendation.servings,
        calories_total=recommendation.calories_total,
        calories_per_serving=recommendation.calories_per_serving,
        protein_g=recommendation.protein_g,
        fat_g=recommendation.fat_g,
        carbs_g=recommendation.carbs_g,
        rescued_items=_unique_names(recommendation.rescued_items),
        rescued_details=rescued_details,
        fit_reasons=_extract_fit_reasons(recommendation),
        adaptations=[
            CulinaryAdaptationDTO(**a.model_dump())
            for a in getattr(recommendation, "adaptations", ())
        ],
        personalization_tier=getattr(recommendation, "personalization_tier", "FIT"),
        status_badge=recommendation.status_badge,
        explanation=(
            getattr(recommendation, "explanation", "")
            or "Xếp hạng theo nguyên liệu sẵn có, hạn dùng và hồ sơ cá nhân."
        ),
        provider="SWEEP_FOOD_AI",
        recipe_summary=to_recipe_summary(recipe),
    )


def _unique_names(names: list[str]) -> list[str]:
    first_spelling: dict[str, str] = {}
    for name in names:
        first_spelling.setdefault(normalize_text(name), name)
    return list(first_spelling.values())


def _extract_fit_reasons(recommendation: EngineRecommendation) -> list[str]:
    """Read `fit_reasons` safely while the AI branch adds the attribute."""
    raw: object = getattr(recommendation, "fit_reasons", None)
    if not isinstance(raw, list):
        return []
    return [
        reason.strip() for reason in raw if isinstance(reason, str) and reason.strip()
    ]
