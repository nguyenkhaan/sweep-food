"""Keep a sensory hard stop separate from the printed expiry and physical balance."""

import sqlalchemy as sa
from alembic import op

revision = "f4109c1b63de"
down_revision = "de74b03a2c19"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("inventory_batches", sa.Column("freshcheck_spoiled_at", sa.DateTime(timezone=True)))
    op.execute("""
        UPDATE inventory_batches AS b SET freshcheck_spoiled_at = spoiled.first_seen
        FROM (SELECT inventory_batch_id, min(created_at) AS first_seen
              FROM freshcheck_assessments
              WHERE outcome @> '{"blocked": true, "tier": "tier_4_spoiled"}'::jsonb
              GROUP BY inventory_batch_id) AS spoiled
        WHERE b.id = spoiled.inventory_batch_id
    """)


def downgrade() -> None:
    op.drop_column("inventory_batches", "freshcheck_spoiled_at")
