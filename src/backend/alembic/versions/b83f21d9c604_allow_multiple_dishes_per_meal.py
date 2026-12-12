"""Allow multiple dishes per dated meal without removing existing items.

Revision ID: b83f21d9c604
Revises: a7c1d94e5b20
"""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "b83f21d9c604"
down_revision = "a7c1d94e5b20"
branch_labels = None
depends_on = None

_COLUMNS = {"meal_plan_id", "planned_for", "meal_slot"}


def upgrade() -> None:
    # Some deployments already removed this constraint manually. Inspect by
    # columns so both those databases and differently named legacy keys work.
    for constraint in sa.inspect(op.get_bind()).get_unique_constraints("meal_plan_items"):
        if set(constraint["column_names"]) == _COLUMNS:
            op.drop_constraint(constraint["name"], "meal_plan_items", type_="unique")
    if "completion_receipt" not in {column["name"] for column in sa.inspect(op.get_bind()).get_columns("cooking_sessions")}:
        op.add_column("cooking_sessions", sa.Column("completion_receipt", postgresql.JSONB(), nullable=True))


def downgrade() -> None:
    duplicate = op.get_bind().execute(sa.text(
        "SELECT 1 FROM meal_plan_items GROUP BY meal_plan_id, planned_for, meal_slot "
        "HAVING count(*) > 1 LIMIT 1"
    )).first()
    if duplicate is not None:
        raise RuntimeError("Cannot restore one-dish constraint while meals contain multiple dishes; no data was deleted")
    op.create_unique_constraint(
        "meal_plan_items_meal_plan_id_planned_for_meal_slot_key",
        "meal_plan_items", ["meal_plan_id", "planned_for", "meal_slot"],
    )
    op.drop_column("cooking_sessions", "completion_receipt")
