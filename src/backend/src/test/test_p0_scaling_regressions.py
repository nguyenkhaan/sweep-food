"""Regression tests for P0 unified recipe, nutrition, and shopping scaling."""

from __future__ import annotations

from datetime import UTC, datetime
from decimal import Decimal
from types import SimpleNamespace
from typing import cast
from unittest.mock import AsyncMock
from uuid import UUID, uuid4

import pytest
from sqlalchemy.ext.asyncio import AsyncSession

from AI.catalog.importer import (
    DEFAULT_BUNDLE_DIR,
    ImportReport,
    load_catalog_bundle,
    transform_catalog_bundle,
    transform_recipe_ingredients,
)
from AI.recommendation.formatting import format_candidate_recommendation
from AI.scaling import (
    NutritionLineInput,
    compute_nutrition_from_lines,
    SEASONING_CATEGORY_NAME,
    is_optional_ingredient,
    is_sublinear_scaling,
    scale_canonical_quantity,
    scale_culinary_display,
)
from src.model.enum_model import MealSlot, MeasurementUnit
from src.model.ingredient_category_model import IngredientCategoryModel
from src.model.inventory_batch_model import InventoryBatchModel
from src.model.master_ingredient_model import MasterIngredientModel
from src.model.recipe_ingredient_model import RecipeIngredientModel
from src.model.recipe_model import RecipeModel
from src.module.cooking.cooking_helper import CookingHelper
from src.model.meal_plan_item_model import MealPlanItemModel
from src.model.shopping_list_item_model import ShoppingListItemModel
from src.model.shopping_list_model import ShoppingListModel
from src.module.inventory.inventory_service import InventoryService
from src.module.shopping_lists.shopping_dto import GenerateShoppingListRequestDTO
from src.module.shopping_lists.shopping_service import ShoppingService
from src.module.recipes.recipe_service import RecipeService
from src.service.fefo_service import FEFOService
from src.service.recipe_quantity import compute_recipe_nutrition


def _cat(name: str) -> IngredientCategoryModel:
    return IngredientCategoryModel(id=uuid4(), name=name)


def _master(
    name: str,
    category_name: str,
    *,
    calories: Decimal | None = None,
    sugar_g: Decimal | None = None,
    sodium_mg: Decimal | None = None,
) -> MasterIngredientModel:
    return MasterIngredientModel(
        id=uuid4(),
        name=name,
        category_id=uuid4(),
        canonical_unit=MeasurementUnit.GRAM,
        calories=calories,
        protein_g=Decimal("0.0"),
        fat_g=Decimal("0.0"),
        carbs_g=Decimal("0.0"),
        sugar_g=sugar_g,
        sodium_mg=sodium_mg,
        other_nutrients={},
        category=_cat(category_name),
    )


def _ri(
    recipe_id: UUID,
    master: MasterIngredientModel,
    qty: Decimal,
    unit: MeasurementUnit,
    *,
    display_qty: Decimal | None = None,
    display_unit: str | None = None,
    is_optional: bool = False,
    ai_attrs: dict[str, object] | None = None,
) -> RecipeIngredientModel:
    return RecipeIngredientModel(
        id=uuid4(),
        recipe_id=recipe_id,
        master_ingredient_id=master.id,
        required_quantity=qty,
        unit=unit,
        display_quantity=display_qty,
        display_unit=display_unit,
        is_optional=is_optional,
        ai_attributes=ai_attrs or {},
    )


@pytest.mark.anyio
async def test_unmeasured_rule_seasonings_display_vua_du_and_exclude_fake_nutrition() -> (
    None
):
    """Unmeasured vague_portion_fallback salt/sugar never emit 1g-2.5g or fake nutrition."""
    recipe_id = uuid4()
    recipe = RecipeModel(
        id=recipe_id,
        name="Thịt kho",
        description="Test",
        instructions={"steps": []},
        default_servings=Decimal("4.00"),
        estimated_cooking_minutes=30,
        total_calories=Decimal("520.0"),
        total_protein_g=Decimal("30.0"),
        total_fat_g=Decimal("40.0"),
        total_carbs_g=Decimal("8.0"),
        total_sugar_g=Decimal("8.0"),
        other_nutrients={"sodium_mg": 1200.0},
        tags={},
    )
    pork = _master(
        "Thịt ba chỉ",
        "Thịt và sản phẩm chế biến",
        calories=Decimal("260.0"),
        sugar_g=Decimal("0.0"),
        sodium_mg=Decimal("55.0"),
    )
    salt = _master(
        "Muối ăn",
        SEASONING_CATEGORY_NAME,
        calories=Decimal("0.0"),
        sugar_g=Decimal("0.0"),
        sodium_mg=Decimal("38758.0"),
    )
    sugar_vague = _master(
        "Đường kính",
        "Đồ ngọt (đường, bánh, mứt, kẹo)",
        calories=Decimal("397.0"),
        sugar_g=Decimal("99.8"),
        sodium_mg=Decimal("1.0"),
    )
    sugar_measured = _master(
        "Đường cát",
        "Đồ ngọt (đường, bánh, mứt, kẹo)",
        calories=Decimal("397.0"),
        sugar_g=Decimal("99.8"),
        sodium_mg=Decimal("1.0"),
    )

    rows = [
        (
            _ri(
                recipe_id,
                pork,
                Decimal("150.000"),
                MeasurementUnit.GRAM,
                display_qty=Decimal("150.000"),
                display_unit="g",
                ai_attrs={
                    "ingredient_role": "core",
                    "nutrition_scope": "included",
                    "weight_source": "measured_mass_volume",
                    "estimated_weight_g": "150.0",
                    "required_quantity": "150.0",
                    "unit": "GRAM",
                    "unit_vi": "g",
                },
            ),
            pork,
        ),
        (
            _ri(
                recipe_id,
                salt,
                Decimal("3.000"),
                MeasurementUnit.GRAM,
                display_qty=None,
                display_unit="phần ăn",
                is_optional=True,
                ai_attrs={
                    "ingredient_role": "seasoning",
                    "nutrition_scope": "excluded_seasoning",
                    "weight_source": "vague_portion_fallback",
                    "estimated_weight_g": "3.0",
                    "required_quantity": "",
                    "unit": "OTHER",
                    "unit_vi": "phần ăn",
                },
            ),
            salt,
        ),
        (
            _ri(
                recipe_id,
                sugar_vague,
                Decimal("8.000"),
                MeasurementUnit.GRAM,
                display_qty=None,
                display_unit="phần ăn",
                is_optional=True,
                ai_attrs={
                    "ingredient_role": "seasoning",
                    "nutrition_scope": "excluded_seasoning",
                    "weight_source": "vague_portion_fallback",
                    "estimated_weight_g": "8.0",
                    "required_quantity": "",
                    "unit": "OTHER",
                    "unit_vi": "phần ăn",
                },
            ),
            sugar_vague,
        ),
        (
            _ri(
                recipe_id,
                sugar_measured,
                Decimal("12.600"),
                MeasurementUnit.GRAM,
                display_qty=Decimal("1.000"),
                display_unit="muỗng canh",
                is_optional=True,
                ai_attrs={
                    "ingredient_role": "seasoning",
                    "nutrition_scope": "excluded_seasoning",
                    "weight_source": "unit_conversion_std",
                    "estimated_weight_g": "12.6",
                    "required_quantity": "1.0",
                    "unit": "MUONG_CANH",
                    "unit_vi": "muỗng canh",
                },
            ),
            sugar_measured,
        ),
    ]

    service = RecipeService(AsyncMock(spec=AsyncSession))
    service._find_recipe = AsyncMock(return_value=recipe)  # type: ignore[method-assign]
    service._find_recipe_ingredients = AsyncMock(return_value=rows)  # type: ignore[method-assign]

    detail = await service.get_recipe(recipe_id, Decimal("1.00"))
    by_name = {item.name: item for item in detail.ingredients}

    assert by_name["Thịt ba chỉ"].required_quantity == Decimal(40)
    assert by_name["Thịt ba chỉ"].display_quantity == Decimal(40)
    assert by_name["Thịt ba chỉ"].display_unit == "g"

    assert by_name["Muối ăn"].is_optional is True
    assert by_name["Muối ăn"].display_quantity == Decimal("0.25")
    assert by_name["Muối ăn"].display_unit == "muỗng cà phê"

    assert by_name["Đường kính"].is_optional is True
    assert by_name["Đường kính"].display_quantity == Decimal("0.50")
    assert by_name["Đường kính"].display_unit == "muỗng cà phê"

    # 1 muỗng canh * (0.25 ** 0.7 = 0.3789) -> < 0.5 -> 1.137 muỗng cà phê -> 1 muỗng cà phê
    assert by_name["Đường cát"].display_quantity == Decimal(1)
    assert by_name["Đường cát"].display_unit == "muỗng cà phê"

    # Unknown seasoning quantities make the total unavailable rather than
    # presenting the measured ingredients' partial sum as a complete total.
    assert detail.nutrition.sugar_g is None
    assert detail.nutrition.other_nutrients == {}
    estimate = detail.catalog_nutrition
    assert estimate is not None
    assert (estimate.calories, estimate.protein_g, estimate.fat_g, estimate.carbs_g) == (
        Decimal(130), Decimal("7.5"), Decimal(10), Decimal(2)
    )

    helper = CookingHelper(cast(AsyncSession, None), FEFOService())
    preview = helper.build_preview(recipe, rows, [], 1.0)
    assert preview.nutrition_estimate.sugar_g is None


def test_category_vs_role_and_spoon_and_fraction_cleanup() -> None:
    """Core sauce in seasoning category scales linearly; oil/sugar scale sublinearly."""
    assert (
        is_sublinear_scaling(
            is_optional=False,
            is_seasoning_category=True,
            ai_attrs={"ingredient_role": "core"},
        )
        is False
    )
    assert (
        is_optional_ingredient(
            is_optional=False,
            is_seasoning_category=True,
            ai_attrs={"ingredient_role": "core"},
        )
        is False
    )

    # A catalog garnish role does not by itself make an ingredient optional.
    for name in ("Lá giang", "Rau mùi tàu", "Rau ngổ"):
        ingredient = _master(name, "Rau, quả, củ dùng làm rau")
        line = _ri(
            uuid4(), ingredient, Decimal("150"), MeasurementUnit.GRAM,
            ai_attrs={"ingredient_role": "garnish", "nutrition_scope": "included"},
        )
        helper = CookingHelper(cast(AsyncSession, None), FEFOService())
        recipe = RecipeModel(id=line.recipe_id, name="Canh", default_servings=4)
        availability = helper.build_availability(recipe, [(line, ingredient)], [], 2)
        item = availability.items[0]
        assert item.is_optional is False
        assert item.state == "shortage"
        assert item.required_quantity == 75
        assert helper.build_preview(recipe, [(line, ingredient)], [], 2).missing_ingredients[0].ingredient_name == name

    assert is_optional_ingredient(
        is_optional=True,
        is_seasoning_category=False,
        ai_attrs={"ingredient_role": "garnish"},
    )

    # Original measured mass is preserved at the recipe's default servings.
    assert scale_canonical_quantity(
        Decimal("13.600"),
        "GRAM",
        Decimal(1),
        seasoning=True,
        round_unscaled_fractional=True,
    ) == Decimal("13.600")

    # 1 muỗng canh at 0.25x -> 1 muỗng cà phê
    q, u = scale_culinary_display(
        display_qty=Decimal(1),
        display_unit="muỗng canh",
        canonical_qty=Decimal(5),
        canonical_unit="GRAM",
        scale=Decimal("0.25"),
        seasoning=True,
        is_optional_or_sublinear=True,
        ai_attrs={"weight_source": "unit_conversion_std", "required_quantity": "1"},
    )
    assert (q, u) == (Decimal(1), "muỗng cà phê")


def test_excluded_scope_omitted_from_recipe_preview_and_formatting() -> None:
    """nutrition_scope='excluded' rows are omitted from display, preview, and AI formatting."""
    recipe_id = uuid4()
    recipe = RecipeModel(
        id=recipe_id,
        name="Thịt kho rượu",
        description="Test",
        instructions={"steps": []},
        default_servings=Decimal("2.00"),
        estimated_cooking_minutes=20,
        total_calories=Decimal("200.0"),
        other_nutrients={},
        tags={},
    )
    wine = _master("Rượu trắng", SEASONING_CATEGORY_NAME)
    excluded_ri = _ri(
        recipe_id,
        wine,
        Decimal("1.000"),
        MeasurementUnit.OTHER,
        ai_attrs={
            "ingredient_role": "seasoning",
            "nutrition_scope": "excluded",
            "weight_source": "wash_drain_discarded",
        },
    )
    helper = CookingHelper(cast(AsyncSession, None), FEFOService())
    preview = helper.build_preview(recipe, [(excluded_ri, wine)], [], 2.0)
    assert preview.scaled_ingredients == []

    formatted = format_candidate_recommendation(
        cand={"id": str(recipe_id), "name": "Thịt kho rượu"},
        full_rec={"id": str(recipe_id), "name": "Thịt kho rượu", "default_servings": 2},
        score=1.0,
        feats={"core_coverage": 1.0},
        r_ings=[
            {
                "master_ingredient_name": "Rượu trắng",
                "estimated_weight_g": 0.0,
                "ingredient_role": "seasoning",
                "nutrition_scope": "excluded",
            },
            {
                "master_ingredient_name": "Muối",
                "estimated_weight_g": 3.0,
                "ingredient_role": "seasoning",
                "nutrition_scope": "excluded_seasoning",
                "weight_source": "vague_portion_fallback",
                "unit_vi": "phần ăn",
            },
            {
                "master_ingredient_name": "Ngò rí",
                "estimated_weight_g": 10.0,
                "ingredient_role": "garnish",
                "nutrition_scope": "included",
                "weight_source": "vague_portion_fallback",
                "unit_vi": "phần ăn",
            },
        ],
        pantry_dict={"items": [{"name": "Muối", "quantity_g": 100.0, "is_staple": True}]},
        household_size=1.0,
    )
    assert formatted["matched_ingredients"] == []
    assert formatted["missing_ingredients"] == []
    assert [i["name"] for i in formatted["optional_ingredients"]] == ["Ngò rí"]
    assert formatted["staple_ingredients"][0]["display"] == "Muối (0.25 muỗng cà phê)"




def test_compute_recipe_nutrition_does_not_fallback_when_master_missing() -> None:
    """Missing ingredient nutrition cannot be replaced with recipe-level totals."""
    recipe = RecipeModel(
        id=uuid4(),
        name="Smoothie",
        description="Test",
        instructions={"steps": []},
        default_servings=Decimal("2.00"),
        estimated_cooking_minutes=5,
        total_calories=Decimal("122.0"),
        total_protein_g=Decimal("6.4"),
        total_fat_g=Decimal("6.6"),
        total_carbs_g=Decimal("9.6"),
        total_sugar_g=Decimal("9.6"),
        other_nutrients={"calcium_mg": 226.0},
        tags={},
    )
    milk = _master("Milk", "Sữa")
    ri = _ri(cast(UUID, recipe.id), milk, Decimal(500), MeasurementUnit.ML)
    totals = compute_recipe_nutrition(
        recipe,
        [(ri, milk)],
        Decimal("0.5"),
    )
    assert totals.calories is None
    assert totals.other_nutrients == {}
    assert SimpleNamespace(totals=totals).totals.protein_g == Decimal("0.000")


def test_catalog_has_no_kg_in_gram_or_liters_in_ml() -> None:
    """Catalog mass and volume units retain the source magnitude."""
    bundle = load_catalog_bundle(DEFAULT_BUNDLE_DIR)
    transformed, _ = transform_catalog_bundle(bundle)

    kg_in_gram = 0
    lit_in_gram = 0

    for ri in transformed.recipe_ingredients:
        ai = cast(dict[str, object], ri["ai_attributes"] or {})
        uv = str(ai.get("unit_vi") or "").strip().lower()
        unit = cast(MeasurementUnit, ri["unit"])
        req = cast(Decimal, ri["required_quantity"])
        if uv == "kg" and unit == MeasurementUnit.GRAM and req < Decimal(10):
            kg_in_gram += 1
        if uv in {"l", "lít", "lit"} and unit in {MeasurementUnit.GRAM, MeasurementUnit.ML} and req < Decimal(10):
            lit_in_gram += 1


    assert kg_in_gram == 0
    assert lit_in_gram == 0


@pytest.mark.parametrize("source", [
    "unknown_edible_yield", "unknown_retained_wine", "unknown_retained_coating",
    "unknown_component_split", "unknown_stock_extraction", "unmatched_no_nutrition",
])
def test_unknown_consumed_mass_never_uses_purchase_mass(source: str) -> None:
    def line(weight_source: str, quantity: str) -> NutritionLineInput:
        return NutritionLineInput(
            required_quantity=Decimal(quantity), unit_code="GRAM",
            is_optional=False, is_seasoning_category=False,
            ai_attrs={"weight_source": weight_source, "nutrition_scope": "included"},
            per_100g_calories=Decimal(100), per_100g_protein_g=None,
            per_100g_fat_g=None, per_100g_carbs_g=None, per_100g_sugar_g=None,
            per_100g_sodium_mg=None,
        )

    totals = compute_nutrition_from_lines(
        [line("measured_mass_volume", "100"), line(source, "500")], Decimal(1)
    )
    assert totals is not None
    assert totals.calories is None


def test_unknown_mass_does_not_fall_back_to_recipe_totals() -> None:
    recipe_id = uuid4()
    recipe = RecipeModel(
        id=recipe_id, name="Test", total_calories=Decimal(500), other_nutrients={},
    )
    master = _master("Bầu", "Rau", calories=Decimal(100))
    ingredient = _ri(
        recipe_id, master, Decimal(700), MeasurementUnit.GRAM,
        ai_attrs={"weight_source": "unknown_edible_yield", "nutrition_scope": "included"},
    )
    totals = compute_recipe_nutrition(recipe, [(ingredient, master)], Decimal(1))
    assert totals.calories is None
    assert totals.other_nutrients == {}


def test_nutrition_tracks_completeness_per_nutrient_and_excludes_lines() -> None:
    def line(calories, protein, sodium, *, attrs=None, quantity=Decimal(100)):
        return NutritionLineInput(
            required_quantity=quantity, unit_code="GRAM", is_optional=False,
            is_seasoning_category=False, ai_attrs=attrs,
            per_100g_calories=calories, per_100g_protein_g=protein,
            per_100g_fat_g=Decimal(0), per_100g_carbs_g=None,
            per_100g_sugar_g=Decimal(0), per_100g_sodium_mg=sodium,
        )

    totals = compute_nutrition_from_lines(
        [
            line(Decimal(100), Decimal(0), Decimal(10)),
            line(None, Decimal(2), None),
            line(None, None, None, attrs={"nutrition_scope": "excluded"}),
        ],
        Decimal(1), allowed_other_keys=frozenset({"sodium_mg"}),
    )
    assert totals is not None
    assert totals.calories is None
    assert totals.protein_g == Decimal("2.0")
    assert totals.fat_g == Decimal("0.0")
    assert totals.carbs_g is None
    assert totals.sugar_g == Decimal("0.0")
    assert totals.other_nutrients == {}


@pytest.mark.parametrize("quantity", [None, Decimal(0)])
def test_missing_quantity_blocks_subtotal_and_recipe_fallback(quantity) -> None:
    recipe_id = uuid4()
    recipe = RecipeModel(
        id=recipe_id, name="Test", total_calories=Decimal(500), other_nutrients={},
    )
    master = _master("Rau", "Rau", calories=Decimal(100))
    known = _ri(recipe_id, master, Decimal(100), MeasurementUnit.GRAM)
    missing = _ri(recipe_id, master, Decimal(100), MeasurementUnit.GRAM)
    missing.required_quantity = quantity
    totals = compute_recipe_nutrition(recipe, [(known, master), (missing, master)], Decimal(1))
    assert totals.calories is None
    assert totals.protein_g is None


def test_recipe_totals_fallback_only_without_ingredient_lines() -> None:
    recipe = RecipeModel(name="Test", total_calories=Decimal(500), other_nutrients={})
    assert compute_recipe_nutrition(recipe, [], Decimal("0.5")).calories == Decimal(250)


@pytest.mark.parametrize("source", [
    "unknown_component_split", "unknown_stock_extraction", "unmatched_no_nutrition",
])
def test_recommendation_does_not_display_partial_nutrition(source: str) -> None:
    formatted = format_candidate_recommendation(
        cand={"id": str(uuid4())},
        full_rec={"name": "Test", "default_servings": 1, "total_calories": 500},
        score=1.0, feats={},
        r_ings=[
            {"cleaned_name": "Rau", "unit": "GRAM", "required_quantity": 100,
             "calories": 100, "protein_g": 2},
            {"cleaned_name": "Khác", "unit": "GRAM", "required_quantity": 100,
             "weight_source": source, "calories": 200},
        ],
        pantry_dict={"items": []}, household_size=1,
    )
    assert formatted["calories_total"] is None
    assert formatted["calories_per_serving"] is None
    assert formatted["protein_g"] is None


@pytest.mark.parametrize("scope", ["included", "excluded_seasoning"])
def test_vague_seasoning_excluded_but_measured_count_included(scope: str) -> None:
    def line(quantity: str, unit: str) -> NutritionLineInput:
        return NutritionLineInput(
            required_quantity=Decimal(100), unit_code="GRAM",
            is_optional=True, is_seasoning_category=True,
            ai_attrs={
                "ingredient_role": "seasoning", "nutrition_scope": scope,
                "weight_source": "vague_portion_fallback", "estimated_weight_g": "100",
                "required_quantity": quantity, "unit": "OTHER", "unit_vi": unit,
            },
            per_100g_calories=Decimal(100), per_100g_protein_g=None,
            per_100g_fat_g=None, per_100g_carbs_g=None, per_100g_sugar_g=None,
            per_100g_sodium_mg=None,
        )

    totals = compute_nutrition_from_lines(
        [line("", "phần ăn"), line("3", "trái")], Decimal(1)
    )
    assert totals is not None
    assert totals.calories is None
    measured = compute_nutrition_from_lines([line("3", "trái")], Decimal(1))
    assert measured is not None
    assert measured.calories == Decimal("100.0")


def test_import_preserves_source_display_and_profiles_scale_once() -> None:
    recipe_id, master_id = uuid4(), uuid4()
    rows = []
    for quantity, unit in [("3", "trái"), ("", "phần ăn")]:
        rows.append({
            "id": str(uuid4()), "recipe_id": str(recipe_id),
            "master_ingredient_code": "salt", "cleaned_name": "muối",
            "required_quantity": quantity, "unit": "OTHER", "unit_vi": unit,
            "estimated_weight_g": "30", "ingredient_role": "seasoning",
            "nutrition_scope": "included", "weight_source": "vague_portion_fallback",
        })
    measured, vague = transform_recipe_ingredients(
        rows, {recipe_id}, {"salt": master_id}, {}, uuid4(), {}, ImportReport()
    )
    assert measured["display_quantity"] == Decimal(3)
    assert measured["display_unit"] == "trái"
    assert vague["display_quantity"] is None
    assert vague["display_unit"] == "phần ăn"
    attrs = cast(dict[str, object], vague["ai_attributes"])
    display = scale_culinary_display(
        display_qty=None, display_unit="phần ăn", canonical_qty=Decimal(30),
        canonical_unit="GRAM", scale=Decimal(1), seasoning=True,
        is_optional_or_sublinear=True, ai_attrs=attrs, ingredient_name="muối",
        target_servings=Decimal(4),
    )
    assert display == (Decimal("0.75"), "muỗng cà phê")


@pytest.mark.parametrize(("quantity", "unit"), [("13.6", "g"), ("0.3", "muỗng cà phê"), ("0.5", "trái")])
def test_unscaled_measured_display_preserves_fraction(quantity: str, unit: str) -> None:
    assert scale_culinary_display(
        display_qty=Decimal(quantity), display_unit=unit,
        canonical_qty=Decimal(quantity), canonical_unit="GRAM", scale=Decimal(1),
        seasoning=True, is_optional_or_sublinear=True,
        ai_attrs={"required_quantity": quantity, "unit_vi": unit, "weight_source": "unit_conversion_std"},
    ) == (Decimal(quantity), unit)


# Result of the owner-row lock that serializes shopping-list generation; unused.
_LOCK_RESULT = SimpleNamespace()


def _empty_scalars() -> SimpleNamespace:
    """Execute result for reading the lines of a freshly created (empty) cart."""
    return SimpleNamespace(scalars=lambda: SimpleNamespace(all=list))


@pytest.mark.anyio
@pytest.mark.parametrize("servings", range(1, 7))
async def test_shopping_and_cooking_agree_on_scaled_shortfalls(servings: int) -> None:
    """Independent examples cover repeated count lines and missing optional amounts."""
    recipe_id, plan_id, user_id = uuid4(), uuid4(), uuid4()
    recipe = RecipeModel(
        id=recipe_id, name="Scaling fixture", default_servings=Decimal(2),
        other_nutrients={},
    )
    egg = _master("Egg", "Produce")
    flour = _master("Flour", "Produce")
    garnish = _master("Garnish", "Produce")
    rows = [
        (_ri(recipe_id, egg, Decimal("2"), MeasurementUnit.PIECE), egg),
        (_ri(recipe_id, egg, Decimal("1"), MeasurementUnit.PIECE), egg),
        (_ri(recipe_id, flour, Decimal("100"), MeasurementUnit.GRAM), flour),
        (_ri(
            recipe_id, garnish, Decimal("2"), MeasurementUnit.GRAM,
            is_optional=True, display_qty=None, display_unit="phần ăn",
            ai_attrs={
                "ingredient_role": "garnish",
                "weight_source": "vague_portion_fallback",
                "required_quantity": "",
                "unit": "OTHER",
                "unit_vi": "phần ăn",
            },
        ), garnish),
    ]
    item = MealPlanItemModel(servings=float(servings), meal_plan_id=plan_id,
                             planned_for=datetime(2098, 1, 1).date(), meal_slot=MealSlot.LUNCH)
    query_rows = [(item, recipe, line, master) for line, master in rows]
    result = SimpleNamespace(tuples=lambda: SimpleNamespace(all=lambda: query_rows))
    session = AsyncMock(spec=AsyncSession)
    session.execute.side_effect = [_LOCK_RESULT, result, _empty_scalars(), _empty_scalars()]
    added: list[object] = []

    def add(instance: object) -> None:
        if isinstance(instance, (ShoppingListModel, ShoppingListItemModel)):
            instance.id = uuid4()
        added.append(instance)

    session.add.side_effect = add
    shopping = ShoppingService(session, cast(InventoryService, object()))
    shopping._find_plan = AsyncMock(return_value=SimpleNamespace(id=plan_id))
    shopping._find_receipt = AsyncMock(return_value=None)
    shopping._latest_active = AsyncMock(return_value=None)
    shopping._find_list = AsyncMock()
    shopping._record_receipt = lambda *args: None
    await shopping.generate(
        user_id, GenerateShoppingListRequestDTO(meal_plan_id=plan_id), "scaling",
    )
    items = {
        obj.master_ingredient_id: shopping._to_item_dto(obj, None)
        for obj in added if isinstance(obj, ShoppingListItemModel)
    }
    preview = CookingHelper(session, FEFOService()).build_preview(
        recipe, rows, [], float(servings),
    )
    scaled = {line.recipe_ingredient_id: line for line in preview.scaled_ingredients}
    missing = {line.recipe_ingredient_id: line for line in preview.missing_ingredients}

    # These values are hand-calculated from the two-serving recipe, not from
    # the scaling implementation used by both services.
    expected_egg_lines = [
        (1, 0.5), (2, 1), (3, 1.5), (4, 2), (5, 2.5), (6, 3),
    ][servings - 1]
    expected_egg_total = [1.5, 3, 4.5, 6, 7.5, 9][servings - 1]
    expected_flour = [50, 100, 150, 200, 250, 300][servings - 1]
    assert set(items) == {egg.id, flour.id}
    for index, expected in enumerate(expected_egg_lines):
        line = rows[index][0]
        assert (scaled[line.id].required_quantity, scaled[line.id].unit) == (
            expected, MeasurementUnit.PIECE,
        )
        assert (missing[line.id].missing_quantity, missing[line.id].unit) == (
            expected, MeasurementUnit.PIECE,
        )
    flour_line = rows[2][0]
    assert (scaled[flour_line.id].required_quantity, scaled[flour_line.id].unit) == (
        expected_flour, MeasurementUnit.GRAM,
    )
    assert (missing[flour_line.id].missing_quantity, missing[flour_line.id].unit) == (
        expected_flour, MeasurementUnit.GRAM,
    )
    assert set(missing) == {rows[0][0].id, rows[1][0].id, flour_line.id}
    for master, quantity, unit in (
        (egg, expected_egg_total, MeasurementUnit.PIECE),
        (flour, expected_flour, MeasurementUnit.GRAM),
    ):
        assert (items[master.id].required_quantity, items[master.id].unit) == (
            quantity, unit,
        )
        assert items[master.id].available_quantity == 0
        assert items[master.id].missing_quantity == quantity
    assert rows[3][0].id in scaled
    assert rows[3][0].id not in missing


@pytest.mark.anyio
@pytest.mark.parametrize("servings", range(1, 7))
async def test_shopping_and_cooking_share_partial_stock_across_batches(
    servings: int,
) -> None:
    """Shopping totals and cooking allocations use the same partial inventory."""
    recipe_id, plan_id, user_id = uuid4(), uuid4(), uuid4()
    recipe = RecipeModel(
        id=recipe_id, name="Partial stock", default_servings=Decimal(2),
        other_nutrients={},
    )
    flour = _master("Flour", "Produce")
    lines = [
        _ri(recipe_id, flour, Decimal(quantity), MeasurementUnit.GRAM)
        for quantity in ("120", "80")
    ]
    batches = [
        InventoryBatchModel(
            id=uuid4(), master_ingredient_id=flour.id, current_quantity=quantity,
            unit=MeasurementUnit.GRAM, expires_at=datetime(2099, 1, day, tzinfo=UTC),
            created_at=datetime(2026, 1, 1, tzinfo=UTC),
        )
        for quantity, day in ((20.0, 1), (30.0, 2))
    ]
    item = MealPlanItemModel(servings=float(servings), meal_plan_id=plan_id,
                             planned_for=datetime(2098, 1, 1).date(), meal_slot=MealSlot.LUNCH)
    query_rows = [(item, recipe, line, flour) for line in lines]
    requirement_result = SimpleNamespace(
        tuples=lambda: SimpleNamespace(all=lambda: query_rows),
    )
    inventory_result = SimpleNamespace(
        scalars=lambda: SimpleNamespace(all=lambda: batches),
    )
    session = AsyncMock(spec=AsyncSession)
    # generate(): owner row lock → plan requirements → stock → items of the new cart.
    session.execute.side_effect = [
        _LOCK_RESULT, requirement_result, inventory_result, _empty_scalars(),
    ]
    added: list[object] = []

    def add(instance: object) -> None:
        if isinstance(instance, (ShoppingListModel, ShoppingListItemModel)):
            instance.id = uuid4()
        added.append(instance)

    session.add.side_effect = add
    shopping = ShoppingService(session, cast(InventoryService, object()))
    shopping._find_plan = AsyncMock(return_value=SimpleNamespace(id=plan_id))
    shopping._find_receipt = AsyncMock(return_value=None)
    shopping._latest_active = AsyncMock(return_value=None)
    shopping._find_list = AsyncMock()
    shopping._record_receipt = lambda *args: None
    await shopping.generate(
        user_id, GenerateShoppingListRequestDTO(meal_plan_id=plan_id), "partial-stock",
    )
    items = [obj for obj in added if isinstance(obj, ShoppingListItemModel)]
    assert len(items) == 1
    shopping_item = shopping._to_item_dto(items[0], flour.name)
    preview = CookingHelper(session, FEFOService()).build_preview(
        recipe, [(line, flour) for line in lines], batches, float(servings),
    )

    # Hand-calculated for two recipe lines of 120 g and 80 g per two
    # servings, with 20 g and 30 g already available.
    expected_required = [100, 200, 300, 400, 500, 600][servings - 1]
    expected_missing = [50, 150, 250, 350, 450, 550][servings - 1]
    assert (shopping_item.required_quantity, shopping_item.unit) == (
        expected_required, MeasurementUnit.GRAM,
    )
    assert shopping_item.available_quantity == 50
    assert shopping_item.missing_quantity == expected_missing
    assert sum(line.required_quantity for line in preview.scaled_ingredients) == expected_required
    assert all(line.unit == MeasurementUnit.GRAM for line in preview.scaled_ingredients)
    assert [(entry.batch_id, entry.quantity, entry.unit) for entry in preview.proposed_deductions] == [
        (batches[0].id, 20, MeasurementUnit.GRAM),
        (batches[1].id, 30, MeasurementUnit.GRAM),
    ]
    assert sum(entry.recipe_quantity for entry in preview.proposed_deductions) == 50
    assert all(entry.recipe_unit == MeasurementUnit.GRAM for entry in preview.proposed_deductions)
    assert sum(entry.missing_quantity for entry in preview.missing_ingredients) == expected_missing
    assert all(entry.unit == MeasurementUnit.GRAM for entry in preview.missing_ingredients)
