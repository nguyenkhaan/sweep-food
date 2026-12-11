"""Request and response DTOs for the recommendation boundary."""

from datetime import datetime
from decimal import Decimal
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field

from src.module.recipes.recipe_dto import RecipeNutritionDTO
from src.module.safety_dto import CulinaryAdaptationDTO, SafetyDiagnosticDTO


class RecommendationPantryItemDTO(BaseModel):
    """One pantry item supplied to recommendation inference."""

    model_config = ConfigDict(extra="forbid")

    name: str = Field(min_length=1)
    code: str | None = None
    quantity_g: float | None = Field(default=None, gt=0)
    hours_to_expire: float | None = None
    is_staple: bool = False


class RecommendationRequestDTO(BaseModel):
    """Mirror the structured request accepted by SweepFood AI."""

    model_config = ConfigDict(extra="forbid")

    items: list[RecommendationPantryItemDTO]
    alternative_to_recipe_id: UUID | None = None
    household_size: float = Field(default=4, gt=0)
    diet: str | None = None
    scenario_type: str = "custom"
    scenario_types: list[str] = Field(default_factory=list)
    dietary_restrictions: list[str] = Field(default_factory=list)
    allergies: list[str] = Field(default_factory=list)
    disliked_ingredients: list[str] = Field(default_factory=list)
    preferred_cuisines: list[str] = Field(default_factory=list)


class MockRecommendationAnalysisDTO(BaseModel):
    """Expose the temporary interpretation without claiming AI inference occurred."""

    intent: str
    summary: str
    is_mock: bool


class RecommendationRankingFeaturesDTO(BaseModel):
    """Contextual feature values returned by SweepFood AI v2."""

    core_coverage: float = Field(ge=0, le=1)
    core_missing_count: float = Field(ge=0)
    secondary_coverage: float = Field(ge=0, le=1)
    shopping_gap_items: float = Field(ge=0)
    rescue_weight_g: float = Field(ge=0)
    nutrition_confidence: float = Field(ge=0, le=1)
    kcal_per_serving: float = Field(ge=0)
    protein_per_serving: float = Field(ge=0)
    prep_complexity: float = Field(ge=0)


class RecommendationIngredientDTO(BaseModel):
    """Describe one recipe ingredient from the AI result."""

    name: str = Field(min_length=1)
    code: str | None = None
    required_g: float = Field(ge=0)
    display: str = ""
    is_staple: bool = False
    is_present: bool = False
    is_optional: bool = False


class RecommendationRescuedItemDTO(BaseModel):
    """How much of one near-expiry pantry ingredient a recipe uses up."""

    name: str = Field(min_length=1)
    code: str | None = None
    required_g: float = Field(ge=0)
    rescued_g: float = Field(ge=0)
    expiring_g: float = Field(ge=0)
    expires_at: datetime | None = None


class RecommendationTimingsDTO(BaseModel):
    """AI inference latency split in milliseconds."""

    total_ms: float = Field(ge=0)
    candidate_ms: float = Field(ge=0)
    ranker_ms: float = Field(ge=0)


class RecommendationRecipeSummaryDTO(BaseModel):
    """Display-ready recipe card at the recipe's default serving count."""

    id: UUID
    name: str
    media_url: str | None
    estimated_cooking_minutes: int
    default_servings: Decimal
    nutrition: RecipeNutritionDTO


class RecommendationItemDTO(BaseModel):
    """One catalog-backed recipe in the AI-defined order."""

    recipe_id: UUID
    recipe_name: str
    rank: int = Field(ge=1)
    rank_score: float
    ranking_features: RecommendationRankingFeaturesDTO
    matched_ingredients: list[RecommendationIngredientDTO]
    missing_ingredients: list[RecommendationIngredientDTO]
    optional_ingredients: list[RecommendationIngredientDTO]
    staple_ingredients: list[RecommendationIngredientDTO] = Field(default_factory=list)
    servings: int = Field(default=4, ge=1)
    calories_total: float | None = Field(default=None, ge=0)
    calories_per_serving: float | None = Field(default=None, ge=0)
    protein_g: float | None = Field(default=None, ge=0)
    fat_g: float | None = Field(default=None, ge=0)
    carbs_g: float | None = Field(default=None, ge=0)
    rescued_items: list[str]
    rescued_details: list[RecommendationRescuedItemDTO] = Field(default_factory=list)
    fit_reasons: list[str] = Field(default_factory=list)
    adaptations: list[CulinaryAdaptationDTO] = Field(default_factory=list)
    personalization_tier: Literal["FIT", "ADAPTABLE"] = "FIT"
    status_badge: str
    explanation: str
    provider: str
    recipe_summary: RecommendationRecipeSummaryDTO | None = None


class RecommendationListResponseDTO(BaseModel):
    """Return ranked, catalog-backed recipe choices."""

    request: RecommendationRequestDTO
    contract_version: str
    model_version: str
    catalog_revision: str
    ranker_model: str
    timings: RecommendationTimingsDTO
    analysis: MockRecommendationAnalysisDTO
    items: list[RecommendationItemDTO]
    warnings: list[str] = Field(default_factory=list)
    safety_diagnostic: SafetyDiagnosticDTO | None = None
