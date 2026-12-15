"""Static checks for the Alembic migration chain."""

from pathlib import Path

from alembic.config import Config
from alembic.script import ScriptDirectory

BACKEND_ROOT = Path(__file__).resolve().parents[2]
FRESHCHECK_ASSESSMENT_REVISION = "98d6d2fdff50"
AI_CATALOG_REVISION = "e2b4f68a10cd"
RECIPE_UNIT_REPAIR_REVISION = "a7c1d94e5b20"


def test_freshcheck_assessment_revision_is_the_only_alembic_head() -> None:
    """CI rejects divergent migrations before any database is contacted."""
    config = Config(str(BACKEND_ROOT / "alembic.ini"))
    config.set_main_option("script_location", str(BACKEND_ROOT / "alembic"))

    script = ScriptDirectory.from_config(config)
    heads = script.get_heads()

    assert heads == ["f4109c1b63de"]
    assert script.get_revision(heads[0]).down_revision == "de74b03a2c19"
    assert script.get_revision("de74b03a2c19").down_revision == "c28d4e7f9021"
    assert script.get_revision("c28d4e7f9021").down_revision == "b83f21d9c604"
    meal_revision = script.get_revision("b83f21d9c604")
    assert meal_revision is not None
    assert meal_revision.down_revision == RECIPE_UNIT_REPAIR_REVISION
    repair_rev = script.get_revision(RECIPE_UNIT_REPAIR_REVISION)
    assert repair_rev is not None
    assert repair_rev.down_revision == AI_CATALOG_REVISION
    ai_rev = script.get_revision(AI_CATALOG_REVISION)
    assert ai_rev is not None
    assert ai_rev.down_revision == FRESHCHECK_ASSESSMENT_REVISION
