-- =============================================================================
-- Sweep Food — dữ liệu cho đo tải K6 (Giai đoạn 1)
-- =============================================================================
-- Chạy được nhiều lần: mỗi lần chạy sẽ XÓA toàn bộ dữ liệu của tài khoản test
-- cũ rồi seed lại từ đầu. Nên chạy lại trước mỗi đợt test để dữ liệu sạch.
--
-- Yêu cầu:
--   * Database đã migrate tới head (gồm b83f21d9c604, c28d4e7f9021).
--   * Catalog (master_ingredients, recipes, recipe_ingredients) đã được import.
--   * PostgreSQL >= 13 (dùng gen_random_uuid()).
--
-- Cách chạy:
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f performance/seed/seed_loadtest.sql
--   hoặc dán toàn bộ file vào Neon SQL Editor.
--
-- Tài khoản test tạo ra (khớp với performance/scripts/lib/users.js):
--   * Số lượng      : 200
--   * Số điện thoại : +84900990001 … +84900990200
--   * Tên           : k6-loadtest-0001 … k6-loadtest-0200
--   * Mật khẩu      : LoadTest@2026
--
-- Mỗi tài khoản có:
--   * 30 lô nguyên liệu ACTIVE (kèm ledger INITIAL_STOCK). Gồm 2 lô đã hết hạn
--     (cho /inventory/waste), 4 lô sắp hết hạn, còn lại hạn dài. Số lượng lớn để
--     kịch bản nấu ăn chạy lâu không làm cạn tồn kho.
--   * 10 thông báo UNREAD, delivery_status = SENT (worker sẽ KHÔNG gửi push).
--   * 1 shopping list ACTIVE rỗng.
--
-- ⚠ CHỈ CHẠY TRÊN STAGING / NEON BRANCH DÀNH CHO TEST, KHÔNG CHẠY TRÊN PRODUCTION.
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 0. Kiểm tra điều kiện
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    IF (SELECT count(*) FROM recipes) = 0 THEN
        RAISE EXCEPTION 'Catalog chưa có recipes. Hãy import catalog trước khi seed.';
    END IF;
    IF (
        SELECT count(DISTINCT ri.master_ingredient_id)
        FROM recipe_ingredients ri
        JOIN master_ingredients mi ON mi.id = ri.master_ingredient_id
        WHERE mi.is_verified
    ) < 40 THEN
        RAISE EXCEPTION 'Cần ít nhất 40 master_ingredients (is_verified) được dùng trong recipe_ingredients.';
    END IF;
END $$;

-- -----------------------------------------------------------------------------
-- 1. Xóa dữ liệu của tài khoản test cũ (theo thứ tự khóa ngoại)
-- -----------------------------------------------------------------------------
CREATE TEMP TABLE k6_old_users ON COMMIT DROP AS
SELECT id
FROM users
WHERE phone_e164 LIKE '+8490099%'
  AND name LIKE 'k6-loadtest-%';

DO $$
DECLARE
    stmt record;
BEGIN
    -- Bảng nào chưa tồn tại trên database (to_regclass trả NULL) thì bỏ qua.
    FOR stmt IN
        SELECT * FROM (VALUES
            (1,  'cooking_corrections',           'DELETE FROM cooking_corrections WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (2,  'waste_reduction_events',        'DELETE FROM waste_reduction_events WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (3,  'freshcheck_assessments',        'DELETE FROM freshcheck_assessments WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (4,  'cooking_consumptions',          'DELETE FROM cooking_consumptions WHERE cooking_session_id IN (SELECT id FROM cooking_sessions WHERE user_id IN (SELECT id FROM k6_old_users))'),
            (5,  'notifications',                 'DELETE FROM notifications WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (6,  'inventory_ledger_entries',      'DELETE FROM inventory_ledger_entries WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (7,  'inventory_batches',             'DELETE FROM inventory_batches WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (8,  'cooking_sessions',              'DELETE FROM cooking_sessions WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (9,  'shopping_list_items',           'DELETE FROM shopping_list_items WHERE shopping_list_id IN (SELECT id FROM shopping_lists WHERE user_id IN (SELECT id FROM k6_old_users))'),
            (10, 'shopping_lists',                'DELETE FROM shopping_lists WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (11, 'shopping_mutation_receipts',    'DELETE FROM shopping_mutation_receipts WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (12, 'meal_plan_items',               'DELETE FROM meal_plan_items WHERE meal_plan_id IN (SELECT id FROM meal_plans WHERE user_id IN (SELECT id FROM k6_old_users))'),
            (13, 'meal_plans',                    'DELETE FROM meal_plans WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (14, 'recommendation_items',          'DELETE FROM recommendation_items WHERE recommendation_run_id IN (SELECT id FROM recommendation_runs WHERE user_id IN (SELECT id FROM k6_old_users))'),
            (15, 'recommendation_runs',           'DELETE FROM recommendation_runs WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (16, 'favorite_menu_items',           'DELETE FROM favorite_menu_items WHERE favorite_menu_id IN (SELECT id FROM favorite_menus WHERE user_id IN (SELECT id FROM k6_old_users))'),
            (17, 'favorite_menus',                'DELETE FROM favorite_menus WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (18, 'favorite_recipes',              'DELETE FROM favorite_recipes WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (19, 'ingredient_usage_history',      'DELETE FROM ingredient_usage_history WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (20, 'premium_interests',             'DELETE FROM premium_interests WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (21, 'user_feedback',                 'DELETE FROM user_feedback WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (22, 'user_notification_preferences', 'DELETE FROM user_notification_preferences WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (23, 'device_registrations',          'DELETE FROM device_registrations WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (24, 'auth_sessions',                 'DELETE FROM auth_sessions WHERE user_id IN (SELECT id FROM k6_old_users)'),
            (25, 'users',                         'DELETE FROM users WHERE id IN (SELECT id FROM k6_old_users)')
        ) AS t(step, table_name, sql)
        ORDER BY step
    LOOP
        IF to_regclass('public.' || stmt.table_name) IS NOT NULL THEN
            EXECUTE stmt.sql;
        END IF;
    END LOOP;
END $$;

-- -----------------------------------------------------------------------------
-- 2. Tài khoản test (ACTIVE, đã xác minh số điện thoại)
--    password_hash = Argon2id của "LoadTest@2026"
-- -----------------------------------------------------------------------------
INSERT INTO users (
    id, name, phone_e164, phone_verified_at, email, email_verified_at,
    password_hash, role, status, preferences, created_at, updated_at
)
SELECT
    gen_random_uuid(),
    'k6-loadtest-' || lpad(n::text, 4, '0'),
    '+8490099' || lpad(n::text, 4, '0'),
    now(),
    NULL,
    NULL,
    '$argon2id$v=19$m=65536,t=3,p=4$7Jl311AYS4DvnEuZgiB0sg$PdJCchGqK9CVFUl0c0TX4wFMRKcxUZ9lTnKSDwErQBk',
    'USER',
    'ACTIVE',
    '{}'::jsonb,
    now(),
    now()
FROM generate_series(1, 200) AS n;

-- -----------------------------------------------------------------------------
-- 3. Tồn kho: 30 lô / tài khoản, lấy từ 40 nguyên liệu được dùng nhiều nhất
--    trong công thức để recommendation và nấu ăn cho ra kết quả thật.
--    Mỗi tài khoản lấy một "cửa sổ" 30 nguyên liệu khác nhau (lệch theo số thứ tự).
-- -----------------------------------------------------------------------------
WITH popular AS (
    SELECT
        mi.id,
        mi.canonical_unit,
        COALESCE(mi.default_storage_mode, 'REFRIGERATED') AS storage_mode,
        row_number() OVER (ORDER BY count(*) DESC, mi.id) AS rn
    FROM master_ingredients mi
    JOIN recipe_ingredients ri ON ri.master_ingredient_id = mi.id
    WHERE mi.is_verified
    GROUP BY mi.id
),
k6_users AS (
    SELECT id, substring(name FROM 13)::int AS user_no
    FROM users
    WHERE phone_e164 LIKE '+8490099%' AND name LIKE 'k6-loadtest-%'
),
plan AS (
    SELECT
        u.id AS user_id,
        p.id AS master_ingredient_id,
        p.canonical_unit AS unit,
        p.storage_mode,
        slot,
        CASE p.canonical_unit
            WHEN 'GRAM'  THEN 3000 + (slot % 5) * 500
            WHEN 'KG'    THEN 3 + (slot % 3)
            WHEN 'ML'    THEN 3000 + (slot % 3) * 500
            WHEN 'LITER' THEN 3 + (slot % 2)
            WHEN 'PIECE' THEN 30 + (slot % 4) * 5
            WHEN 'PACK'  THEN 10
            ELSE 10
        END::float AS quantity,
        CASE
            WHEN slot IN (7, 22)          THEN now() - interval '2 days'   -- đã hết hạn
            WHEN slot IN (3, 11, 17, 26)  THEN now() + interval '1 day'    -- sắp hết hạn
            ELSE now() + ((5 + slot % 20) || ' days')::interval
        END AS expires_at
    FROM k6_users u
    CROSS JOIN generate_series(1, 30) AS slot
    JOIN popular p ON p.rn = ((u.user_no + slot - 2) % 40) + 1
),
new_batches AS (
    INSERT INTO inventory_batches (
        id, user_id, master_ingredient_id, custom_name, batch_type,
        initial_quantity, current_quantity, unit, storage_mode, status,
        purchased_at, stored_at, expires_at, expiration_source,
        source, note, created_at, updated_at
    )
    SELECT
        gen_random_uuid(), user_id, master_ingredient_id, NULL, 'RAW_INGREDIENT',
        quantity, quantity, unit, storage_mode, 'ACTIVE',
        now() - interval '1 day', now() - interval '1 day', expires_at, 'ESTIMATED',
        'MANUAL', 'k6-loadtest seed', now(), now()
    FROM plan
    RETURNING id, user_id, current_quantity, unit
)
INSERT INTO inventory_ledger_entries (
    id, user_id, inventory_batch_id, event_type,
    quantity_before, quantity_delta, quantity_after, unit,
    idempotency_key, reason, created_at
)
SELECT
    gen_random_uuid(), user_id, id, 'INITIAL_STOCK',
    0, current_quantity, current_quantity, unit,
    'k6-seed-' || id::text, 'k6-loadtest seed', now()
FROM new_batches;

-- -----------------------------------------------------------------------------
-- 4. Thông báo: 10 / tài khoản, UNREAD, đã "gửi" (SENT) để worker không push lại
-- -----------------------------------------------------------------------------
INSERT INTO notifications (
    id, user_id, inventory_batch_id, type, title, body, payload,
    deduplication_key, status, delivery_status, scheduled_at, sent_at,
    retry_count, created_at, updated_at
)
SELECT
    gen_random_uuid(),
    u.id,
    NULL,
    (ARRAY['EXPIRING_SOON', 'EXPIRES_TODAY', 'EXPIRED', 'LEFTOVER_REMINDER'])[1 + k % 4]::notification_type,
    'k6 thông báo #' || k,
    'Thông báo seed cho đo tải K6.',
    '{}'::jsonb,
    'k6-loadtest:' || u.id::text || ':' || k,
    'UNREAD',
    'SENT',
    now() - (k || ' hours')::interval,
    now() - (k || ' hours')::interval,
    0,
    now() - (k || ' hours')::interval,
    now() - (k || ' hours')::interval
FROM users u
CROSS JOIN generate_series(1, 10) AS k
WHERE u.phone_e164 LIKE '+8490099%' AND u.name LIKE 'k6-loadtest-%';

-- -----------------------------------------------------------------------------
-- 5. Shopping list ACTIVE rỗng cho mỗi tài khoản
-- -----------------------------------------------------------------------------
INSERT INTO shopping_lists (id, user_id, meal_plan_id, status, generated_at, created_at, updated_at)
SELECT gen_random_uuid(), u.id, NULL, 'ACTIVE', NULL, now(), now()
FROM users u
WHERE u.phone_e164 LIKE '+8490099%' AND u.name LIKE 'k6-loadtest-%';

-- -----------------------------------------------------------------------------
-- 6. Kiểm tra kết quả
-- -----------------------------------------------------------------------------
SELECT 'users' AS item, count(*) AS total
FROM users WHERE phone_e164 LIKE '+8490099%' AND name LIKE 'k6-loadtest-%'
UNION ALL
SELECT 'inventory_batches', count(*)
FROM inventory_batches b JOIN users u ON u.id = b.user_id
WHERE u.phone_e164 LIKE '+8490099%' AND u.name LIKE 'k6-loadtest-%'
UNION ALL
SELECT 'inventory_ledger_entries', count(*)
FROM inventory_ledger_entries l JOIN users u ON u.id = l.user_id
WHERE u.phone_e164 LIKE '+8490099%' AND u.name LIKE 'k6-loadtest-%'
UNION ALL
SELECT 'notifications', count(*)
FROM notifications n JOIN users u ON u.id = n.user_id
WHERE u.phone_e164 LIKE '+8490099%' AND u.name LIKE 'k6-loadtest-%'
UNION ALL
SELECT 'shopping_lists', count(*)
FROM shopping_lists s JOIN users u ON u.id = s.user_id
WHERE u.phone_e164 LIKE '+8490099%' AND u.name LIKE 'k6-loadtest-%';
-- Kỳ vọng: users 200 · inventory_batches 6000 · ledger 6000 · notifications 2000 · shopping_lists 200

COMMIT;
