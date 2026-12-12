"""Record auditable cooking corrections.

Revision ID: c28d4e7f9021
Revises: b83f21d9c604
"""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects.postgresql import UUID

revision = "c28d4e7f9021"
down_revision = "b83f21d9c604"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "cooking_corrections",
        sa.Column("id", UUID(as_uuid=True), primary_key=True),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("CURRENT_TIMESTAMP"), nullable=False),
        sa.Column("user_id", UUID(as_uuid=True), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("cooking_session_id", UUID(as_uuid=True), sa.ForeignKey("cooking_sessions.id"), nullable=False),
        sa.Column("inventory_batch_id", UUID(as_uuid=True), sa.ForeignKey("inventory_batches.id"), nullable=False),
        sa.Column("inventory_ledger_entry_id", UUID(as_uuid=True), sa.ForeignKey("inventory_ledger_entries.id"), nullable=False, unique=True),
        sa.Column("expected_quantity", sa.Float(), nullable=False),
        sa.Column("corrected_quantity", sa.Float(), nullable=False),
        sa.Column("idempotency_key", sa.String(), nullable=False),
        sa.UniqueConstraint("user_id", "idempotency_key"),
    )
    op.create_index("ix_cooking_corrections_cooking_session_id", "cooking_corrections", ["cooking_session_id"])


def downgrade() -> None:
    # Removing the correction records would make reports misstate historical use.
    if op.get_bind().execute(sa.text("SELECT 1 FROM cooking_corrections LIMIT 1")).first():
        raise RuntimeError("Cannot remove cooking corrections while audit records exist")
    op.drop_index("ix_cooking_corrections_cooking_session_id", table_name="cooking_corrections")
    op.drop_table("cooking_corrections")
