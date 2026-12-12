"""Sweep Food SQLAlchemy metadata and table model registrations."""

from src.model.auth_session_model import AuthSessionModel
from src.model.base import Base, CreatedAtUUIDModel, TimestampedUUIDModel, UUIDModel
from src.model.cooking_consumption_model import CookingConsumptionModel
from src.model.cooking_correction_model import CookingCorrectionModel
from src.model.cooking_session_model import CookingSessionModel
from src.model.device_registration_model import DeviceRegistrationModel
from src.model.favorite_menu_item_model import FavoriteMenuItemModel
from src.model.favorite_menu_model import FavoriteMenuModel
from src.model.favorite_recipe_model import FavoriteRecipeModel
from src.model.freshcheck_assessment_model import FreshCheckAssessmentModel
from src.model.freshcheck_mapping_model import MasterIngredientFreshCheckMappingModel
from src.model.freshcheck_model import (
    FreshCheckArchetypeModel,
    FreshCheckClaimModel,
    FreshCheckIngredientModel,
    FreshCheckKBVersionModel,
    FreshCheckSourceModel,
)
from src.model.history_model import IngredientUsageHistoryModel
from src.model.ingredient_alias_model import IngredientAliasModel
from src.model.ingredient_category_model import IngredientCategoryModel
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.inventory_ledger_entry_model import InventoryLedgerEntryModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.meal_plan_model import MealPlanModel
from src.model.notification_model import NotificationModel
from src.model.premium_interest_model import PremiumInterestModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.model.recommendation_item_model import RecommendationItemModel
from src.model.recommendation_run_model import RecommendationRunModel
from src.model.shelf_life_rule_model import ShelfLifeRuleModel
from src.model.shopping_list_item_model import ShoppingListItemModel
from src.model.shopping_list_model import ShoppingListModel
from src.model.shopping_mutation_receipt_model import ShoppingMutationReceiptModel
from src.model.user_feedback_model import UserFeedbackModel
from src.model.user_model import UserModel
from src.model.user_notification_preference_model import UserNotificationPreferenceModel
from src.model.waste_reduction_event_model import WasteReductionEventModel

__all__ = [
    "AuthSessionModel",
    "Base",
    "CookingConsumptionModel",
    "CookingCorrectionModel",
    "CookingSessionModel",
    "CreatedAtUUIDModel",
    "DeviceRegistrationModel",
    "FavoriteMenuItemModel",
    "FavoriteMenuModel",
    "FavoriteRecipeModel",
    "FreshCheckArchetypeModel",
    "FreshCheckAssessmentModel",
    "FreshCheckClaimModel",
    "FreshCheckIngredientModel",
    "FreshCheckKBVersionModel",
    "FreshCheckSourceModel",
    "IngredientAliasModel",
    "IngredientCategoryModel",
    "IngredientUsageHistoryModel",
    "InventoryBatchModel",
    "InventoryLedgerEntryModel",
    "MasterIngredientFreshCheckMappingModel",
    "MasterIngredientModel",
    "MealPlanItemModel",
    "MealPlanModel",
    "NotificationModel",
    "PremiumInterestModel",
    "RecipeIngredientModel",
    "RecipeModel",
    "RecommendationItemModel",
    "RecommendationRunModel",
    "ShelfLifeRuleModel",
    "ShoppingListItemModel",
    "ShoppingListModel",
    "ShoppingMutationReceiptModel",
    "TimestampedUUIDModel",
    "UUIDModel",
    "UserFeedbackModel",
    "UserModel",
    "UserNotificationPreferenceModel",
    "WasteReductionEventModel",
]
