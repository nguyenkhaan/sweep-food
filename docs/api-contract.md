# SweepFood API Contract

> **Phạm vi:** Hợp đồng tích hợp giữa frontend và backend. Đối chiếu schema chi tiết tại `/docs` của backend đang chạy. Recommendations, OCR và ASR chạy trong backend (`src/backend/AI/`).
> **Base URL:** `{API_BASE_URL}` (env) — BE chạy cổng **`4000`**, prefix `/api`, **không có `/v1`**. Local: `http://localhost:4000/api` (web/desktop) hoặc `http://10.0.2.2:4000/api` (Android emulator) / `http://127.0.0.1:4000/api` (USB + `adb reverse tcp:4000 tcp:4000`). Cổng `8000` trong `docker-compose.yaml` là WireMock, không phải API.
> **Auth:** Bearer token (JWT access token) trong header `Authorization: Bearer <token>` cho mọi route trừ `POST /auth/register`, `/auth/register/resend-otp`, `/auth/verify/register`, `/auth/login`, `/auth/token/refresh`, `/auth/password/reset`.
> **Định dạng:** JSON (`Content-Type: application/json`). Ghi (POST/PATCH/DELETE) trên `Inventory` và `Shopping Lists` **bắt buộc** header `Idempotency-Key: <uuid bất kỳ, duy nhất theo request>`.
> **Envelope lỗi (mọi endpoint):** `{ "status_code": 409, "detail": "...", "path": "/api/..." }`. Lỗi validate body → `422`.
> Đăng ký yêu cầu `phone` (E.164), `email` và `password`. `POST /auth/register` và `POST /auth/register/resend-otp` (body gồm `phone`) chỉ gửi OTP qua email và trả `{ "expires_in_seconds": 300 }` (thời hạn ví dụ). `POST /auth/verify/register` nhận `phone`, `otp` và `password` (tùy chọn để tương thích bản cũ), xác minh email và kích hoạt tài khoản. Đăng nhập bằng số điện thoại và mật khẩu.
> Đăng ký lại với đúng số và email của tài khoản `UNVERIFIED` sẽ gửi mã mới hoặc trả thời hạn còn lại của mã hiện hành trong thời gian chờ. Tên và email được giữ nguyên. Chỉ cập nhật mật khẩu gửi kèm khi xác minh OTP thành công. Nếu email khác, cần xác minh bằng email gốc trước khi đổi. Tài khoản cũ chưa có email cần hỗ trợ xác minh quyền sở hữu.

---

## 1. Catalog — `/ingredients`

`category` là object. Dùng `q` để tìm theo tên; thông tin dinh dưỡng và thời hạn bảo quản nằm ở endpoint chi tiết.

### GET `/ingredients`

**Query:** `q` (string, optional — khớp tên hoặc alias), `category` (string, optional — khớp tên category, không phân biệt hoa/thường), `page` (default 1), `per_page` (default 20, tối đa 100).

**Response 200:**
```json
{
  "items": [
    {
      "id": "uuid",
      "name": "Spinach",
      "category": { "id": "uuid", "name": "Vegetables" },
      "default_unit": "GRAM",
      "default_storage_mode": "REFRIGERATED",
      "aliases": ["Rau bina"]
    }
  ],
  "total": 4,
  "page": 1,
  "per_page": 20
}
```

`default_unit` ∈ `KG|GRAM|LITER|ML|PIECE|PACK|OTHER`. `default_storage_mode` ∈ `ROOM_TEMPERATURE|REFRIGERATED|FROZEN|DRY_SHELF|null`.

### GET `/ingredients/{id}`

**Response 200:** như trên, cộng thêm:
```json
{
  "description": "Fresh leafy spinach.",
  "default_media_url": null,
  "nutrition": {
    "calories": 23.0, "protein_g": 2.9, "fat_g": 0.4, "carbs_g": 3.6,
    "sugar_g": 0.4, "sodium_mg": 79.0, "other_nutrients": { "fiber_g": 2.2 }
  },
  "shelf_life_rules": [
    { "scope": "INGREDIENT", "storage_mode": "REFRIGERATED", "min_days": 3, "max_days": 5, "default_days": 4 }
  ]
}
```
`scope` ∈ `INGREDIENT|CATEGORY`. Danh sách có thể trống. **Không có field phẳng `reference_shelf_life_days` hay `nutrition_per_100g`** — FE tự suy ra 1 con số nếu cần (chọn rule khớp `default_storage_mode`, fallback rule đầu).

### Quản lý nguyên liệu

| Route | Quyền và hành vi |
| --- | --- |
| `PATCH /ingredients/{id}` | Admin cập nhật thuộc tính của nguyên liệu; dùng hai route riêng bên dưới để đổi nhóm hoặc cách bảo quản. |
| `PATCH /ingredients/{id}/category` | Admin gán một nhóm đang tồn tại. |
| `PATCH /ingredients/{id}/default-storage-mode` | Admin đặt hoặc xóa cách bảo quản mặc định. |
| `DELETE /ingredients/{id}` | Admin xóa nguyên liệu chưa được sử dụng (`204`); trả `409` nếu dữ liệu nghiệp vụ còn tham chiếu. |
| `PATCH /ingredients/inventory-batches/{batch_id}/storage-mode` | Người dùng chuyển lô của mình sang cách bảo quản khác; bắt buộc `Idempotency-Key`. |

---

## 2. Recipes — `/recipes`

Chi tiết món ăn được tra theo ID công thức.

### GET `/recipes`

**Query:** `q` (tên, optional), `tag` (khớp trong `tags.values`, optional), `max_cooking_minutes` (optional), `page`, `per_page`.

**Response 200:**
```json
{
  "items": [
    {
      "id": "uuid", "name": "Grilled chicken breast", "description": "...",
      "media_url": null, "default_servings": 2.0, "estimated_cooking_minutes": 25,
      "estimated_cost": 75000.0, "tags": { "values": ["high-protein", "quick"] }
    }
  ],
  "total": 4, "page": 1, "per_page": 20
}
```
`default_servings`/`servings` là `Decimal` — **có thể serialize dạng string** (`"2.00"`), FE phải parse tolerant.

### GET `/recipes/{id}?servings=<số>`

Không truyền `servings` → BE dùng `default_servings`. Trả về **định lượng đã scale theo servings yêu cầu**, `nutrition` là **tổng cho số servings đó** (không phải per-serving — chia lại nếu cần):
```json
{
  "...(như list item)...",
  "servings": 2.0,
  "instructions": { "steps": ["Season chicken", "Grill until cooked"] },
  "nutrition": { "calories": 330.0, "protein_g": 62.0, "fat_g": 7.2, "carbs_g": 0.0, "sugar_g": 0.0, "other_nutrients": {} },
  "ingredients": [
    {
      "recipe_ingredient_id": "uuid", "master_ingredient_id": "uuid",
      "name": "Chicken breast", "required_quantity": 300.0, "unit": "GRAM",
      "is_optional": false, "preparation_note": null
    }
  ]
}
```
**Không có** `cuisine`, `difficulty`, tách `prep_time`/`cook_time` (chỉ có 1 số `estimated_cooking_minutes`), và **không cross-reference kho** — không có `in_pantry`/`pantry_quantity` mỗi ingredient.

---

## 3. Recommendations — `POST /recommendations`

BE xếp hạng trực tiếp bằng LightGBM trên catalog trong Postgres, bổ sung hạn dùng authoritative từ kho người dùng, **tự đọc hồ sơ ăn uống từ `users.preferences`** để điền tham số lọc/xếp hạng gửi AI engine (không phụ thuộc vào chế độ ăn/dị ứng mà FE gửi lên), rồi map kết quả về recipe catalog. `analysis.is_mock` là `false`. Chưa import catalog (`python -m AI.catalog.importer`) thì route trả `503 AI catalog is not loaded.`

**Request (FE chỉ cần gửi `items`; các trường hồ sơ bên dưới giữ optional để tương thích ngược nhưng BE luôn ghi đè từ `users.preferences`):**
```json
{
  "items": [
    { "name": "Thịt bò", "code": "7003", "quantity_g": 300, "hours_to_expire": 12, "is_staple": false }
  ]
}
```

`hours_to_expire` và `code` có thể bỏ qua; khi thiếu `hours_to_expire`, engine áp dụng mặc định. Nếu tên nguyên liệu khớp một batch active của user, BE dùng hạn sớm nhất trong kho. **BE không nhận ràng buộc thời gian nấu**: gửi `max_cooking_time_min` (hoặc field lạ bất kỳ) trả `422`.

Khi người dùng chọn **Tìm món khác từ cùng tủ**, gửi lại cùng `items` và thêm `alternative_to_recipe_id` (UUID của công thức bị loại). Engine bỏ ID đó, tìm trong toàn bộ công thức khớp nguyên liệu, giữ nguyên tất cả ràng buộc từ hồ sơ máy chủ rồi mới xếp hạng. `items: []` trong phản hồi nghĩa là không tìm thấy món khác đủ điều kiện; không phải lời khuyên bỏ gia vị. Luồng này không tạo biến thể hay thêm món vào thực đơn.

**Mapping hồ sơ BE → AI Engine (`RecommendationEngine.recommend`):**
- `household_size`: đọc từ `users.preferences.household_size` (`1..10`, mặc định `4`).
- `diet`: đọc từ `users.preferences.diet` (fallback `dietary_preference` cũ, mặc định `"balanced"`).
- `scenario_types`: gộp `["an_chay"]` (nếu `diet == "vegetarian"`) với `users.preferences.health_conditions`, giữ thứ tự và bỏ trùng. Các mã được hỗ trợ: `nguoi_tieu_duong`, `nguoi_cao_huyet_ap`, `nguoi_benh_gout`, `nguoi_dau_da_day`, `an_kieng_keto_lowcarb`, `nguoi_soi_than`.
- `POST /recommendations` và `POST /meal-plans/proposals` trả `personalization_tier` (`FIT` | `ADAPTABLE`), `adaptations` và `fit_reasons` trên món được chọn. Mỗi điều chỉnh có `restriction_type`, `restriction`, `action` (`REDUCE` | `OMIT` | `SUBSTITUTE`), `ingredient_name`, `ingredient_code`, `original_display`, `suggested_display` (tiếng Việt), `suggested_display_en` (tiếng Anh) và `reason`. Client đọc `suggested_display` khi server cũ không có bản tiếng Anh.
- `warnings`: có thể chứa `HEALTH_CONDITION_GUIDANCE_ONLY` khi có bệnh nền và `CANDIDATES_LIMITED_TO_STRATIFIED_64` khi pool OR-Tools bị giới hạn 64 món phân tầng.
- `ALLERGEN_CHECK_REQUIRED` là cảnh báo cấp phản hồi: hiển thị nhắc kiểm tra nhãn, thành phần và tiếp xúc chéo trên danh sách gợi ý và trước khi xác nhận thực đơn, kể cả khi hồ sơ trên máy chưa có dị ứng. Không có mã này không đồng nghĩa công thức không chứa dị nguyên.
- `scenario_type`: tương thích ngược — lấy `scenario_types[0]` nếu không rỗng, ngược lại `"custom"`.
- `dietary_restrictions`: `[diet]` (tương thích ngược).
- `allergies`: đọc từ `users.preferences.allergies`.
- `disliked_ingredients`: đọc từ `users.preferences.disliked_ingredients`.

**Response 200:**
```json
{
  "request": {
    "items": [],
    "household_size": 2,
    "diet": "balanced",
    "scenario_type": "nguoi_cao_huyet_ap",
    "scenario_types": ["nguoi_cao_huyet_ap", "nguoi_tieu_duong"],
    "dietary_restrictions": ["balanced"],
    "allergies": ["shellfish", "peanut"],
    "disliked_ingredients": ["rau mùi"],
    "preferred_cuisines": []
  },
  "contract_version": "2",
  "model_version": "lgbm-contextual-v3.1.0",
  "catalog_revision": "catalog-r1259-n31-...",
  "ranker_model": "LightGBM LambdaMART",
  "timings": { "total_ms": 720.75, "candidate_ms": 510.78, "ranker_ms": 69.87 },
  "analysis": { "intent": "meal_recommendation", "summary": "...", "is_mock": false },
  "items": [
    {
      "recipe_id": "uuid", "recipe_name": "Bò xào cà chua", "rank": 1,
      "rank_score": 4.1098,
      "ranking_features": {
        "core_coverage": 0.9, "core_missing_count": 0,
        "secondary_coverage": 0.75, "shopping_gap_items": 1,
        "rescue_weight_g": 300, "nutrition_confidence": 0.8,
        "kcal_per_serving": 420, "protein_per_serving": 32,
        "prep_complexity": 2.5
      },
      "matched_ingredients": [{ "name": "Thịt bò", "code": "7003", "required_g": 250 }],
      "missing_ingredients": [{ "name": "Hành tây", "code": "4039", "required_g": 50 }],
      "optional_ingredients": [],
      "staple_ingredients": [{ "name": "Nước mắm", "code": "13017", "required_g": 5, "display": "Nước mắm (1 muỗng cà phê)", "is_staple": true, "is_present": false, "is_optional": false }],
      "servings": 2, "calories_total": 840, "calories_per_serving": 420,
      "protein_g": 64, "fat_g": 30, "carbs_g": 40,
      "rescued_items": ["Thịt bò"],
      "rescued_details": [
        { "name": "Thịt bò", "code": "7003", "required_g": 250, "rescued_g": 200, "expiring_g": 200, "expires_at": "2026-10-22T08:00:00Z" }
      ],
      "fit_reasons": [
        "Ít muối, hợp người cao huyết áp",
        "≈ 420 kcal/suất · 32 g đạm",
        "Không có hải sản có vỏ"
      ],
      "status_badge": "elastic",
      "explanation": "AI-ranked from pantry availability, expiry, and shopping gaps.",
      "provider": "SWEEP_FOOD_AI",
      "recipe_summary": {
        "id": "uuid", "name": "Bò xào cà chua", "media_url": "https://...",
        "estimated_cooking_minutes": 30, "default_servings": "2.00",
        "nutrition": { "calories": "840", "protein_g": "64", "fat_g": "30", "carbs_g": "40", "sugar_g": "8", "other_nutrients": {} }
      }
    }
  ],
  "warnings": []
}
```

`rank_score` là điểm raw, không bị chặn trong `0..1` và **không được hiển thị như phần trăm**. Thứ tự chính thức là `rank`, vì AI còn áp dụng feasibility tier/diversity sau điểm LightGBM. `status_badge` ∈ `ready|elastic|shopping`. `fit_reasons` là danh sách 0–3+ lý do ngắn tiếng Việt giải thích vì sao món hợp hồ sơ người dùng (mặc định `[]` nếu engine chưa trả). Khi kho gửi lên không trống nhưng không có ứng viên, `warnings` chứa `"NO_CANDIDATE_MATCH"`; khi ứng viên bị lọc hết, chứa `"NO_MATCH_AFTER_FILTERS"`. `analysis.summary` giữ thông điệp từ engine; app **không** tự nới lỏng bộ lọc dị ứng. Card dùng `recipe_summary`; màn chi tiết vẫn gọi `GET /recipes/{recipe_id}`.

Khi xét dị ứng, engine đối chiếu từ khóa dương tính trong tên món, từng dòng nguyên liệu và bước nấu. Nếu có dấu hiệu dị nguyên tương ứng, món bị chặn; nếu chưa rõ thành phần hoặc tiếp xúc chéo, kết luận vẫn là `UNKNOWN`: món có thể được gợi ý kèm `ALLERGEN_CHECK_REQUIRED`, không được coi là an toàn. Tên nguyên liệu chuẩn đọc từ DB được dùng khi kiểm tra. Recommendation và các thao tác lập, đổi, xác nhận thực đơn dùng cùng bộ lọc; bước nấu thay đổi làm đổi revision snapshot DB khi tải lại.

Các trường dinh dưỡng cấp item là tổng theo `servings`, ngoại trừ `calories_per_serving` là mỗi khẩu phần; chúng có thể là `null` khi không đủ dữ liệu đáng tin cậy. Không diễn giải `null` là 0 hoặc thay bằng tổng cũ trong `recipe_summary`. Các nhóm nguyên liệu có thêm `display`, `is_staple`, `is_present`, `is_optional`; `staple_ingredients` chứa gia vị cần hiển thị.

Các trường dinh dưỡng cấp item là tổng theo `servings`, ngoại trừ `calories_per_serving` là mỗi khẩu phần; chúng có thể là `null` khi không đủ dữ liệu đáng tin cậy. Không diễn giải `null` là 0 hoặc thay bằng tổng cũ trong `recipe_summary`. Các nhóm nguyên liệu có thêm `display`, `is_staple`, `is_present`, `is_optional`; `staple_ingredients` chứa gia vị cần hiển thị.

Kho lưu mỗi lần nhập là một lô riêng. Backend gộp các `items` trùng tên thành một nguyên liệu, rồi lấy tổng gam và hạn sớm nhất từ các lô còn dùng được của user. `rescued_items` không lặp tên. `rescued_details` chia lượng món cần (`required_g`, đã nhân theo `household_size`) cho các lô theo FEFO: `rescued_g` là phần lấy từ lô hết hạn trong 24h, `expiring_g` là tổng gam sắp hết hạn trong 24h, `expires_at` là hạn sớm nhất trong phần được giải cứu. Lô tính theo cái/gói không quy ra gam nên không có trong `rescued_g`.

`ranking_features.rescue_weight_g` chỉ tính gam cận hạn đã biết, không dùng tổng tồn làm lượng cận hạn. Quy tắc áp dụng cho cả lô đã lưu và lô gửi trong `items`: 100 g còn 2 giờ + 200 g còn 200 giờ có thể đủ 280 g để nấu nhưng chỉ cứu được tối đa 100 g.

Nguyên liệu đã hết hạn không được dùng để gợi ý; tên đồng nghĩa được đối chiếu với mã catalog khi xác định lô đã lưu. Nếu lượng theo cái/gói không quy đổi được sang gam, API không suy đoán `rescued_g`. `0` giờ là cận hạn, không phải hạn dùng chưa biết. Dầu hào/dầu hàu là dấu hiệu xung đột với hồ sơ dị ứng hải sản có vỏ; cảnh báo kiểm tra nhãn vẫn bắt buộc.
---

## 4. Cooking — `/cooking`

Kiểm tra nguyên liệu theo món và khẩu phần không tạo thực đơn. Các bước bắt đầu và hoàn tất nấu vẫn cần `meal_plan_item_id`.

```text
POST /cooking/recipe-availability                      (auth) { recipe_id, servings } -> đối chiếu kho, KHÔNG ghi dữ liệu
POST /cooking/preview                                  (auth) { meal_plan_item_id } -> xem trước, KHÔNG ghi dữ liệu
POST /cooking/sessions                                  (auth) { meal_plan_item_id } -> tạo session PLANNED (201), chưa trừ kho; thiếu kho không chặn tạo session
POST /cooking/sessions/{id}/complete                    (auth, Idempotency-Key header) { consumption_mode, consumptions? } -> hoàn tất, trừ kho
GET  /cooking/sessions/{id}/corrections/{batch_id}      (auth) -> lượng gốc, lượng hiện tại và tồn kho của lô
POST /cooking/sessions/{id}/corrections/{batch_id}      (auth, Idempotency-Key) { expected_quantity, corrected_quantity } -> điều chỉnh lượng đã dùng
POST /cooking/sessions/{id}/leftovers                   (auth) { quantity, unit, storage_mode?, expires_at?, note? } -> tạo batch COOKED_FOOD (201)
GET  /cooking/history                                   (auth) -> danh sách session đã hoàn tất
GET  /cooking/history/{id}                              (auth) -> chi tiết 1 session
```

**`recipe-availability` response:** `recipe_id`, `servings`, `state`, `items` và `proposed_deductions`. Mỗi item gồm `recipe_ingredient_id`, `ingredient_name`, `required_quantity`, `unit`, `available_quantity`, `missing_quantity`, `state` và `is_optional`. Các lượng có thể là `null` nếu chưa xác định, không được hiểu là 0. `state` là `sufficient`, `shortage` hoặc `unknown`; trạng thái tổng chỉ xét nguyên liệu bắt buộc. `proposed_deductions` dùng cùng cấu trúc FEFO như `preview` và có thể chỉ là phân bổ một phần khi thiếu hoặc chưa xác định; không coi nó là xác nhận có thể nấu. Kết quả là ảnh chụp tại thời điểm gọi, phải kiểm lại sau khi thay khẩu phần hoặc kho và trước khi xác nhận nấu.

`consumption_mode` ∈ `EXACT|HALF|USE_ALL_MATCHED|CUSTOM`. `EXACT`/`HALF` không cần `consumptions`; `USE_ALL_MATCHED`/`CUSTOM` bắt buộc mảng `consumptions: [{ recipe_ingredient_id, inventory_batch_id, quantity? }]` (`quantity` bắt buộc khi `CUSTOM`).

Với phiên hoàn tất mới, gửi lại cùng `Idempotency-Key`, session và nội dung sẽ
trả lại kết quả đã lưu; dùng lại khóa cho session hoặc nội dung khác trả 409.
Phiên cũ không lưu nội dung yêu cầu chỉ đối chiếu được session và chế độ nấu.

Sửa tiêu thụ chỉ áp dụng cho lô đã được ghi nhận trong phiên hoàn tất của chính
người dùng. `expected_quantity` là tổng lượng đã dùng vừa được xem; nếu dữ liệu
đã đổi, API trả 409 để xem lại. `corrected_quantity` là tổng lượng thực tế mới,
có thể bằng 0. Chênh lệch được ghi thành ledger `CORRECTION` gắn với phiên;
không sửa bản ghi tiêu thụ ban đầu. Báo cáo dùng bằng chứng hạn dùng lúc nấu và
điều chỉnh số lượng theo các bút toán sửa. Gửi lại cùng khóa và nội dung không
ghi thêm; dùng lại khóa với nội dung khác trả 409.

`CUSTOM` ghi nhận lượng thực tế đã dùng, không bắt buộc đủ định lượng công thức. Chỉ trừ các lô thuộc người dùng, khớp nguyên liệu, còn hạn, tương thích đơn vị và không vượt tồn hiện tại; bỏ các dòng 0 khỏi request. Cho phép `consumptions: []` để ghi nhận đã nấu mà không trừ kho. `EXACT`, `HALF`, `USE_ALL_MATCHED` vẫn yêu cầu đủ lượng tương ứng. Kiểm tra hồ sơ an toàn và các nguyên liệu bắt buộc chưa xác định vẫn được giữ cho mọi chế độ.

**`preview` response** (đọc, không ghi):
```json
{
  "recipe_id": "uuid", "recipe_name": "string", "servings": 2.0,
  "scaled_ingredients": [{ "recipe_ingredient_id": "uuid", "master_ingredient_id": "uuid", "ingredient_name": "string", "required_quantity": 300.0, "unit": "GRAM" }],
  "proposed_deductions": [{ "recipe_ingredient_id": "uuid", "master_ingredient_id": "uuid", "batch_id": "uuid", "quantity": 300.0, "unit": "GRAM", "recipe_quantity": 300.0, "recipe_unit": "GRAM", "expires_at": "2026-09-10T00:00:00Z" }],
  "missing_ingredients": [{ "recipe_ingredient_id": "uuid", "master_ingredient_id": "uuid", "ingredient_name": "string", "missing_quantity": 50.0, "unit": "GRAM" }],
  "nutrition_estimate": { "calories": 330.0, "protein_g": 62.0, "fat_g": 7.2, "carbs_g": 0.0, "sugar_g": 0.0, "other_nutrients": {} },
  "warnings": [{ "code": "EXPIRED_BATCH_EXCLUDED|UNKNOWN_EXPIRATION_BATCH|INCOMPATIBLE_UNIT_BATCH", "message": "string", "batch_id": "uuid", "master_ingredient_id": "uuid" }]
}
```

**Vì `preview`/`sessions` chỉ nhận `meal_plan_item_id`, muốn "nấu ngay 1 recipe" từ màn Dish detail thì FE phải:** tạo (hoặc tái dùng) 1 meal plan → thêm recipe vào làm 1 item → lấy `meal_plan_item_id` đó → gọi `preview`/`sessions`. Không thể bỏ qua bước Meal Plan.

Mỗi meal-plan item chỉ được complete một lần: completion chuyển item từ `PLANNED` sang `COMPLETED` cùng transaction trừ kho. Item đã có cooking session hoặc đã `COMPLETED` không thể PATCH/DELETE (409); direct cooking vẫn không được hỗ trợ.

---

## 5. Meal Plans — `/meal-plans`

Mỗi plan có `id` và khoảng ngày (`starts_on`/`ends_on`). Thêm, sửa hoặc xóa từng item riêng lẻ.

```text
POST   /meal-plans                       (auth) { name?, starts_on, ends_on } -> plan rỗng (201)
GET    /meal-plans/                      (auth, ?limit=&offset=) -> danh sách plan (không kèm items)
GET    /meal-plans/{id}                  (auth) -> plan + items
POST   /meal-plans/{id}/items            (auth) { recipe_id, planned_for, meal_slot, servings, recommendation_run_id? } -> item (201)
PATCH  /meal-plans/{id}/items/{item_id}  (auth) { recipe_id?, planned_for?, meal_slot?, servings? } -> item
DELETE /meal-plans/{id}/items/{item_id}  (auth) -> 204
POST   /meal-plans/proposals             (auth) { starts_on, days, slots, servings } -> proposal, không lưu
POST   /meal-plans/{id}/proposal-items   (auth) { items: [{recipe_id, planned_for, meal_slot, servings}] } -> xác nhận nguyên tử
```

`meal_slot` ∈ `BREAKFAST|LUNCH|DINNER|SNACK` (**4 giá trị**, có thêm `SNACK` so với bản FE cũ 3 giá trị). Item:
```json
{ "id": "uuid", "recipe_id": "uuid", "recipe_name": "string", "recommendation_run_id": null, "planned_for": "2026-09-10", "meal_slot": "DINNER", "servings": 2.0, "status": "PLANNED" }
```
`status` ∈ `PLANNED|COMPLETED|SKIPPED`. Plan:
```json
{ "id": "uuid", "name": "string|null", "starts_on": "2026-09-08", "ends_on": "2026-09-14", "items": [...] }
```

**FE muốn hiển thị "thực đơn tuần" phải tự quản lý:** tạo 1 plan bao trọn tuần (`starts_on`=thứ 2, `ends_on`=chủ nhật), lưu `plan_id` cục bộ (hoặc gọi `GET /meal-plans/` để tìm plan có khoảng ngày trùng tuần đang xem), rồi thêm/sửa/xoá từng item.

`proposals` dùng OR-Tools CP-SAT cho tối đa 7 ngày; `slots` là danh sách enum không trùng. Kết quả gồm `status` (`OPTIMAL`, `FEASIBLE`, `INFEASIBLE`, `UNKNOWN`), `items` và `warnings`. `UNKNOWN` không chứng minh vô nghiệm. Hệ thống không giữ chỗ tồn kho và có thể cần mua thêm; thời hạn không xác định không được tính vào lượng có sẵn. `proposal-items` kiểm tra lại quyền sở hữu, profile, catalog và ô đã có món; từ chối toàn bộ nếu xung đột. Đề xuất không tự tạo hoặc thay đổi plan. Công thức thiếu bằng chứng an toàn cho allergy/bệnh nền bị loại, nên nhiều profile hiện có thể không nhận được thực đơn.

Đề xuất dùng snapshot catalog trong bộ nhớ của từng tiến trình, làm mới sau tối đa 60 giây ở yêu cầu kế tiếp; thay đổi catalog có thể chưa xuất hiện ngay. Khi xác nhận, server vẫn tải catalog mới từ DB và kiểm tra lại từng món cùng hồ sơ hiện hành trước khi ghi.

Các trường tùy chọn của `proposals`: `planned_dates` (không trùng, trong khoảng `starts_on` đến `starts_on + days - 1`), `repeat_preference`, `cooking_styles`, `loved_ingredients`, `target_daily_kcal`, `target_daily_protein_g`, `lunch_style` và `breakfast_self_managed`. Mục tiêu là cho **một người**, không phải tổng hộ gia đình. Nếu tự lo bữa sáng ngoài kế hoạch, solver dùng 80% mục tiêu gốc; phong cách bữa trưa chỉ tác động slot `LUNCH`. Phong cách và nguyên liệu thích là tín hiệu mềm sau bộ lọc; không phải đảm bảo chi phí, thực đơn điều trị hay giá trị dinh dưỡng đo được.

Thêm món trực tiếp và sửa món/khẩu phần trong kế hoạch đọc lại hồ sơ đã lưu. Khi có hạn chế cần kiểm tra, backend đối chiếu catalog hiện tại và trả `409` nếu món xung đột hoặc chưa đủ căn cứ, không lưu thay đổi; món ngoài catalog AI cũng bị chặn trong trường hợp này. Hồ sơ không có hạn chế vẫn có thể thêm/sửa món thủ công ngoài catalog AI. Người dùng có dị ứng hoặc bệnh nền hiện có thể không thêm/sửa được món vì catalog chưa có bằng chứng xác minh đầy đủ. Việc kiểm tra không chứng nhận an toàn y tế hay an toàn tại bếp.

---

## 6. Shopping Lists — `/shopping-lists`

`GET /shopping-lists` chỉ đọc. `PUT /shopping-lists/active` lấy giỏ ACTIVE mới nhất của tài khoản hoặc tạo giỏ không gắn thực đơn (`meal_plan_id: null`); gọi lại không tạo giỏ thứ hai. Các lệnh ghi còn lại dùng header `Idempotency-Key`.
`GET /shopping-lists/active` trả giỏ đó hoặc `null`, không tạo giỏ. `PUT /shopping-lists/active` nhận tùy chọn mảng `{name, quantity, unit}`: quantity là **tổng lượng còn phải mua**, không phải lượng cộng thêm. Server giữ khóa khi đối chiếu tên đầy đủ và đơn vị tương thích với các dòng chưa mua; chỉ bổ sung phần chênh, không giảm lượng đã có hoặc sửa dòng thực đơn tự sinh.

```text
GET    /shopping-lists                          (auth) -> danh sách shopping list
PUT    /shopping-lists/active                   (auth) -> ShoppingList (200)
POST   /shopping-lists/preview                 (auth) { meal_plan_id, meal_scope? } -> { items: [{ name, required_quantity, available_quantity, covered_by_cart, missing_quantity, unit }] }
POST   /shopping-lists/generate                (auth, Idempotency-Key) { meal_plan_id, meal_scope? } -> metadata { id, meal_plan_id, status, generated_at } (201)
GET    /shopping-lists/{list_id}                (auth) -> ShoppingList
POST   /shopping-lists/{list_id}/items          (auth, Idempotency-Key) { master_ingredient_id?|custom_name?, quantity, unit, estimated_cost? } -> item (201)
PATCH  /shopping-lists/{list_id}/items/{item_id} (auth, Idempotency-Key) { checked?, quantity?, estimated_cost?, purchase? } -> item
DELETE /shopping-lists/{list_id}/items/{item_id} (auth, Idempotency-Key) -> 204
PUT    /shopping-lists/{list_id}/selection      (auth) { action, item_ids, purchases?, amounts? } -> ShoppingList
```

`meal_scope` là danh sách `{planned_for: "YYYY-MM-DD", meal_slot: "BREAKFAST|LUNCH|DINNER|SNACK"}`. Giá trị `null` chọn cả tuần; danh sách rỗng, bữa lặp và ngày ngoài tuần bị từ chối. Khi tự động làm mới cùng thực đơn, bỏ trường này để giữ phạm vi đã lưu. Preview chỉ đọc; generate cập nhật giỏ chung hiện tại, giữ các dòng thêm tay, đã chọn và đã mua. Các thay đổi này cần migration `de74b03a2c19` trước khi chạy backend mới.

`pick` / `unpick` chỉ đổi lựa chọn trong giỏ. `transfer` nhận `purchases` theo ID từng dòng: mỗi dòng phải có đúng một bộ `storage_mode`, `expires_at` (nếu biết) và `expiry_origin` (`estimate`, `custom` hoặc `freshcheck_preview`). Ngày gợi ý và ngày từ bản xem trước FreshCheck là ước tính, không phải hạn của nhà sản xuất hay biên bản đánh giá lô. `amounts` nếu gửi phải bao phủ đúng các ID, tính bằng đơn vị gốc. Tạo lô và cập nhật giỏ trong một giao dịch; gửi lại không tạo lô mới. `remove` chỉ xóa dòng thủ công chưa mua. UI gộp theo nguyên liệu, đơn vị tương thích và trạng thái; các dòng nguồn vẫn tách riêng. `storage_days` trên mỗi dòng là số ngày gợi ý theo ngăn, ưu tiên quy tắc của nguyên liệu trước quy tắc của danh mục.

**Check 1 item generated (tick "đã mua") bắt buộc gửi kèm `purchase`** — đây là bước tạo inventory batch thật:
```json
{ "checked": true, "purchase": { "storage_mode": "REFRIGERATED", "purchased_at": "2026-09-05T10:00:00Z", "expires_at": null, "unit_cost": 15000, "note": null } }
```
`purchase` **bắt buộc khi `checked: true`** trên item generated, **cấm** khi bỏ tick. Response item:
```json
{
  "id": "uuid", "master_ingredient_id": "uuid", "custom_name": null, "name": "Chicken breast",
  "required_quantity": 300.0, "available_quantity": 0.0, "missing_quantity": 300.0, "unit": "GRAM",
  "estimated_cost": 15000, "is_checked": false, "is_generated": true,
  "source_recipe_ids": ["uuid"], "inventory_batch_id": null
}
```
List: `{ "id", "meal_plan_id", "status": "ACTIVE|ARCHIVED", "generated_at", "items": [...] }`.

Shopping list đã generate là snapshot: hoàn tất meal-plan item không tự tính lại, xóa hoặc thay item trong ACTIVE list. Khi tạo list mới theo luồng hiện có, chỉ meal-plan item còn `PLANNED` mới đóng góp requirement.

FE có thể lấy list mới nhất từ `GET /shopping-lists`; `list_id` cục bộ chỉ dùng để giữ lựa chọn hiện tại.

---

## 7. Inventory (Kho) — `/inventory`

Kho quản lý theo lô (**batch**) với sổ biến động bất biến. Mọi lệnh ghi cần header `Idempotency-Key`.

```text
POST   /inventory/batches                        (auth, Idempotency-Key) -> tạo batch (201)
GET    /inventory/batches                         (auth, ?status=&storage_mode=&master_ingredient_id=&page=&per_page=) -> danh sách
GET    /inventory/batches/{id}                    (auth) -> 1 batch
PATCH  /inventory/batches/{id}                     (auth, Idempotency-Key) -> sửa metadata (không đổi số lượng/định danh)
DELETE /inventory/batches/{id}                     (auth, Idempotency-Key, X-Reason header) -> archive (204)
POST   /inventory/batches/{id}/adjustments         (auth, Idempotency-Key) { event_type, quantity_delta?, reason } -> batch đã cập nhật
POST   /inventory/batches/{id}/consume             (auth, Idempotency-Key) { quantity, reason } -> batch đã cập nhật
POST   /inventory/batches/{id}/move                (auth, Idempotency-Key) { storage_mode, reason } -> batch đã cập nhật
GET    /inventory/summary                          (auth) -> gộp theo ingredient (không phải theo tầng bảo quản)
GET    /inventory/waste                            (auth, ?limit=&offset=&sort_by=&order=) -> danh sách lô quá hạn còn tồn trong kho
GET    /inventory/ledger                           (auth, ?batch_id=&event_type=&created_from=&created_to=&page=&per_page=) -> lịch sử ghi bất biến
```

`GET /inventory/ledger` giữ nguyên định lượng từng lô và bổ sung các trường đọc tùy chọn: `ingredient_id`, `ingredient_name`, `recipe_id`, `recipe_name`, `shopping_session_id`. `cooking_session_id` nhận diện lần nấu; `inventory_batch_id` chỉ nhận diện lô, không phải lần thao tác. Chỉ tra cứu lô và phiên nấu thuộc tài khoản hiện tại.

Khi tạo lô, `TABLESPOON` (15 ml), `TEASPOON` (5 ml), `FRUIT` (quả), `ROOT` (củ) là đơn vị nhập, không phải đơn vị lưu. Backend ưu tiên hệ số ước lượng theo mã nguyên liệu; khi chưa có hệ số thì lưu muỗng bằng `ML`, quả/củ bằng `PIECE`. Lô, sổ kho và các điều chỉnh dùng đơn vị chuẩn đã trả về; không suy ngược các lô `OTHER` cũ.

**Tạo batch:**
```json
{
  "master_ingredient_id": "uuid",           // hoặc "custom_name": "string" — bắt buộc đúng 1 trong 2 (custom_name phải qua smart parser; không nhận diện được trả 422 INGREDIENT_NOT_SUPPORTED)
  "quantity": 300.0, "unit": "GRAM",
  "storage_mode": "REFRIGERATED",           // ROOM_TEMPERATURE|REFRIGERATED|FROZEN|DRY_SHELF — KHÔNG phải storage_tier (fridge/freezer/pantry/immediate) của FE cũ
  "purchased_at": "2026-09-05T10:00:00Z", "packaged_at": null, "stored_at": null,
  "expires_at": "2026-09-10T00:00:00Z", "unit_cost": 15000, "note": null, "media_url": null
}
```
Khi gửi `custom_name`: backend đối soát qua smart parser nội bộ. Nếu khớp nguyên liệu trong catalog, batch được gán `master_ingredient_id` và lưu `custom_name = null`. Nếu không nhận diện được, API từ chối với HTTP 422 và `detail: "INGREDIENT_NOT_SUPPORTED"`. Gửi `master_ingredient_id` trực tiếp giữ nguyên.
Mọi datetime **bắt buộc có timezone**. Response batch:
```json
{
  "id": "uuid", "master_ingredient_id": "uuid", "custom_name": null, "ingredient_name": "Chicken breast",
  "batch_type": "RAW_INGREDIENT", "initial_quantity": 300.0, "current_quantity": 300.0, "unit": "GRAM",
  "storage_mode": "REFRIGERATED", "status": "ACTIVE",
  "purchased_at": "...", "packaged_at": null, "stored_at": null, "expires_at": "...",
  "expiration_source": "MANUFACTURER", "freshness": "SAFE",
  "unit_cost": 15000, "note": null, "media_url": null,
  "source": "MANUAL", "source_cooking_session_id": null,
  "created_at": "...", "updated_at": "...", "archived_at": null
}
```
`batch_type` ∈ `RAW_INGREDIENT|COOKED_FOOD`. `status` ∈ `ACTIVE|DEPLETED|DISCARDED|ARCHIVED`. `expiration_source` ∈ `MANUFACTURER|ESTIMATED|USER_OVERRIDE|UNKNOWN`. `freshness` (tính lúc đọc) ∈ `EXPIRED|EXPIRING_SOON|SAFE|UNKNOWN`. `source` ∈ `MANUAL|LEFTOVER`.

**`GET /inventory/summary`** gộp theo `master_ingredient_id`/`custom_name`, **không có** tổng theo tầng bảo quản, không có "sắp hết hạn" / "kg tránh lãng phí" — FE tự tính từ danh sách batch nếu cần.

**Ledger entry:**
```json
{ "id": "uuid", "inventory_batch_id": "uuid", "event_type": "INITIAL_STOCK", "quantity_before": 0, "quantity_delta": 300.0, "quantity_after": 300.0, "unit": "GRAM", "cooking_session_id": null, "idempotency_key": "string|null", "reason": "string|null", "created_at": "..." }
```
`event_type` ∈ `INITIAL_STOCK|MANUAL_ADJUSTMENT|MANUAL_CONSUMPTION|COOKING_CONSUMPTION|DISCARDED|LEFTOVER_CREATED|CORRECTION|METADATA_UPDATED|MOVED|ARCHIVED`.

**Đối với "quét nhãn/hóa đơn → lưu vào kho":** không có endpoint "confirm hàng loạt" — FE gọi `POST /inventory/batches` từng dòng sau khi review kết quả `/extractions/*`.

---

## 8. Extractions (Quét OCR/ASR/Barcode) — `/extractions`

Các endpoint trích xuất không ghi kho (`persisted: false`). OCR và nhận diện ảnh dùng OpenAI, ASR dùng Groq Whisper; thiếu API key tương ứng trả `503`. `label`, `invoice`, `photo/ingredients` và `asr` nhận `multipart/form-data`; `barcode` nhận query param.

**Ảnh sai loại:** `ocr/label`, `ocr/invoice` và `photo/ingredients` chạy một bước kiểm tra nhẹ trước khi gọi model chính. Mỗi endpoint chỉ nhận các loại ảnh trong bảng dưới; ảnh khác (ảnh người, phong cảnh, món đã nấu, tài liệu khác, ảnh trống/mờ, hoặc ảnh tủ lạnh gửi vào `ocr/*`) bị từ chối với `422` và không tốn lượt gọi model chính.

| Endpoint | Loại ảnh được nhận (`image_guard`) |
| :-- | :-- |
| `ocr/label` | `food_label`, `invoice` (giữ như hiện tại: hai endpoint OCR dùng chung pipeline) |
| `ocr/invoice` | `food_label`, `invoice` |
| `photo/ingredients` | `ingredients_photo` (tủ lạnh, khay/rổ đồ, nguyên liệu bày trên bàn), `food_label` (một gói thực phẩm chụp gần) |

```text
POST /extractions/ocr/label     (auth) multipart file=<image> -> ExtractionResponse
POST /extractions/ocr/invoice   (auth) multipart file=<image> -> InvoiceExtractionResponse
POST /extractions/photo/ingredients  (auth) multipart file=<image> -> IngredientPhotoExtractionResponse
POST /extractions/asr           (auth) multipart file=<audio> -> ExtractionResponse
POST /extractions/text          (auth) { "text": "<1..500 ký tự>" } -> ExtractionResponse   // smart parser cho chữ gõ tay, chỉ trả món đầu tiên
POST /extractions/barcode?barcode=<string>  (auth, không upload) -> BarcodeExtractionResponse
```

**`ExtractionResponse`** (label + asr):
```json
{
  "request_id": "uuid", "status": "SUCCEEDED|FAILED|PARTIAL", "provider": "string", "raw_text": "string",
  "fields": { "ingredient_name": "tên đã khớp smart parser", "raw_name": "tên gốc OCR/ASR", "master_ingredient_id": "uuid|null", "category": "nhóm thực phẩm|null", "quantity": null, "unit": null, "packaged_at": null, "expires_at": null },
  "confidence": { "ingredient_name": 0.9 }, "warnings": [], "persisted": false
}
```
`ingredient_name` là kết quả khớp của smart parser; `raw_name` là chuỗi gốc đọc được. `master_ingredient_id` là UUID nguyên liệu chuẩn trong `master_ingredients` (khớp qua `source_code`), `null` khi không khớp — FE gửi lại giá trị này ở `POST /inventory/batches` và dùng cho `/freshness/questions`. `category` là tên nhóm thực phẩm tiếng Việt (`ingredient_categories.name`) khi khớp catalog master ingredient, `null` khi không khớp, dùng để app auto-fill (không cho người dùng sửa tay). `quantity`/`unit` chỉ có khi số lượng thực sự được đọc từ ảnh/giọng nói (không điền số ước lượng). `packaged_at`/`expires_at` (ISO `YYYY-MM-DD`) chỉ có khi nhãn in ngày. Không trả `nutrition`, `freshness_guide`, `master_ingredient_code`, `is_staple`, `price`, `currency`, `barcode` — các thông tin đó do bước lưu kho/enrichment xử lý riêng.
**`InvoiceExtractionResponse.fields`:** `{ "line_items": [{ "name", "raw_name", "master_ingredient_id", "category", "quantity", "unit", "unit_price", "total_price" }], "total_amount", "currency", "invoice_date", "vendor_name" }`.
**`BarcodeExtractionResponse.fields`:** `{ "barcode", "product_name", "brand", "category", "ingredient_name", "quantity", "unit", "expires_at", "price", "currency" }` — không tìm thấy vẫn trả `200` với field rỗng, **không phải `404`**.

### `POST /extractions/photo/ingredients` — chụp nguyên liệu

Mỗi phần tử của `fields.line_items` có thể có `bounding_box` dạng `[x, y, width, height]` hoặc `null`. Tọa độ tính từ góc trên trái của ảnh sau khi xoay theo EXIF, theo tỷ lệ 0–1 trên từng trục. Nếu thiếu khung, người dùng vẫn có thể tự cắt ảnh. Khi gộp các món cùng mã, giữ một khung đại diện.

Sau khi duyệt, ứng dụng gửi ảnh thu nhỏ trong `media_url` của từng lô qua `POST /inventory/batches`. Dùng `data:image/jpeg;base64,...` tối đa 12.288 ký tự, kích thước tối đa 160 × 160 px. URL thông thường vẫn giới hạn 2.048 ký tự. Ảnh gốc không được gửi kèm lô.

Nhận một ảnh tủ lạnh, khay đồ hoặc nguyên liệu bày sẵn, trả danh sách các món **nhìn rõ** trong ảnh để người dùng duyệt rồi lưu kho. Giới hạn file giống `ocr/*`: `image/jpeg|png|webp`, tối đa `EXTRACTION_MAX_IMAGE_SIZE` (mặc định 5 MB). Độ phân giải gửi lên model do backend tự chọn theo kết quả đo ở việc 1.2; FE gửi ảnh trước khi cắt riêng từng món.

**`IngredientPhotoExtractionResponse`** (cùng envelope với các endpoint khác):
```json
{
  "request_id": "uuid",
  "status": "SUCCEEDED|PARTIAL|FAILED",
  "provider": "SWEEP_FOOD_AI",
  "raw_text": "",
  "fields": {
    "line_items": [
      {
        "name": "Rau muống",
        "raw_name": "rau muống",
        "master_ingredient_id": "uuid|null",
        "category": "Rau, quả, củ dùng làm rau|null",
        "quantity": null,
        "unit": null,
        "confidence": "HIGH|MEDIUM|LOW",
        "bounding_box": [0.05, 0.65, 0.30, 0.20],
        "note": "ngăn dưới, còn trong túi|null"
      },
      {
        "name": "Trứng gà",
        "raw_name": "trứng gà",
        "master_ingredient_id": "uuid",
        "category": "Trứng và sản phẩm chế biến",
        "quantity": 6,
        "unit": "PIECE",
        "confidence": "HIGH",
        "bounding_box": null,
        "note": null
      }
    ]
  },
  "confidence": {},
  "warnings": ["ITEMS_IN_OPAQUE_CONTAINERS", "LOW_CONFIDENCE_ITEMS"],
  "persisted": false
}
```

**Trường của `line_items[]`:**

| Trường | Kiểu | Ý nghĩa |
| :-- | :-- | :-- |
| `name` | string | Tên đã qua smart parser (tên chuẩn trong catalog nếu khớp, ngược lại là `raw_name` đã chuẩn hóa). |
| `raw_name` | string | Tên model đọc được, tiếng Việt, chữ thường. |
| `master_ingredient_id` | uuid \| null | Như `ExtractionResponse`. `null` khi smart parser không khớp catalog. |
| `category` | string \| null | Như `ExtractionResponse`. |
| `quantity` | number \| null | Chỉ có khi đếm được rõ số đơn vị nhìn thấy (6 quả trứng, 2 hộp sữa). **Không ước lượng khối lượng** từ ảnh, vì vậy không bao giờ trả `GRAM`/`KG`. |
| `unit` | `PIECE` \| `PACK` \| null | Đi cùng `quantity`; `null` khi `quantity` là `null`. |
| `confidence` | `HIGH` \| `MEDIUM` \| `LOW` | Mức chắc chắn của model về **tên món**. FE hiện nhãn "AI chưa chắc" khi là `LOW`. |
| `bounding_box` | number[4] \| null | Vùng ảnh đại diện của nguyên liệu trước khi chỉnh tay. |
| `note` | string \| null | Ghi chú ngắn tiếng Việt của model (vị trí, tình trạng bao bì), chỉ để hiển thị gợi ý; không lưu kho. |

`line_items` không có `unit_price`/`total_price` (ảnh không có giá). Không có `total_amount`, `currency`, `invoice_date`, `vendor_name`. `confidence` ở cấp envelope luôn là `{}` vì độ tin cậy nằm trên từng món. `raw_text` luôn là chuỗi rỗng.

**Quy tắc phía backend:**
- Chỉ liệt kê món nhìn rõ; không đoán đồ trong hộp kín, túi đục, hộp sữa/hũ không đọc được nhãn. Nếu ảnh có những vật như vậy, thêm warning `ITEMS_IN_OPAQUE_CONTAINERS` thay vì bịa món.
- Món đã nấu, đồ uống không phải nguyên liệu, gia vị đóng chai không nhận diện được không đưa vào `line_items`.
- Gộp các dòng trùng `master_ingredient_id` (hoặc trùng `name` khi không khớp catalog) thành một dòng: cộng `quantity` khi cùng `unit`, giữ `confidence` thấp nhất.
- Tối đa 30 dòng; vượt quá thì cắt, ưu tiên giữ dòng `HIGH`, và thêm `ITEMS_TRUNCATED`.
- Thứ tự dòng: `HIGH` → `MEDIUM` → `LOW`, trong cùng mức giữ thứ tự model trả.

**`status` và `warnings`:**

| Trường hợp | `status` | `warnings` |
| :-- | :-- | :-- |
| Có món, không có cảnh báo | `SUCCEEDED` | `[]` |
| Có món, có ít nhất một cảnh báo | `PARTIAL` | một hoặc nhiều mã bên dưới |
| Ảnh hợp lệ nhưng không nhận ra món nào | `FAILED` (HTTP `200`) | `["NO_ITEMS_EXTRACTED"]`, có thể kèm `ITEMS_IN_OPAQUE_CONTAINERS` |

| Mã warning | Ý nghĩa |
| :-- | :-- |
| `NO_ITEMS_EXTRACTED` | Không có món nào nhìn rõ. |
| `ITEMS_IN_OPAQUE_CONTAINERS` | Ảnh có hộp kín/túi đục chứa đồ không nhận ra; FE nhắc người dùng thêm tay. |
| `LOW_CONFIDENCE_ITEMS` | Có ít nhất một dòng `confidence = LOW`. |
| `UNMATCHED_ITEMS` | Có ít nhất một dòng `master_ingredient_id = null`. |
| `ITEMS_TRUNCATED` | Ảnh có hơn 30 món, danh sách đã bị cắt. |

**Lỗi:**

| HTTP | Khi nào |
| :-- | :-- |
| `401` | Thiếu hoặc sai access token. |
| `422` | Sai định dạng/quá dung lượng file, hoặc bộ lọc ảnh từ chối. `detail` bắt đầu bằng `"Image is not an ingredients photo: "` kèm lý do ngắn tiếng Việt. |
| `502` | Model trả dữ liệu không đọc được. |
| `503` | Thiếu cấu hình OpenAI. |
| `504` | Model quá thời gian. FE dùng `AppConstants.aiUploadReceiveTimeout` như các endpoint upload AI khác. |

**FE duyệt và lưu kho:**
- Dùng lại màn duyệt hóa đơn. Ẩn cột giá. `quantity = null` hiển thị ô trống, **không tự điền 1 hay `g`**.
- `POST /inventory/batches` bắt buộc `quantity > 0` và `unit`, nên dòng nào còn trống số lượng phải được người dùng nhập trước khi lưu; nút lưu báo rõ dòng nào còn thiếu.
- Dòng có `master_ingredient_id` gửi id đó. Dòng `null` chỉ lưu được nếu người dùng sửa tên tới khi khớp catalog (gửi `custom_name` vẫn có thể bị `422 INGREDIENT_NOT_SUPPORTED`), hoặc bỏ dòng.
- Lưu từng dòng như luồng hóa đơn (không có endpoint lưu hàng loạt). Món thiếu `expires_at` đi qua FreshCheck như các luồng quét khác.

**Thiếu hạn sử dụng → FreshCheck (luồng quét/nhập):** món có `master_ingredient_id` nhưng `expires_at == null` được hỏi dấu hiệu cảm quan ngay ở màn review, trước khi lưu kho.
```text
GET  /freshness/questions?master_ingredient_id=<uuid>  (auth) -> { kb_version, freshcheck_ingredient_id, archetype_id, questions, storage_guide }
POST /freshness/previews                               (auth) { master_ingredient_id, storage_mode, purchased_at?, answers?: { <axis>: <value> }, other_answers?: { <axis>: <description> } } -> FreshnessPreviewResponse
POST /freshness/batches/{batch_id}/assessment          (auth, Idempotency-Key) { purchased_at?, storage_mode?, answers?, other_answers? } -> FreshnessAssessmentResponse
```
`storage_guide` (KB 0.6.0) mang phạm vi `scope`, nguồn `source` và `url`, mô tả tiếng Việt theo `REFRIGERATED`, `FROZEN`, `DRY_SHELF`, và `prepared` nếu chỉ có mốc sau sơ chế. Thiếu khóa ngăn nghĩa là chưa có bằng chứng, không phải 0 ngày. `remind_<mode>` là khoảng lịch tùy chọn tính từ lúc mới mua (`P2D`, `P1W`, `P3M`); chỉ tạo nhắc sau khi người dùng xác nhận điều kiện, không phải kết quả đánh giá lô.
`/freshness/previews` **không ghi dữ liệu**; trả cùng các trường kết quả như assessment (`blocked`, `tier`, `score`, `remaining_hours_min/max`, `remaining_days_min/max`, `reasons_vi`, `storage_tips_vi`, `claims`, `rule_version`, `kb_version`, `freshcheck_ingredient_id`, `archetype_id`, `reason_code`) và `expires_at` = hạn ước tính sẽ được áp dụng (`null` khi không đủ cơ sở). Nguyên liệu không có mapping FreshCheck trả `MAPPING_UNAVAILABLE` — FE bỏ qua bước hỏi dấu hiệu, không báo lỗi. Sau khi người dùng bấm lưu, FE tạo batch (`POST /inventory/batches`) rồi gọi assessment với **cùng `answers`** để ghi hạn `ESTIMATED` và audit; hạn in trên nhãn (`MANUFACTURER`) không bao giờ bị ghi đè.
Khi thời gian bảo quản tham khảo dài hơn một tháng, hạn ước tính dùng mốc dự phòng 15 ngày từ lúc mua; thời gian đã trôi qua được trừ trước khi áp dụng điểm cảm quan và các giới hạn an toàn. Mốc dự phòng không thay thế thời gian hay điều kiện bảo quản của nguồn tham khảo.

### Đáp án cảm quan “Khác” trong FreshCheck

`other_answers` bổ sung mô tả tự nhập **cho một trục của nguyên liệu đã có mapping**;
không phải tên nguyên liệu tự nhập. Luồng chọn sẵn trong `answers` không thay đổi.
Các axis/value hợp lệ lấy từ `GET /freshness/questions`.

Mỗi mô tả chỉ đi cùng câu hỏi và các mốc điểm **của đúng trục đó**: hỏi màu thì
gửi thang điểm màu, hỏi đàn hồi thì gửi thang điểm đàn hồi. Không gửi toàn bộ rubric
hay các trục người dùng không nhập “Khác”; nhiều trục trong một request vẫn được
chấm riêng, không trộn thang điểm giữa các trục.

Ví dụ request preview cho rubric thịt tươi (thay UUID bằng ID catalog thực):

```json
{
  "master_ingredient_id": "00000000-0000-0000-0000-000000000001",
  "storage_mode": "REFRIGERATED",
  "answers": {"smell": "thom_tuoi"},
  "other_answers": {"color": "Hồng hơi nhạt, chưa nhạt đến mức của lựa chọn thứ hai"}
}
```

- Mỗi trục chỉ xuất hiện trong **một** trong hai map; tổng tối đa 20 đáp án.
- Tên trục không rỗng, tối đa 64 ký tự. Mô tả không rỗng, tối đa 500 ký tự;
  khoảng trắng đầu/cuối được loại bỏ. Trục lạ, giá trị chọn sẵn sai, mô tả rỗng,
  quá dài hoặc trùng trục bị từ chối `422` **trước khi gọi LLM**.
- Chỉ gọi LLM khi có `other_answers`. Một lượt gọi xử lý tất cả các trục tự nhập:
  kiểm tra liên quan, đủ thông tin và suy ra điểm theo câu hỏi/rubric do backend lấy
  từ KB đang active. Client không được gửi điểm hoặc thay rubric.
- Điểm mốc của một option là `10 × (1 − penalty)`. Điểm suy luận thuộc thang 0–10
  và, nếu không có hard-stop, phải nằm trong khoảng các mốc không hard-stop của trục.
  Không mặc định mọi mô tả “Khác” là điểm giữa.
- Điểm tổng dùng các hệ số nhân như luồng cũ: `10 × ∏(điểm_trục / 10)`.
  Dấu hiệu hard-stop vẫn chặn sử dụng, không được bù bằng điểm tốt ở trục khác.
  Hạn `MANUFACTURER` không bị sửa, nhưng không ngăn kết quả `blocked: true` khi
  có dấu hiệu hỏng. Rule hiện tại: `freshcheck-infer-v1.1`.

Preview và assessment bổ sung `other_answer_scores`; map rỗng nếu chỉ chọn đáp án
có sẵn. Ví dụ dưới đây minh họa cấu trúc, không phải điểm cố định cho từ “hồng”:

```json
{
  "other_answer_scores": {
    "color": {
      "score": 9.2,
      "hard_stop": false,
      "reason_vi": "Màu hơi nhạt hơn mốc hồng tươi."
    }
  }
}
```

`score` ở cấp kết quả vẫn là **điểm tổng**; `other_answer_scores[axis].score` là
điểm riêng của trục. Các điểm này là ước lượng cảm quan, không chứng nhận an toàn
thực phẩm và không thay thế hạn in trên nhãn.

**Lạc đề hoặc chưa đủ thông tin:** trả `422` với envelope lỗi chung (`detail` vẫn
là chuỗi), bổ sung `code` và danh sách `axes`. Không ghi assessment hay thay hạn:

```json
{
  "status_code": 422,
  "detail": "vui lòng trả lời liên quan tới câu hỏi",
  "path": "/api/freshness/previews",
  "code": "FRESHCHECK_OTHER_ANSWER_NEEDS_CLARIFICATION",
  "axes": [{
    "axis": "color",
    "reason": "irrelevant",
    "question_vi": "Màu sắc phần nạc và mỡ?",
    "message_vi": "vui lòng trả lời liên quan tới câu hỏi"
  }]
}
```

`reason` là `irrelevant` (lạc đề/sai trục) hoặc `unclear` (thiếu căn cứ).
FE hiển thị nguyên văn `message_vi` **bên dưới box nhập của trục tương ứng**.
Kiểm tra ngữ nghĩa này vẫn sử dụng token; chỉ các lỗi cấu trúc ở trên được chặn
không cần LLM. Không gọi một LLM riêng để kiểm tra liên quan.

**Lỗi provider:** `503 FRESHCHECK_LLM_UNAVAILABLE` khi thiếu cấu hình, không kết nối
được hoặc timeout; `502 FRESHCHECK_LLM_RESPONSE_INVALID` khi JSON/axis/điểm không hợp lệ.
Không tự retry trong service này và không dùng điểm mặc định khi LLM lỗi.
Tái sử dụng `OPENAI_API_KEY`, `OPENAI_BASE_URL`, `OPENAI_TIMEOUT_SECONDS`; model do
`OPENAI_FRESHCHECK_MODEL` quyết định (mặc định `gpt-4o`, tách khỏi `OPENAI_LLM_MODEL`
của smart parser); không cần thêm provider mới.

**Lưu và gửi lại:** khi tạo assessment, backend lưu `other_answers`,
`other_answer_scores` và model đã cấu hình trong `freshcheck_assessments.outcome`,
cùng KB/rule version hiện có; không cần migration. Gửi lại cùng batch và
`Idempotency-Key` trả kết quả bất biến, không gọi lại LLM. Khi sửa đáp án phải dùng
key mới. Preview không lưu nên preview và assessment là hai lượt suy luận độc lập;
điểm có thể khác nhau, không có cơ chế tái sử dụng preview trong contract này.
Khi tích hợp UI, gửi lại cả `answers` và `other_answers` cho assessment, không gửi
điểm preview làm dữ liệu đầu vào.


---

## 9. Devices & Notifications

Trạng thái thông báo được biểu diễn bằng trường `status`.

```text
POST   /users/me/devices                (auth) { fcm_token, platform: "ANDROID"|"IOS"|"WEB" } -> { device_id, platform, is_enabled, last_seen_at } (201)
DELETE /users/me/devices/{device_id}    (auth) -> 204   // theo device_id trả về ở trên, KHÔNG theo token
GET    /notifications                   (auth, ?limit=&before=) -> { items: [...], next_before }
PATCH  /notifications/{notification_id} (auth) { status: "READ"|"DISMISSED" } -> notification
```

Notification item:
```json
{
  "notification_id": "uuid", "inventory_batch_id": "uuid|null",
  "type": "EXPIRING_SOON|EXPIRES_TODAY|EXPIRED|LEFTOVER_REMINDER",
  "title": "string", "body": "string", "payload": {},
  "status": "UNREAD|READ|DISMISSED", "delivery_status": "PENDING|SENT|RETRYING|FAILED",
  "scheduled_at": "...|null", "sent_at": "...|null", "created_at": "..."
}
```
Notification chỉ được BE tạo tự động bởi job quét hạn hàng ngày (`notification_worker`) — không có endpoint nào để FE tự tạo notification cho chính mình.

---

## 10. Reports — `/reports`

`GET /reports/waste-reduction?period=week|month|year` yêu cầu Bearer token. `period` mặc định là `month`; giá trị khác trả 422 error envelope chung. Endpoint trả số liệu thật từ evidence snapshot, không dùng mock hoặc suy ngược hạn dùng hiện tại từ inventory batch.

`dishes_cooked` đếm các phiên COMPLETED của người dùng theo thời điểm hoàn tất trong kỳ, kể cả khi không trừ kho. Nếu server cũ thiếu trường này, ứng dụng ẩn số món.

Metric `near-expiry-v1` là **ước tính khối lượng nguyên liệu thô đã được dùng khi sắp hết hạn**. Một event chỉ được cộng khi là `COOKING_CONSUMPTION` đã snapshot lúc completion, batch là `RAW_INGREDIENT`, hạn dùng đã biết, chưa qua ngày hết hạn theo `Asia/Ho_Chi_Minh`, nằm trong warning window và unit là `GRAM` hoặc `KG`. `GRAM` chia 1000; `KG` giữ nguyên. Không quy đổi `ML`, `LITER`, `PIECE`, `PACK` hoặc `OTHER` khi chưa có density/mass. Không cộng leftover cooked food, manual consumption, discard hoặc ledger event khác.

Thứ tự lý do loại là: `COOKED_FOOD` → `UNKNOWN_EXPIRATION` → `EXPIRED` → `OUTSIDE_WARNING_WINDOW` → `UNSUPPORTED_UNIT`. Evidence vẫn được ghi cho event bị loại để phân biệt với lịch sử chưa có evidence. `warning_days` là cấu hình inventory hiện hành tại lúc completion; ngày hết hạn trùng ngày local của completion vẫn chưa bị xem là expired.

Kỳ luôn là kỳ lịch hiện tại theo `Asia/Ho_Chi_Minh`: tuần bắt đầu thứ Hai, tháng từ ngày 1, năm từ 01/01. Khoảng query là nửa mở `[period_start, period_end)`, với `period_end` là thời điểm request. `weekly_series` gom theo các tuần thứ Hai giao với kỳ, gồm số 0 cho mọi tuần đã bắt đầu chưa có event; `weekly_labels` là ngày Thứ Hai tương ứng và có thể nằm trước ngày đầu tháng/năm. Mọi kilogram công khai làm tròn `ROUND_HALF_UP` đến 0,001 kg sau khi cộng tổng. `top_saved_ingredients` lấy tối đa 5 identity theo kg giảm dần, phá hòa ổn định theo identity và hiển thị tên snapshot mới nhất trong kỳ; `total_saved_kg` vẫn là tổng của mọi ingredient hợp lệ, không chỉ top 5.

```json
GET /reports/waste-reduction?period=month
-> {
     "total_saved_kg": "1.601",
     "period": "month",
     "weekly_series": ["1.601"],
     "top_saved_ingredients": [
       { "name": "Cà chua", "saved_kg": "1.5" },
       { "name": "Rau bina", "saved_kg": "0.101" }
     ],
     "weekly_labels": ["2026-08-31"],
     "period_start": "2026-09-01T00:00:00+07:00",
     "period_end": "2026-09-03T12:00:00+07:00",
     "timezone": "Asia/Ho_Chi_Minh",
     "coverage": {
       "data_from": "2026-09-01T08:00:00Z",
       "missing_evidence_count": 2,
       "unsupported_unit_count": 1
     }
   }
```

Các giá trị kg là Decimal, nên client phải chấp nhận JSON number hoặc string Decimal. `coverage.data_from` là `consumed_at` evidence v1 sớm nhất của user, hoặc `null` khi chưa có evidence. `missing_evidence_count` là số negative `COOKING_CONSUMPTION` của session completed trong kỳ chưa có evidence v1. `unsupported_unit_count` đếm mọi event v1 trong kỳ có `mass_kg=null`, kể cả khi một lý do loại có priority cao hơn unsupported unit.

Ví dụ tính tay với warning window 3 ngày:

- Không có evidence: tổng 0, top rỗng, series vẫn có 0 cho các tuần đã bắt đầu và `data_from=null`.
- Dùng 500 GRAM raw, hết hạn cùng ngày hoặc sau 2 ngày: eligible, đóng góp 0,5 kg.
- Dùng raw KG nhưng hạn dùng ở ngày local trước completion: `EXPIRED`, không đóng góp.
- Dùng raw KG không có hạn: `UNKNOWN_EXPIRATION`, không đóng góp.
- Dùng raw LITER trong warning window: `UNSUPPORTED_UNIT`, `mass_kg=null`, không đóng góp.
- Dùng cooked leftover, dù có/không có hạn hoặc unit không đổi được: `COOKED_FOOD`, không đóng góp.

Màn Reports dùng `/reports/waste-reduction`. Lịch sử phiên nấu nằm ở `/cooking/history`; không có API báo cáo đọc trực tiếp bảng `ingredient_usage_history`.

---

## 11. Subscription — `/subscription`

Cả hai endpoint yêu cầu Bearer token. MVP luôn mở toàn bộ tính năng: không có payment, checkout, webhook, role change hoặc feature gating.

```json
GET /subscription
-> { "plan": "free", "expires_at": null }

POST /subscription/premium-interest
-> { "registered": true }
```

`GET /subscription` luôn trả `free/null`, kể cả user đã đăng ký quan tâm. `POST /subscription/premium-interest` không có business body, trả 200 chỉ sau khi persistence commit thành công. Mỗi user có tối đa một registration; retry/concurrent request giữ `registered_at` đầu tiên và vẫn trả `{ "registered": true }`. Registration không ghi vào `UserModel.preferences`, không đổi role/plan, và không cấp Premium.

---

## 12. Onboarding & Hồ sơ ăn uống — `/users/profile`

Hồ sơ ăn uống lưu trong cột JSONB `users.preferences`. Các màn hình liên quan hiển thị: *“Gợi ý tham khảo, không thay lời khuyên của bác sĩ”*.

### Cấu trúc chuẩn của hồ sơ ăn uống trong `users.preferences`

| Trường | Kiểu & Giá trị hợp lệ | Mặc định | Ghi chú |
|---|---|---|---|
| `household_size` | `int`, `1..10` | `4` | Nhân khẩu phần và định lượng nguyên liệu |
| `diet` | `"balanced"` \| `"high_protein"` \| `"low_calorie"` \| `"more_veg"` \| `"vegetarian"` | `"balanced"` | `"vegetarian"` là bộ lọc cứng (`an_chay`); 4 giá trị còn lại là ưu tiên xếp hạng. Tương thích ngược fallback đọc `dietary_preference` cũ nếu `diet` chưa có |
| `health_conditions` | `string[]` (không trùng) thuộc `nguoi_tieu_duong`, `nguoi_cao_huyet_ap`, `nguoi_benh_gout`, `nguoi_dau_da_day`, `an_kieng_keto_lowcarb` | `[]` | Bộ lọc cứng khớp trực tiếp `scenario_rules.py` |
| `allergies` | `string[]` (không trùng) thuộc `shellfish`, `fish`, `peanut`, `egg`, `dairy`, `soy`, `gluten`, `sesame` | `[]` | Bộ lọc cứng mới (ưu tiên loại nhầm hơn bỏ sót) |
| `disliked_ingredients` | `string[]` (tối đa 50 mục, mỗi mục trim không rỗng ≤ 100 ký tự, tự loại trùng không phân biệt hoa/thường) | `[]` | Bộ lọc cứng mới theo tên/nguyên liệu catalog |

### Quy trình Onboarding & Cài đặt phía Client:
1. **Onboarding bước 1 (Chế độ ăn):** khi sửa chế độ ăn, gửi bản vá có điều kiện bên dưới. Bản chờ trên thiết bị không đồng nghĩa với hồ sơ đã được máy chủ áp dụng.
2. **Onboarding bước 2 (Khởi tạo kho):** Giới thiệu 3 phương thức quét nhãn / giọng nói / thủ công.
3. **Cài đặt → Hồ sơ ăn uống / wizard:** dùng tài khoản và `preferences` gốc khi mở trình chỉnh sửa. Không lấy một bản mới ngay trước khi gửi để ghi đè xung đột.

### GET `/users/profile`

**Headers:** `Authorization: Bearer <token>`

**Response 200:**
```json
{
  "user_id": "uuid",
  "name": "Nguyen Van A",
  "phone": "+84912345678",
  "phone_verified_at": "2026-09-01T08:00:00Z",
  "email": "a@example.com",
  "email_verified_at": "2026-09-01T08:00:00Z",
  "preferences": {
    "locale": "vi",
    "onboarding_completed": true,
    "household_size": 2,
    "diet": "balanced",
    "health_conditions": ["nguoi_cao_huyet_ap", "nguoi_tieu_duong"],
    "allergies": ["shellfish", "peanut"],
    "disliked_ingredients": ["rau mùi"]
  }
}
```

### PATCH `/users/profile`

Cập nhật tên hoặc sở thích thông thường theo kiểu shallow merge, ví dụ `{"name":"An"}`. Endpoint cũ từ chối (`422`) mọi bản vá có `diet`, `dietary_preference`, `health_conditions`, `allergies` hoặc `disliked_ingredients`. Không gửi lại bản chờ qua endpoint này khi máy chủ cũ trả `404` cho endpoint mới.

Ảnh đại diện dùng `preferences.avatar_jpeg_base64`: chuỗi base64 chuẩn của JPEG tối đa 512 KiB và 512 × 512 pixel, hoặc `null` để xóa. Không dùng URL. Khi ghi khóa này qua `PATCH /users/profile`, bắt buộc gửi `expected_user_id` khớp tài khoản trong token; sai tài khoản trả `403`. Bản vá có điều kiện cũng kiểm tra ảnh và tài khoản như các sở thích khác.

### PATCH `/users/profile/conditional`

**Headers:** `Authorization: Bearer <token>`. `expected_user_id` là UUID của người tạo bản vá; `expected_preferences` là JSON thô đọc từ profile, không chèn mặc định cho khóa thiếu. `preferences` là các khóa cần thay đổi (ít nhất một khóa), không phải hồ sơ thay thế toàn bộ.

Ví dụ tài khoản mới có `preferences: {}`:
```json
{
  "expected_user_id": "12345678-1234-4123-8123-123456789abc",
  "expected_preferences": {},
  "preferences": {
    "household_size": 2,
    "diet": "vegetarian",
    "health_conditions": ["nguoi_cao_huyet_ap"],
    "allergies": ["shellfish", "peanut"],
    "disliked_ingredients": ["rau mùi"]
  }
}
```

| HTTP | Ý nghĩa |
|---|---|
| `200` | `UserProfileDTO` đã commit. Gửi lại sau khi mất phản hồi có thể thành công mà không ghi thêm nếu toàn bộ patch đã khớp và các khóa an toàn ngoài patch chưa đổi. |
| `403` | JWT không thuộc tài khoản dự kiến. Không ghi vào tài khoản hiện hành. |
| `409` | Dưới khóa dòng `users`, giá trị một khóa an toàn hoặc một khóa trong patch không còn khớp với bản đã đọc. Khóa thiếu khác `null`. Không ghi một phần; giữ bản chờ và cho người dùng đối chiếu. |
| `422` | Dữ liệu đầu vào sai (UUID/enum, định lượng hoặc dạng object/list, patch rỗng…). Không đánh dấu đã lưu. |

Máy khách chỉ thử lại với cùng điều kiện, trừ khi người dùng chọn áp dụng bản thiết bị sau khi xem bản máy chủ. Nếu có lần sửa thứ ba sau đối chiếu, phép ghi mới vẫn phải kiểm tra điều kiện. Cần nâng cấp đồng bộ máy khách cũ: endpoint cũ không còn cho sửa các trường an toàn.

## 13. Đánh giá ứng dụng — `/rating`

- `POST /rating?rating={value}`: người dùng đăng nhập gửi một đánh giá. `rating` là số hữu hạn từ 1 đến 5; body `{"feedback": "..."}` không bắt buộc. Thành công trả `201`. Mỗi lần gửi tạo một bản ghi.
- `GET /rating/admin/feedback?limit=20&offset=0`: admin xem danh sách phân trang, tổng số bản ghi và điểm trung bình. `limit` từ 1 đến 100, `offset` không âm.
- `GET /rating/admin/average`: admin xem điểm trung bình; `average_rating` là `null` nếu chưa có đánh giá.
