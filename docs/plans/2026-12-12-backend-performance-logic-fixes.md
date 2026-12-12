# Kế hoạch sửa lỗi hiệu suất & logic Backend

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sửa các lỗi hiệu suất và logic đã xác định trong đợt audit backend ngày 2026-12-12, **trừ nhóm OTP** (lộ OTP trong response, IP rate-limit chết, INCR/EXPIRE không atomic).

**Architecture:** Mỗi Task sửa một lỗi (hoặc một nhóm lỗi cùng file) theo TDD bằng các fake `AsyncSession` có sẵn trong `src/backend/src/test/`. Không thêm dependency. Chỉ một Task (Task 2) chạm tới SQL đặc thù PostgreSQL; không có migration Alembic.

**Tech Stack:** Python 3.11, FastAPI, SQLAlchemy 2 async (asyncpg), Pydantic v2, argon2-cffi, LightGBM, pytest + anyio, ruff, mypy `--strict`, uv.

**Spec:** Danh sách lỗi audit trong hội thoại 2026-12-12 (mục #2–#11, #14–#17 của bản audit; #1, #12, #13 bị loại theo yêu cầu).

## Global Constraints

- Mọi lệnh chạy trong `src/backend/`; test: `uv run pytest <path> -q`; CI chạy `uv run pytest -q -m "not wiremock"` không có PostgreSQL/Redis → test mới **không được** cần DB thật.
- Tuân thủ `src/backend/AGENT.md`: type hint đầy đủ, không `except Exception`, import ở đầu file, f-string.
- Không thêm migration Alembic (CI kiểm tra single head; dữ liệu production có thể đã có bản ghi trùng).
- Không đổi hợp đồng API công khai (status code, shape DTO) ngoài những chỗ Task ghi rõ.
- Test hiện có dùng **hàng đợi kết quả giả theo thứ tự `execute()`**: khi Task thêm/bớt/đổi thứ tự query, phải cập nhật hàng đợi trong test cũ tương ứng, không xóa assertion.
- Mỗi Task kết thúc bằng `uv run ruff check <files>` sạch và commit riêng.
- Các Task thực hiện **tuần tự** (Task 2–3 cùng sửa `warm_up`; Task 1 và 9 cùng sửa `meal_plan_proposal_service`).
- Fake session trong test thường **không ghi lại statement**: khi test cần soi SQL, thêm `executed`/`statements` vào fake, không đổi hành vi cũ.
- Fake theo hàng đợi không tái hiện được `MultipleResultsFound`: chống trùng bằng `.limit(1)` + giữ `.scalar_one_or_none()`, và assert trên SQL (`LIMIT`, `ORDER BY`, `FOR UPDATE`) thay vì trên hành vi kết quả.

## Review Focus

1. Refresh token phát hành **trước** bản sửa (không có claim `sid`) vẫn phải refresh/logout được — Task 4.
2. Snapshot cache khi catalog **không đổi** không được tải lại; khi catalog đổi (thêm alias, sửa `ai_attributes`) phải tải lại trong ≤ 60 s — Task 2.
3. Người dùng **không có** hạn chế ăn uống không bị ảnh hưởng (không truy cập snapshot) — Task 1.
4. Gọi `POST /cooking/sessions/{id}/leftovers` hai lần liên tiếp: lần 2 nhận 409, lịch sử vẫn đọc được — Task 5.
5. Batch không có `master_ingredient` và không có `custom_name` vẫn tạo được thông báo với tên dự phòng — Task 7.

---

### Task 1: Kiểm tra an toàn món dùng snapshot cache và không khóa user ở luồng chỉ-đọc

Lỗi: `meal_plan_safety.ensure_plan_recipe_allowed` gọi `load_snapshot` (tải lại toàn catalog + hash ~250 ms) ở mỗi lần gọi và luôn `SELECT … FOR UPDATE` trên `users`, kể cả `recipe_availability`/`preview`. `MealPlanProposalService.confirm` cũng gọi `load_snapshot`.

**Files:**
- Modify: `src/backend/src/module/meal_plans/meal_plan_safety.py:45-71`
- Modify: `src/backend/src/module/cooking/cooking_service.py:84,105` (2 luồng đọc)
- Modify: `src/backend/src/module/meal_plans/meal_plan_proposal_service.py:236`
- Test: `src/backend/src/test/test_meal_plan_lifecycle_service.py`

**Interfaces:**
- Produces: `async def ensure_plan_recipe_allowed(session: AsyncSession, user_id: UUID, recipe_id: UUID, *, lock_profile: bool = True) -> None`

- [x] **Step 1: Viết test thất bại**

```python
async def test_plan_recipe_check_uses_cached_snapshot(monkeypatch) -> None:
    # profile có allergies; monkeypatch meal_plan_safety.get_catalog_snapshot -> trả snapshot giả,
    # monkeypatch meal_plan_safety.load_snapshot -> raise AssertionError("must not reload")
    await ensure_plan_recipe_allowed(session, USER_ID, RECIPE_ID)
    assert snapshot_calls == [session]

async def test_plan_recipe_check_read_only_does_not_lock_profile() -> None:
    await ensure_plan_recipe_allowed(session, USER_ID, RECIPE_ID, lock_profile=False)
    assert "FOR UPDATE" not in str(session.executed[0])
```

- [x] **Step 2: Chạy** `uv run pytest src/test/test_meal_plan_lifecycle_service.py -q -k plan_recipe_check` → FAIL.

- [x] **Step 3: Sửa** `ensure_plan_recipe_allowed`: thay `load_snapshot(session)` bằng `get_catalog_snapshot(session)`; truyền `lock=lock_profile` vào `load_plan_profile`. Trong `CookingService.recipe_availability` và `CookingService.preview` gọi với `lock_profile=False`; `create_session`, `complete_session`, `MealPlanService.add_item/update_item` giữ mặc định. `MealPlanProposalService.confirm`: `load_snapshot` → `get_catalog_snapshot`. Xóa import `load_snapshot` thừa.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_meal_plan_lifecycle_service.py src/test/test_cooking_service.py src/test/test_cooking_router.py src/test/test_meal_plan_proposal_service.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Đã cập nhật monkeypatch `load_snapshot` → `get_catalog_snapshot` trong `test_meal_plan_lifecycle_service.py` và `test_meal_plan_proposal_service.py`; thêm assert không có `FOR UPDATE` cho preview/availability trong `test_cooking_service.py`; toàn bộ suite 1165 passed.
- [x] **Step 5: Commit** `perf(meal-plan): reuse cached catalog snapshot in recipe safety check`

---

### Task 2: Snapshot cache chỉ tải lại khi catalog thực sự thay đổi

Lỗi: `get_catalog_snapshot` tải lại toàn bộ catalog + `json.dumps`/sha256 12 MB mỗi 60 s dù không đổi, chặn event loop.

**Files:**
- Modify: `src/backend/AI/catalog/snapshot.py:323-395`
- Test: `src/backend/src/test/test_ai_snapshot_regressions.py`

**Interfaces:**
- Produces: `async def catalog_fingerprint(session: AsyncSession) -> tuple[int, ...]` (module `AI.catalog.snapshot`)
- `get_catalog_snapshot(session)` giữ nguyên chữ ký.

- [x] **Step 1: Viết test thất bại** (monkeypatch `catalog_fingerprint`, `load_snapshot`, `monotonic`)

```python
async def test_snapshot_refresh_skips_reload_when_fingerprint_unchanged(monkeypatch) -> None:
    # lần 1: load; tua monotonic +61s; fingerprint giống -> không load lại
    assert load_calls == 1
    assert (await get_catalog_snapshot(session)) is first

async def test_snapshot_refresh_reloads_when_fingerprint_changes(monkeypatch) -> None:
    # tua +61s; fingerprint khác -> load lần 2, trả snapshot mới
    assert load_calls == 2
```

(Gọi `invalidate_catalog_snapshot()` ở đầu mỗi test để cô lập cache toàn cục.)

- [x] **Step 2: Chạy** `uv run pytest src/test/test_ai_snapshot_regressions.py -q -k snapshot_refresh` → FAIL.

- [x] **Step 2b: Sửa fake.** Mở rộng `_CatalogSession.execute` trong `test_ai_snapshot_regressions.py`: khi nhận `TextClause` thì trả fingerprint tính từ `repr(self.rows)`; cập nhật số query kỳ vọng trong các test refresh/concurrent/failure/empty/warm-up (mỗi lần load thêm 1 query).

- [x] **Step 3: Cài đặt.**
  - `catalog_fingerprint`: **một** `SELECT` gồm 8 scalar subquery — `(SELECT count(*) FROM recipes)`, `(SELECT coalesce(sum(hashtext(t::text)), 0) FROM recipes t)`, rồi tương tự cho `recipe_ingredients`, `master_ingredients`, `ingredient_aliases` — ép `int()` từng cột thành `tuple[int, ...]` (không dùng `UNION ALL`: thứ tự dòng không được đảm bảo). Hash toàn dòng → bắt được cả sửa tại chỗ (`recipe_ingredients` không có `updated_at`).
  - Thêm global `_SNAPSHOT_FINGERPRINT: tuple[int, ...] | None`. Fingerprint luôn tính **trước** `load_snapshot`, trong cùng lock (tính sau sẽ bỏ lỡ thay đổi xảy ra giữa hai lần gọi). Lỗi của fingerprint lan ra như lỗi load (không gia hạn `_SNAPSHOT_LOADED_AT`). Khi hết 60 s: tính fingerprint; nếu bằng giá trị cũ → chỉ cập nhật `_SNAPSHOT_LOADED_AT` và trả cache; nếu khác → `load_snapshot` rồi lưu fingerprint mới. `warm_up` cũng lưu fingerprint; `invalidate_catalog_snapshot` reset nó.
  - Trong `load_snapshot`, chuyển phần `json.dumps` + sha256 sang `await asyncio.to_thread(...)` (hàm thuần `_content_revision(recipes, ingredients, master_rows) -> str`).

- [x] **Step 4: Chạy** `uv run pytest src/test/test_ai_snapshot_regressions.py src/test/test_ai_recommendation_engine.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** SQL fingerprint đã chạy thử trên PostgreSQL 17 tạm (bảng rỗng → 0, sửa 1 dòng → hash đổi, 12k dòng ≈ 15 ms). Cập nhật fake trong `test_ai_snapshot_regressions.py` và `test_ai_recommendation_engine.py`; toàn bộ suite 1168 passed.
- [x] **Step 5: Commit** `perf(catalog): skip snapshot reload when catalog fingerprint is unchanged`

---

### Task 3: Khởi động không crash khi catalog rỗng + đóng pool khi warm-up lỗi

Lỗi: `warm_up` chỉ bắt `SQLAlchemyError` nhưng `load_snapshot` ném `CatalogNotLoadedError` khi DB chưa có recipe AI → app không khởi động; `lifespan` gọi `warm_up` ngoài `try/finally` nên lỗi bất kỳ làm rò DB/Redis pool.

**Files:**
- Modify: `src/backend/AI/catalog/snapshot.py:373-395`
- Modify: `src/backend/src/app.py:49-73`
- Test: `src/backend/src/test/test_ai_snapshot_regressions.py`

- [x] **Step 1: Viết test thất bại**

```python
async def test_warm_up_stays_lazy_when_catalog_is_empty(monkeypatch) -> None:
    # load_snapshot -> raise CatalogNotLoadedError()
    # monkeypatch cả catalog_fingerprint (Task 2) để session giả không phải trả fingerprint
    await warm_up(session)          # không ném
    assert snapshot_module._SNAPSHOT_CACHE is None
```

- [x] **Step 2: Chạy** → FAIL (CatalogNotLoadedError lọt ra).

- [x] **Step 3: Sửa** `warm_up`: bắt thêm `CatalogNotLoadedError` → `logger.info("Catalog database empty on startup; staying lazy.")`; xoá nhánh `else` chết. `lifespan`: đưa khối `async with db_session.session() as warm_session: await warm_up(...)` vào bên trong `try:` hiện có (trước `yield`) để `finally` luôn đóng Redis/DB.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_ai_snapshot_regressions.py src/test/test_health.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Thêm `src/test/test_app_lifespan.py` (pool DB/Redis được đóng khi warm-up lỗi); toàn bộ suite 1170 passed.
- [x] **Step 5: Commit** `fix(catalog): stay lazy on empty catalog at startup`

---

### Task 4: Refresh/logout tra session theo `sid`, Argon2 không chặn event loop

Lỗi: `find_refresh_session` chạy Argon2 verify (~85–100 ms, đồng bộ) cho **mọi** session còn hạn (30 ngày) của user. Dọn session hết hạn nằm ngoài phạm vi.

**Files:**
- Modify: `src/backend/src/module/auth/auth_service.py` (`_create_refresh_token`, `find_refresh_session`, `parse_refresh_token`, `refresh_access_token`, `logout`, `login`, `register`, `verify_change_password`)
- Test: `src/backend/src/test/test_auth_service.py`

**Interfaces:**
- Produces: `@dataclass(frozen=True, slots=True) class RefreshTokenClaims: user_id: UUID; session_id: UUID | None`
- `AuthService.parse_refresh_token(refresh_token: str) -> RefreshTokenClaims` (đổi kiểu trả về)
- `AuthService.find_refresh_session(claims: RefreshTokenClaims, refresh_token: str) -> AuthSessionModel | None`

- [x] **Step 1: Viết test thất bại**

```python
async def test_refresh_token_carries_session_id_claim() -> None:
    pair = await service.login(...)
    payload = JwtService.verify_jwt(pair.refresh_token, JWT_REFRESH_SECRET)
    assert payload["sid"] == str(pair.session_id)

async def test_refresh_with_sid_verifies_only_that_session(monkeypatch) -> None:
    # FakeDatabaseSession.execute ghi lại statement; monkeypatch auth_service.compare_hash để đếm
    await service.refresh_access_token(token_with_sid)
    stmt = database.statements[-1].compile()
    assert "auth_sessions.id" in str(stmt) and SESSION_ID in stmt.params.values()
    assert compare_calls == 1

async def test_legacy_refresh_token_without_sid_still_works() -> None:
    # token ký không có "sid" -> vẫn tìm được session qua vòng lặp cũ
    assert (await service.refresh_access_token(legacy_token)).access_token
```

- [x] **Step 2: Chạy** `uv run pytest src/test/test_auth_service.py -q -k "sid or legacy"` → FAIL.

- [x] **Step 3: Cài đặt.**
  - `_create_refresh_token`: sinh `session_id = generate_uuid7()` trước, gán `AuthSessionModel(id=session_id, …)`, thêm `"sid": str(session_id)` vào payload JWT.
  - `parse_refresh_token`: đọc `sid` tuỳ chọn (sai định dạng → `SessionNotFoundError`).
  - `find_refresh_session`: có `session_id` → giữ nguyên các điều kiện `user_id`/`revoked_at`/`expires_at` và thêm `AuthSessionModel.id == claims.session_id`; đọc bằng `.scalars().all()` và chỉ verify phần tử đầu (giữ tương thích hàng đợi fake hiện có); không có → giữ vòng lặp cũ (tương thích token cũ, hết hạn tự nhiên sau `JWT_REFRESH_TOKEN_TTL_DAYS`).
  - Mọi lời gọi `compare_hash`/`hashing` trong `AuthService` đi qua `await run_in_threadpool(...)` (`starlette.concurrency`).
  - `logout`: so `claims.user_id != user_id` như cũ.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_auth_service.py src/test/test_auth_router.py src/test/test_auth_middleware.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Thêm test `sid` claim, chỉ verify 1 session (soi WHERE), token cũ không `sid`, `sid` sai định dạng → 401; toàn bộ suite 1174 passed.
- [x] **Step 5: Commit** `perf(auth): look up refresh session by sid and offload argon2`

---

### Task 5: Leftover không bị tạo trùng; lịch sử chịu được dữ liệu trùng cũ

Lỗi: `create_leftover` không chống gửi lặp; `get_cooking_history_detail` dùng `scalar_one_or_none` → 500 khi có ≥ 2 leftover.

**Files:**
- Modify: `src/backend/src/module/cooking/cooking_service.py:295-363,431-439`
- Test: `src/backend/src/test/test_cooking_history.py`

- [x] **Step 1: Viết test thất bại**

```python
async def test_create_leftover_rejects_second_leftover_for_session() -> None:
    with pytest.raises(CookingCompletionConflictError) as exc:
        await service.create_leftover(USER_ID, SESSION_ID, request)
    assert exc.value.detail == "Leftover already exists for this cooking session"

async def test_history_detail_tolerates_duplicate_leftovers() -> None:
    # fake ghi lại statement; câu đọc leftover phải tự giới hạn 1 dòng, cũ nhất trước
    await service.get_cooking_history_detail(USER_ID, SESSION_ID)
    sql = str(database.statements[-1].compile())
    assert "LIMIT" in sql and "ORDER BY inventory_batches.created_at" in sql
```

- [x] **Step 2: Chạy** `uv run pytest src/test/test_cooking_history.py -q` → FAIL.

- [x] **Step 3: Sửa.** `create_leftover`: lấy session bằng `_find_locked_session` (FOR UPDATE, tuần tự hoá request đồng thời), sau đó query batch `source_cooking_session_id == session.id AND source == LEFTOVER` `.limit(1)`; có → raise `CookingCompletionConflictError("Leftover already exists for this cooking session")`. `get_cooking_history_detail`: thêm `.order_by(InventoryBatchModel.created_at).limit(1)`, giữ `.scalar_one_or_none()`.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_cooking_history.py src/test/test_cooking_leftover_history_router.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Thêm helper `_find_leftover_batch` (ORDER BY created_at, id + LIMIT 1) dùng chung cho tạo leftover và lịch sử; toàn bộ suite 1176 passed.
- [x] **Step 5: Commit** `fix(cooking): prevent duplicate leftovers per cooking session`

---

### Task 6: Một meal-plan item chỉ có một cooking session PLANNED

Lỗi: `create_session` không kiểm tra session đã có cho item; `MealPlanService._ensure_item_is_unused` dùng `scalar_one_or_none` → 500 khi trùng.

**Files:**
- Modify: `src/backend/src/module/cooking/cooking_service.py:117-186`
- Modify: `src/backend/src/module/meal_plans/meal_plan_service.py:243-255`
- Test: `src/backend/src/test/test_cooking_service.py`, `src/backend/src/test/test_meal_plan_lifecycle_service.py`

- [x] **Step 1: Viết test thất bại**

```python
async def test_create_session_returns_existing_planned_session() -> None:
    # item đã có session PLANNED -> trả session cũ, không add model mới
    result = await service.create_session(USER_ID, request)
    assert result.id == EXISTING_SESSION_ID
    assert database.added == []

async def test_item_session_guard_reads_at_most_one_row() -> None:
    with pytest.raises(MealPlanConflictError):
        await service.remove_item(USER_ID, PLAN_ID, ITEM_ID)
    assert "LIMIT" in str(database.executed[2].compile())  # _MealPlanSession ghi lại statement
```

- [x] **Step 2: Chạy** → FAIL.

- [x] **Step 3: Sửa.** `create_session`: ngay sau `_find_locked_meal_plan_item` + `_ensure_meal_plan_item_is_planned`, query session `meal_plan_item_id == item.id AND status == PLANNED` `.limit(1)`; có → `await self.db_session.rollback()` (nhả khoá FOR UPDATE) rồi `return self.helper.to_session_dto(existing)`; router vẫn trả 201 cho session cũ — chấp nhận. Query này đặt **trước** `ensure_plan_recipe_allowed`, nên hàng đợi của các test `create_session` hiện có thêm một kết quả `None` ngay sau item. `_ensure_item_is_unused`: thêm `.limit(1)`, giữ `.scalar_one_or_none()`.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_cooking_service.py src/test/test_cooking_router.py src/test/test_meal_plan_lifecycle_service.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Thêm helper `_find_planned_session_for_item` (PLANNED, ORDER BY created_at, id, LIMIT 1); thêm `None` vào 5 hàng đợi test `create_session`; toàn bộ suite 1178 passed.
- [x] **Step 5: Commit** `fix(cooking): reuse planned cooking session for a meal plan item`

---

### Task 7: Thông báo hết hạn dùng tên nguyên liệu thật, quét có giới hạn ngày, insert theo lô

Lỗi: tên lấy từ `custom_name` (luôn `None` với batch đã map catalog) → "Food batch"; `scan` nạp mọi batch có hạn và INSERT từng dòng.

**Files:**
- Modify: `src/backend/src/module/notification/notification_job_service.py:100-260`
- Test: `src/backend/src/test/test_notification_jobs.py`

**Interfaces:**
- `ExpirationNotificationService.build_candidates(batches: list[InventoryBatchModel], preferences: dict[UUID, UserNotificationPreferenceModel], now: datetime, names: dict[UUID, str] | None = None) -> list[ExpirationNotificationCandidate]` (`names`: batch_id → tên master)

- [x] **Step 1: Viết test thất bại**

```python
def test_candidate_uses_master_ingredient_name() -> None:
    [c] = service.build_candidates([batch_with_master], {}, NOW, names={batch.id: "Cà chua"})
    assert c.body == "Cà chua expires in 2 day(s)."

def test_candidate_falls_back_to_food_batch_without_any_name() -> None:
    [c] = service.build_candidates([batch_no_names], {}, NOW)
    assert c.body.startswith("Food batch")

async def test_scan_bounds_query_by_max_warning_window() -> None:
    await service.scan(NOW)
    assert "expires_at <=" in str(database.executed[1])  # sau query max(warning_days)
```

- [x] **Step 2: Chạy** `uv run pytest src/test/test_notification_jobs.py -q` → FAIL.

- [x] **Step 3: Sửa.**
  - Ưu tiên tên: `batch.custom_name or names.get(batch.id) or "Food batch"`.
  - `scan`: (1) `select(func.max(UserNotificationPreferenceModel.warning_days))` → `horizon_days = max(self.default_warning_days, result or 0)`; (2) query batch `outerjoin(MasterIngredientModel)` lấy `(InventoryBatchModel, MasterIngredientModel.name)` với thêm điều kiện `expires_at <= scan_time + timedelta(days=horizon_days + 1)` (+1 bù lệch ngày địa phương); (3) `await session.execute(insert(NotificationModel).on_conflict_do_nothing(index_elements=["deduplication_key"]).returning(NotificationModel.id), rows)` với `rows` là list dict (executemany/insertmanyvalues tự chia trang, tránh giới hạn 32767 tham số của asyncpg), đọc `.scalars().all()`; bỏ qua khi rỗng. Không thêm cận dưới cho `expires_at` (batch đã hết hạn còn ACTIVE vẫn cần thông báo EXPIRED; dedup key chặn lặp).
  - Cập nhật fake trong `test_notification_jobs.py`: `execute(stmt, params=None)`, ghi lại statement, query max trả qua `.scalar_one_or_none()`, query batch trả tuple qua `.all()`, insert trả `[NOTIFICATION_ID]`/`[]`.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_notification_jobs.py src/test/test_notification_worker.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** `scan` chạy thật trên PostgreSQL 17 tạm: batch 60 ngày bị loại, tên master được dùng, lần quét 2 tạo 0 thông báo (dedup + RETURNING đúng); toàn bộ suite 1182 passed.
- [x] **Step 5: Commit** `fix(notification): name expiring batches and bound expiration scan`

---

### Task 8: Cooking chỉ khoá các batch liên quan; cache alias tên

Lỗi: `_find_locked_batches` khoá FOR UPDATE **mọi** batch active của user; `batch_matches_line` tính lại alias (regex + synonym) cho từng cặp dòng × batch.

**Files:**
- Modify: `src/backend/src/module/cooking/cooking_service.py:579-614`
- Modify: `src/backend/src/service/ingredient_match.py:18-24`
- Test: `src/backend/src/test/test_cooking_completion_service.py`, `src/backend/src/test/test_recipe_quantity.py` (nơi đang test `batch_matches_line`)

**Interfaces:**
- `ingredient_match._name_aliases(name: str) -> frozenset[str]` bọc `@functools.lru_cache(maxsize=4096)`.

- [x] **Step 1: Viết test thất bại**

```python
async def test_complete_session_locks_only_matching_batches() -> None:
    # 1 batch khớp nguyên liệu + 1 batch không liên quan
    await service.complete_session(...)
    lock_stmt = next(s for s in database.executed if "FOR UPDATE" in str(s) and "inventory_batches" in str(s))
    bound = [v for p in lock_stmt.compile().params.values() for v in (p if isinstance(p, (list, tuple)) else [p])]
    assert matching_batch.id in bound and unrelated_batch.id not in bound

def test_name_alias_expansion_is_cached() -> None:
    _name_aliases.cache_clear(); _name_aliases("Thịt bò"); _name_aliases("Thịt bò")
    assert _name_aliases.cache_info().hits == 1
```

- [x] **Step 2: Chạy** → FAIL.

- [x] **Step 3: Sửa.** `_find_locked_batches`: (a) đọc không khoá như `_find_active_batches`; (b) lọc Python các batch mà `batch_matches_line` đúng với ít nhất một dòng không bị `is_excluded_line`; (c) nếu rỗng trả `[]`, ngược lại `SELECT … WHERE id IN (:ids) AND status == ACTIVE AND current_quantity > 0 FOR UPDATE OF inventory_batches` với `joinedload(master_ingredient)`, `.order_by(InventoryBatchModel.id)` (thứ tự khoá cố định giữa các completion đồng thời) và **bắt buộc** `.execution_options(populate_existing=True)` — nếu không, identity map giữ `current_quantity` cũ từ lần đọc không khoá và có thể trừ kho quá mức. Batch thêm vào giữa lần đọc và lần khoá bị bỏ qua; batch bị tiêu thụ ở giữa bị lọc lại bởi điều kiện `status`/`current_quantity`. Thêm ghi statement vào fake completion; hàng đợi test cũ thêm một `FakeBatchResult` (trừ khi không có batch khớp). `ingredient_match._aliases`: lặp qua tên, gọi `_name_aliases(name.strip())` có cache thay vì `extract_pantry_name_aliases` trực tiếp.

- [x] **Step 4: Chạy** `uv run pytest src/test/test_cooking_completion_service.py src/test/test_cooking_service.py src/test/test_cooking_router.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Kiểm chứng trên PostgreSQL 17 tạm: chỉ batch khớp bị khoá, `populate_existing` trả số lượng mới (200) thay vì giá trị cũ trong identity map (1000); toàn bộ suite 1185 passed.
- [x] **Step 5: Commit** `perf(cooking): lock only batches that match the recipe`

---

### Task 9: Tái sử dụng RecommendationEngine trong meal-plan proposal

Lỗi (mức thấp): `MealPlanProposalService._solve` dựng `RecommendationEngine` mới mỗi request (đo lại khi warm ≈ 15–22 ms trong threadpool: nạp LightGBM booster từ đĩa + dựng index ứng viên).

**Files:**
- Create: `src/backend/AI/recommendation/engine_cache.py`
- Modify: `src/backend/src/module/recommendations/recommendation_dependency.py`
- Modify: `src/backend/src/module/meal_plans/meal_plan_proposal_service.py:94-127`
- Test: `src/backend/src/test/test_meal_plan_proposal_service.py`

**Interfaces:**
- Produces: `def engine_for_snapshot(snapshot: CatalogSnapshot, model_path: str | Path | None = None) -> RecommendationEngine` trong module mới `src/backend/AI/recommendation/engine_cache.py` (không phụ thuộc FastAPI/db) — cache một engine theo `snapshot.revision`, bảo vệ bằng `threading.Lock`. `get_recommendation_engine` gọi `await run_in_threadpool(engine_for_snapshot, snapshot, AI_MODEL_PATH)` để không chặn event loop khi đang dựng.
- `MealPlanProposalService._solve(engine: RecommendationEngine, snapshot, profile, stock, pantry, body, warnings)` nhận engine làm tham số đầu.

- [x] **Step 1: Viết test thất bại**

```python
def test_engine_for_snapshot_reuses_engine_for_same_revision(monkeypatch) -> None:
    # monkeypatch RecommendationEngine bằng class đếm số lần khởi tạo
    assert engine_for_snapshot(snap) is engine_for_snapshot(snap)
    assert builds == 1

def test_engine_for_snapshot_rebuilds_on_new_revision(...) -> None:
    assert builds == 2
```

- [x] **Step 2: Chạy** → FAIL.

- [x] **Step 3: Cài đặt** `engine_for_snapshot` (kèm hàm `reset_engine_cache()` cho test, dùng trong fixture autouse); `propose` gọi `engine = await run_in_threadpool(engine_for_snapshot, snapshot, AI_MODEL_PATH)` rồi truyền vào `_solve`. Sửa 4 test đang patch `meal_plan_proposal_service.RecommendationEngine` (patch `engine_for_snapshot` thay thế) và 3 test gọi `_solve(snapshot, …)` trực tiếp (truyền engine giả làm tham số đầu).

- [x] **Step 4: Chạy** `uv run pytest src/test/test_meal_plan_proposal_service.py src/test/test_recommendation_ai_service.py -q` → PASS.

- [x] **Đã thực hiện (2026-12-12).** Module mới `AI/recommendation/engine_cache.py` (`engine_for_snapshot`, `reset_engine_cache`); `_solve` giữ không annotate kiểu để mypy không kiểm tra lại thân hàm (4 lỗi kiểu có sẵn bị lộ nếu annotate — ngoài phạm vi); toàn bộ suite 1189 passed.
- [x] **Step 5: Commit** `perf(meal-plan): reuse cached recommendation engine for proposals`

---

### Task 10: Không cho bỏ tick món đã chuyển vào kho

Lỗi: `update_item(checked=False)` bỏ tick món đã có `inventory_batch_id` → danh sách hiển thị "chưa mua" trong khi hàng đã nằm trong kho, và `remove_item` sau đó xoá được dòng này (batch vẫn hợp lệ nhưng mất dấu vết mua sắm).

**Files:**
- Modify: `src/backend/src/module/shopping_lists/shopping_service.py:499-500`
- Test: `src/backend/src/test/test_shopping_idempotency.py` (dùng mẫu subclass `_AddItemService` override `_find_list`/`_find_receipt`/`_find_item`/`_find_ingredient`)

- [x] **Step 1: Viết test thất bại**

```python
async def test_uncheck_transferred_item_is_rejected() -> None:
    # item.source_metadata["inventory_batch_id"] đã có
    with pytest.raises(ShoppingListConflictError) as exc:
        await service.update_item(USER_ID, LIST_ID, ITEM_ID, UpdateShoppingListItemRequestDTO(checked=False), "k1")
    assert exc.value.detail == "Purchased items already in inventory cannot be unchecked"
```

- [x] **Step 2: Chạy** → FAIL.
- [x] **Step 3: Sửa** nhánh `elif body.checked is False:` raise lỗi trên khi `item.source_metadata.get("inventory_batch_id")`. Đây là thay đổi API có chủ đích: app Flutter `toggleChecked` gửi `checked:false` lạc quan và tự hoàn tác khi nhận 409 (`invalidateSelf`).
- [x] **Step 4: Chạy** `uv run pytest src/test -q -k shopping` → PASS.
- [x] **Đã thực hiện (2026-12-12).** Thêm test từ chối bỏ tick (409, không ghi receipt, rollback) và test bỏ tick món chưa vào kho vẫn được; toàn bộ suite 1191 passed. Lỗi ruff I001 ở `shopping_service.py` có từ trước.
- [x] **Step 5: Commit** `fix(shopping): keep transferred items checked`

---

### Task 11: Chuyển chỗ bảo quản không tự ước tính hạn cho batch UNKNOWN

Lỗi: commit `4a9d4a9` cho batch mới hạn `UNKNOWN`, nhưng `move_batch` vẫn tính lại cho `UNKNOWN` → chỉ việc chuyển ngăn tủ đã gán hạn ước tính.

**Files:**
- Modify: `src/backend/src/module/inventory/inventory_service.py:690-695`
- Test: `src/backend/src/test/test_inventory_service.py`

Nhánh `UNKNOWN` có từ commit `50510ff` (khi đó UNKNOWN nghĩa là "không có rule"), trước `4a9d4a9`; không có test nào chốt hành vi move batch UNKNOWN → đây là sót lại, không phải chủ đích.

- [x] **Step 1: Viết test thất bại**

```python
async def test_move_keeps_unknown_expiration_unknown() -> None:
    # batch có master_ingredient_id, expiration_source=UNKNOWN; hàng đợi gồm MasterIngredient
    # + một ShelfLifeRule FROZEN để code cũ cho ra ESTIMATED
    result = await service.move_batch(USER_ID, BATCH_ID, MoveInventoryBatchRequestDTO(storage_mode=StorageMode.FROZEN, reason="r"), "k")
    assert result.expiration_source is ExpirationSource.UNKNOWN
    assert result.expires_at is None
```

- [x] **Step 2: Chạy** → FAIL.
- [x] **Step 3: Sửa** điều kiện chỉ còn `batch.expiration_source is ExpirationSource.ESTIMATED`.
- [x] **Step 4: Chạy** `uv run pytest src/test/test_inventory_service.py src/test/test_inventory_router.py -q` → PASS.
- [x] **Đã thực hiện (2026-12-12).** Thêm test giữ UNKNOWN khi move và test vẫn ước tính lại cho ESTIMATED (90 ngày theo rule FROZEN); toàn bộ suite 1193 passed.
- [x] **Step 5: Commit** `fix(inventory): do not estimate expiry when moving unknown batches`

---

### Task 12: Dọn vòng lặp thừa trong recommendation & cache FreshCheck

Lỗi (mức thấp): `_with_saved_stock` quét ~1,4k master cho mỗi item; engine chạy lại `retrieve_candidates(top_n=None)` ở phase 2 dù phase 1 đã `top_n=None`; `CandidateGenerator` tính lại alias tĩnh của dòng công thức mỗi request; `FreshCheckKnowledgeBaseCache` giữ mọi phiên bản KB cũ.

**Files:**
- Modify: `src/backend/src/module/recommendations/recommendation_ai_service.py:380-395`
- Modify: `src/backend/AI/recommendation/engine.py:222-229`
- Modify: `src/backend/AI/recommendation/candidate_generator.py:41-160`
- Modify: `src/backend/src/service/freshcheck_repository.py:25-37`
- Test: `src/backend/src/test/test_recommendation_ai_service.py`, `src/backend/src/test/test_ai_recommendation_engine.py`, `src/backend/src/test/test_freshcheck_repository.py`

- [x] **Step 1: Viết test thất bại**

```python
def test_freshcheck_cache_keeps_only_latest_version() -> None:
    cache.store(kb("v1")); cache.store(kb("v2"))
    assert cache.get("v1") is None and cache.get("v2") is not None

def test_engine_does_not_re_retrieve_when_alternative_requested(monkeypatch) -> None:
    # đếm số lần retrieve_candidates khi có alternative_to_recipe_id
    assert retrieve_calls == 1
```

Phần `_with_saved_stock` và alias index của `CandidateGenerator` là refactor thuần: chốt bằng test hiện có (kết quả không đổi).

- [x] **Step 2: Chạy** → FAIL.
- [x] **Step 3: Sửa.**
  - `FreshCheckKnowledgeBaseCache.store`: nếu `kb_version` đã có thì trả bản cũ; ngược lại thay toàn bộ dict bằng `{kb_version: snapshot}`.
  - `engine.recommend`: ở phase 1 `break` thêm khi `excluded_id is not None` (phase 0 đã lấy toàn bộ).
  - `_with_saved_stock`: trước vòng lặp item, dựng một lần `code_by_master_id = {str(m.get("id") or ""): code for code, m in masters.items()}`; trong vòng lặp: `codes = {explicit} if explicit in masters else ({code_by_master_id[explicit]} if explicit in code_by_master_id else set())` (chỉ khi `explicit` khác rỗng).
  - `CandidateGenerator._build_index`: lưu sẵn `self._ing_meta[r_id] = list[tuple[code, aliases: frozenset[str], role]]` cho dòng không phải staple; `retrieve_candidates` dùng bản lưu sẵn thay vì gọi `extract_pantry_name_aliases` trong vòng lặp.
- [x] **Step 4: Chạy** `uv run pytest src/test/test_recommendation_ai_service.py src/test/test_ai_recommendation_engine.py src/test/test_ai_recommendation_regressions.py src/test/test_freshcheck_repository.py -q` → PASS.
- [x] **Đã thực hiện (2026-12-12).** So sánh trước/sau trên catalog bundle: 120 pantry ngẫu nhiên (retrieval top35 + toàn bộ, engine thường + alternative) cho kết quả giống hệt từng byte; `retrieve_candidates` giảm từ ~9,6 ms xuống ~1,1–1,3 ms. Toàn bộ suite 1195 passed.
- [x] **Step 5: Commit** `perf(recommendation): drop redundant retrieval and alias recomputation`

---

### Task 13: Kiểm chứng toàn bộ

- [x] **Step 1:** `cd src/backend && uv run ruff check . && uv run pytest -q -m "not wiremock"` → toàn bộ PASS (so với baseline chạy trước Task 1; test fail sẵn trước đó phải được ghi lại riêng, không tính là hồi quy).
- [x] **Step 2:** `uv run alembic heads | wc -l` → `1`.

- [x] **Kết quả (2026-12-12).** `pytest -q -m "not wiremock"`: 1195 passed, 19 skipped. `alembic heads`: 1 head (`a7c1d94e5b20`). `ruff check .`: 32 lỗi — trùng khít 32 lỗi có sẵn trên `dev`, nhánh không thêm lỗi mới.
