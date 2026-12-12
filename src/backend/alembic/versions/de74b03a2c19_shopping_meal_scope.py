"""Preserve the meal scope used to generate a shopping list.

Revision ID: de74b03a2c19
Revises: c28d4e7f9021
"""

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "de74b03a2c19"
down_revision = "c28d4e7f9021"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("shopping_lists", sa.Column("plan_scope", postgresql.JSONB(), nullable=True))


def downgrade() -> None:
    if op.get_bind().execute(sa.text(
        "SELECT 1 FROM shopping_lists WHERE plan_scope IS NOT NULL LIMIT 1"
    )).first():
        raise RuntimeError("Cannot discard saved shopping scopes; no data was deleted")
    op.drop_column("shopping_lists", "plan_scope")
