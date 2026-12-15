-- PostgreSQL. Run manually before deploying email-only registration.
-- The transaction preserves the previous constraint if validation fails.
BEGIN;
SET LOCAL lock_timeout = '5s';

ALTER TABLE public.users
    DROP CONSTRAINT IF EXISTS active_user_requires_verified_contact,
    DROP CONSTRAINT IF EXISTS active_user_requires_verified_phone,
    ADD CONSTRAINT active_user_requires_verified_contact
        CHECK (
            status <> 'ACTIVE'
            OR phone_verified_at IS NOT NULL
            OR (email IS NOT NULL AND email_verified_at IS NOT NULL)
        );

COMMIT;

-- Confirm that only the verified-contact constraint remains.
SELECT conname, pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conrelid = 'public.users'::regclass
  AND conname IN (
      'active_user_requires_verified_phone',
      'active_user_requires_verified_contact'
  );
