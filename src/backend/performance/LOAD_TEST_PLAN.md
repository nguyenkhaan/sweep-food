# Kế hoạch đo tải backend Sweep Food (K6)

> Tài liệu mô tả **các kịch bản sẽ đo** và **kiểu tải áp dụng cho từng kịch bản**.
> Script K6 tương ứng đặt trong `performance/scripts/`, kết quả lưu trong `performance/logs/`.
> **Hướng dẫn chạy từng bước: xem [`README.md`](README.md).**

---

## 1. Bối cảnh hệ thống

| Thành phần    | Cấu hình hiện tại                                                                                             | Ảnh hưởng tới đo tải                        |
| --------------- | ----------------------------------------------------------------------------------------------------------------- | ------------------------------------------------- |
| API             | FastAPI, **1 tiến trình uvicorn**, Render **Starter** (0.5 CPU, 512 MB RAM), Singapore              | CPU và RAM là giới hạn chính                 |
| Database        | Neon Postgres (pooler, `ap-southeast-1`), SQLAlchemy pool mặc định **5 + 10 overflow = 15 connection** | Hàng đợi chờ DB connection khi tải cao       |
| Redis           | Render Key Value                                                                                                  | OTP, rate limit, hàng đợi ARQ                  |
| Xác thực      | Mọi request có token đều **query bảng `users`** (`src/middleware/auth_middleware.py`)              | Endpoint nào cũng tốn ít nhất 1 lần gọi DB |
| Login / refresh | **Argon2id** `m=64 MB, t=3, p=4` (băm và so sánh), chạy trong threadpool                                | Rất tốn CPU, **mỗi lần tính cần ~64 MB RAM** → vài lần login đồng thời có thể chạm trần 512 MB |
| Recommendation  | LightGBM chạy trong threadpool, catalog cache trong RAM (kiểm tra lại mỗi 60s)                                | Endpoint tốn CPU nhất                           |

---

## 2. Quy ước chung

### 2.1. Các kiểu tải (load profile)

| Mã            | Kiểu                                                       | Hình dạng                                                    | Câu hỏi cần trả lời                                                        |
| -------------- | ----------------------------------------------------------- | -------------------------------------------------------------- | ------------------------------------------------------------------------------- |
| `SMOKE`      | Smoke test                                                  | 1–2 VU, 1 phút                                               | Script đúng chưa? API có chạy không?                                      |
| `LOAD`       | Average-load test                                           | Tăng dần → giữ ở mức bình thường → giảm             | Có đạt SLO ở tải bình thường không?                                    |
| `STRESS`     | Stress test                                                 | Tăng lên ×2, ×3 mức bình thường                        | Quá tải thì chậm dần hay sập?                                             |
| `SPIKE`      | Spike test                                                  | Tăng vọt trong vài giây → giảm                           | Chịu được tải đột biến không? Có tự hồi phục không?               |
| `SOAK`       | Soak / **Endurance** test (hai tên cùng một kiểu) | ~60% mức tối đa, giữ 1–4 giờ                             | Có rò rỉ RAM hoặc connection không? Có chậm dần theo thời gian không? |
| `BREAKPOINT` | Breakpoint / capacity test                                  | Tăng tuyến tính đến khi vượt ngưỡng (`abortOnFail`) | Giới hạn tối đa là bao nhiêu RPS?                                         |

> Với `STRESS`, `SPIKE` và `BREAKPOINT`, nên dùng **open model** (`ramping-arrival-rate`, `constant-arrival-rate`) để tải không tự giảm khi server chậm.

### 2.2. SLO mặc định (cấu hình thành `thresholds`)

| Nhóm endpoint                     | p95      | p99      | Tỉ lệ lỗi |
| ---------------------------------- | -------- | -------- | ------------ |
| Đọc (GET)                        | < 500 ms | < 1 s    | < 1%         |
| Ghi (POST/PUT/PATCH/DELETE)        | < 800 ms | < 1.5 s  | < 1%         |
| Recommendation, meal-plan proposal | < 2 s    | < 4 s    | < 1%         |
| Login / refresh                    | < 1.5 s  | < 3 s    | < 1%         |
| Health                             | < 100 ms | < 300 ms | 0%           |

Riêng `STRESS` và `BREAKPOINT` được phép vượt SLO, vì mục đích là tìm điểm gãy. Hai kiểu này dùng `abortOnFail` để dừng sớm.

### 2.3. Mức tải tham chiếu

Chưa có số liệu traffic thật, nên tạm dùng các giá trị sau. **Cập nhật lại sau khi chạy `BREAKPOINT` của kịch bản S7.**

| Ký hiệu      | Ý nghĩa                                    | Giá trị khởi đầu    |
| -------------- | -------------------------------------------- | ------------------------ |
| `NORMAL_RATE` | Tải bình thường của S7, đơn vị **journey/giây** (1 journey ≈ 5–12 request) | 2 journey/s (≈ 10–15 RPS) |
| `PEAK`        | Tải giờ cao điểm                                                        | ×2 `NORMAL_RATE`          |
| `MAX_RATE`    | Mức journey/s cuối cùng còn đạt SLO ở S7 `BREAKPOINT`                    | *(điền sau khi đo)*       |

> Truyền bằng `-e NORMAL_RATE=<số>` (hoặc biến môi trường `NORMAL_RATE` khi dùng `run.sh`).

### 2.4. Nguyên tắc an toàn

1. **Không chạy trên production có người dùng thật.** Dùng môi trường staging: Render service cùng gói Starter, cộng **Neon branch riêng**.
2. Seed **200 tài khoản test** bằng `performance/seed/seed_loadtest.sql` (mỗi tài khoản có 30 lô nguyên liệu, 10 thông báo, 1 shopping list). File chạy lại được nhiều lần và luôn đưa dữ liệu về trạng thái ban đầu.
3. **Đăng nhập trong `setup()`** rồi tái sử dụng access token. Chỉ kịch bản S1 mới đo login.
4. **Không load test** các endpoint gọi dịch vụ trả phí hoặc gửi tin thật (xem mục 4).
5. Warm-up 1–2 phút trước khi tính số liệu, để Neon thoát cold start và catalog được nạp vào cache.
6. Trong lúc chạy, theo dõi song song **Render Metrics** (CPU, RAM) và **Neon Monitoring** (connections, query time).

---

## 3. Các kịch bản

### Tổng quan: kịch bản × kiểu tải

| Kịch bản                                      | Loại         | SMOKE | LOAD | STRESS | SPIKE | SOAK | BREAKPOINT |
| ----------------------------------------------- | ------------- | :---: | :--: | :----: | :---: | :--: | :--------: |
| S0. Health baseline                             | 1 endpoint    |  ✅  |  –  |   ✅   |  –  |  –  |     ✅     |
| S1. Đăng nhập & refresh token                | 1–2 endpoint |  ✅  |  ✅  |   –   |  ✅  |  –  |     ✅     |
| S2. Gợi ý món ăn (recommendation)           | 1 endpoint    |  ✅  |  ✅  |   ✅   |  –  |  ⚪  |     ✅     |
| S3. Khám phá công thức                      | Journey       |  ✅  |  ✅  |   ✅   |  –  |  –  |     –     |
| S4. Quản lý tủ bếp (inventory)              | Journey       |  ✅  |  ✅  |   ✅   |  –  |  –  |     –     |
| S5. Đi chợ (shopping list)                    | Journey       |  ✅  |  ✅  |   –   |  ✅  |  –  |     –     |
| S6. Lên thực đơn → nấu ăn                | Journey       |  ✅  |  ✅  |   ✅   |  –  |  –  |     –     |
| S7. **Tải tổng hợp giống production** | Mixed         |  ✅  |  ✅  |   ✅   |  ✅  |  ✅  |     ✅     |
| S8. Mở app hàng loạt sau push notification   | Journey       |  ✅  |  –  |   –   |  ✅  |  –  |     –     |

✅ = cần chạy · ⚪ = tùy chọn · – = không cần

---

### S0. Health baseline

- **Loại:** đo một endpoint.
- **Mục tiêu:** biết giới hạn thuần của uvicorn, mạng và proxy Render khi **không có DB**. Đây là mốc để so sánh các kịch bản khác.
- **Endpoint:** `GET /api/health/liveness`
- **Dữ liệu cần:** không có.

| Kiểu tải     | Cấu hình                                                         | Theo dõi                      |
| -------------- | ------------------------------------------------------------------ | ------------------------------ |
| `SMOKE`      | 1 VU, 30s                                                          | Status 200                     |
| `STRESS`     | `ramping-arrival-rate` 10 → 200 RPS trong 5 phút               | p95, CPU                       |
| `BREAKPOINT` | 10 → 500 RPS tuyến tính, dừng khi p95 > 300 ms hoặc lỗi > 1% | RPS tối đa của server rỗng |

---

### S1. Đăng nhập & refresh token

- **Loại:** đo endpoint riêng lẻ.
- **Mục tiêu:** đo chi phí CPU của **Argon2**, và biết hệ thống chịu được bao nhiêu lượt đăng nhập mỗi giây.
- **Endpoint (mỗi vòng lặp):**
  - `POST /api/auth/login` (body: `phone`, `password`)
  - `POST /api/auth/token/refresh` (body: `refresh_token`)
  - `POST /api/auth/logout` (thu hồi session vừa tạo)
- **Dữ liệu cần:** 200 tài khoản test, xoay vòng theo từng vòng lặp.
- **Lưu ý:** một vòng lặp tính Argon2 **4 lần** (so khớp mật khẩu, băm refresh token, so khớp khi refresh, so khớp khi logout). Vì vậy "1 vòng/giây" ≈ 4 phép Argon2/giây, mỗi phép cần ~64 MB RAM. Profile `load` mặc định 1 vòng/giây, đổi bằng `-e RATE=<số>`.

| Kiểu tải     | Cấu hình                                       | Theo dõi                                                                     |
| -------------- | ------------------------------------------------ | ----------------------------------------------------------------------------- |
| `SMOKE`      | 1 VU, 5 lần login + refresh                     | Response có `access_token`, `refresh_token`                              |
| `LOAD`       | `constant-arrival-rate` 1 vòng/s, 5 phút      | p95 < 1.5s, CPU, **RAM**                                                      |
| `SPIKE`      | 1 → 20 vòng/s trong 10s, giữ 30s, về 1 vòng/s và quan sát 1 phút | Có lỗi 5xx, timeout hoặc OOM restart không? Bao lâu thì p95 về lại bình thường? |
| `BREAKPOINT` | 1 → 30 login/s tuyến tính                     | Số login/s tối đa trước khi CPU đạt 100%                               |

---

### S2. Gợi ý món ăn (recommendation)

- **Loại:** đo một endpoint.
- **Mục tiêu:** endpoint nặng CPU nhất (LightGBM). Cần biết số RPS tối đa trên 0.5 CPU.
- **Endpoint:** `POST /api/recommendations`
- **Body mẫu** (`RecommendationRequestDTO`):
  ```json
  {
    "items": [
      { "name": "thịt heo", "quantity_g": 500, "hours_to_expire": 24 },
      { "name": "cà chua", "quantity_g": 300, "hours_to_expire": 48 },
      { "name": "trứng gà", "quantity_g": 200 }
    ],
    "household_size": 4,
    "scenario_type": "custom"
  }
  ```
- **Dữ liệu cần:** 12 bộ pantry khác nhau (`scripts/lib/data.js`, tên và mã nguyên liệu lấy từ catalog thật), gồm loại ít món, nhiều món và có món sắp hết hạn, để tránh kết quả "đẹp" do luôn gửi cùng một input. Backend còn tự gộp thêm tồn kho đã lưu của user (30 lô seed).

| Kiểu tải     | Cấu hình                                | Theo dõi                                        |
| -------------- | ----------------------------------------- | ------------------------------------------------ |
| `SMOKE`      | 1 VU, 10 request                          | Status 200, `items` không rỗng               |
| `LOAD`       | `constant-arrival-rate` 2 RPS, 10 phút | p95 < 2s, giá trị `timings` trong response   |
| `STRESS`     | 2 → 10 RPS, mỗi bậc giữ 2 phút       | CPU, p95 tăng ra sao, lỗi 503/504              |
| `SOAK` ⚪    | 1 RPS trong 1 giờ                        | RAM có tăng dần không (engine/catalog cache) |
| `BREAKPOINT` | 1 → 20 RPS tuyến tính                  | RPS tối đa                                     |

---

### S3. Khám phá công thức

- **Loại:** user journey, chủ yếu đọc.
- **Mục tiêu:** luồng người dùng lướt và xem công thức.
- **Luồng:**
  1. `GET /api/recipes?page=1..5&per_page=20`, hoặc 40% số lần là tìm kiếm `GET /api/recipes?q=<từ khóa>`
  2. *(nghỉ 2–4s)* `GET /api/recipes/{recipe_id}` (chọn ngẫu nhiên từ kết quả bước 1)
  3. `GET /api/ingredients?q=<từ khóa>` (tìm nguyên liệu)
  4. *(30% số lần)* `PUT /api/recipes/{recipe_id}/favorite` → `GET /api/favorite-recipes` → *(50%)* `DELETE /api/recipes/{recipe_id}/favorite`
- **Dữ liệu cần:** catalog công thức đã seed, token người dùng.

| Kiểu tải | Cấu hình                                                           | Theo dõi                                                 |
| ---------- | -------------------------------------------------------------------- | --------------------------------------------------------- |
| `SMOKE`  | 1 VU, 1 phút                                                        | Các bước đều trả 2xx                                |
| `LOAD`   | `ramping-vus` 0 → 30 VU (2 phút), giữ 10 phút, giảm (1 phút) | p95 đọc < 500 ms                                        |
| `STRESS` | 0 → 100 VU theo bậc 30 / 60 / 100, mỗi bậc giữ 3 phút          | DB connection (giới hạn 15), lỗi `QueuePool timeout` |

---

### S4. Quản lý tủ bếp (inventory)

- **Loại:** user journey, đọc và ghi.
- **Mục tiêu:** luồng quan trọng nhất của app, có transaction ghi và ledger.
- **Luồng:**
  1. `GET /api/inventory/summary`
  2. `GET /api/inventory/batches`
  3. *(nghỉ 2s)* `POST /api/inventory/batches` (thêm một lô nguyên liệu)
  4. `GET /api/inventory/batches/{batch_id}`
  5. `POST /api/inventory/batches/{batch_id}/consume` (dùng một phần)
  6. *(20%)* `PATCH /api/inventory/batches/{batch_id}`
  7. *(20%)* `GET /api/inventory/ledger`, `GET /api/inventory/waste`
  8. `DELETE /api/inventory/batches/{batch_id}` (dọn dữ liệu do test tạo ra)
- **Dữ liệu cần:** mỗi tài khoản test có sẵn 20–50 batch, để `summary` và `batches` có kích thước giống thực tế.

| Kiểu tải | Cấu hình                 | Theo dõi                                                 |
| ---------- | -------------------------- | --------------------------------------------------------- |
| `SMOKE`  | 1 VU, 1 phút              | Luồng chạy trọn vẹn, dữ liệu được dọn sạch     |
| `LOAD`   | 0 → 30 VU, giữ 10 phút  | p95 đọc < 500 ms, ghi < 800 ms                          |
| `STRESS` | 30 / 60 / 100 VU theo bậc | Lock và deadlock DB, lỗi 409/500, query time trên Neon |

---

### S5. Đi chợ (shopping list)

- **Loại:** user journey, nhiều thao tác ghi nhỏ và liên tiếp (tick món).
- **Luồng:**
  1. `PUT /api/shopping-lists/active` (lấy hoặc tạo giỏ đang mở)
  2. `POST /api/shopping-lists/{list_id}/items` (thêm 3–5 món, cách nhau 0.5–1.5s)
  3. `PATCH /api/shopping-lists/{list_id}/items/{item_id}` (sửa số lượng)
  4. `PUT /api/shopping-lists/{list_id}/selection` `pick` → `unpick` (chọn món trong siêu thị)
  5. `GET /api/shopping-lists/active`
  6. `DELETE /api/shopping-lists/{list_id}/items/{item_id}` (dọn dữ liệu)
- **Dữ liệu cần:** mỗi tài khoản test có một shopping list active.

| Kiểu tải | Cấu hình                                                                | Theo dõi                                    |
| ---------- | ------------------------------------------------------------------------- | -------------------------------------------- |
| `SMOKE`  | 1 VU, 1 phút                                                             | 2xx, dữ liệu sau khi test vẫn đúng      |
| `LOAD`   | 0 → 30 VU, giữ 10 phút                                                 | p95 ghi < 800 ms                             |
| `SPIKE`  | 5 → 80 VU trong 10s, giữ 1 phút (mô phỏng giờ đi chợ cuối tuần) | Lỗi trong lúc spike, thời gian hồi phục |

---

### S6. Lên thực đơn → nấu ăn

- **Loại:** user journey dài, có endpoint nặng.
- **Luồng:**
  1. `POST /api/recommendations`
  2. `POST /api/meal-plans/proposals`
  3. `POST /api/meal-plans` (tạo thực đơn) → `POST /api/meal-plans/{id}/items` (món từ proposal)
  4. `POST /api/shopping-lists/generate` (body: `meal_plan_id`)
  5. `POST /api/cooking/recipe-availability`, sau đó `POST /api/cooking/preview`
  6. `POST /api/cooking/sessions`, sau đó `POST /api/cooking/sessions/{id}/complete` với `CUSTOM` + đúng các lô mà preview đề xuất (luôn đi qua nhánh khóa lô FEFO và ghi ledger)
  7. `GET /api/cooking/history`
- **Lưu ý:** bước 6 trừ tồn kho thật. Lô seed có số lượng lớn (3–5 kg) nên chạy lâu vẫn không cạn; chạy lại seed để khôi phục. Từ migration `b83f21d9c604`, một bữa được phép có nhiều món nên các vòng lặp không đụng ràng buộc unique.

| Kiểu tải | Cấu hình                | Theo dõi                                                   |
| ---------- | ------------------------- | ----------------------------------------------------------- |
| `SMOKE`  | 1 VU, 3 vòng             | Toàn bộ chuỗi chạy thành công                         |
| `LOAD`   | 0 → 10 VU, giữ 10 phút | p95 từng bước, đặc biệt proposals và recommendations |
| `STRESS` | 10 / 20 / 40 VU theo bậc | CPU, các bước nặng có kéo chậm bước nhẹ không    |

---

### S7. Tải tổng hợp giống production ⭐ (kịch bản chính)

- **Loại:** mixed workload. Gồm nhiều `scenario` K6 chạy song song, dùng lại các hàm journey của S2–S6.
- **Mục tiêu:** đưa ra **con số năng lực thật**: hệ thống chịu được bao nhiêu RPS hoặc người dùng đồng thời mà vẫn đạt SLO.
- **Tỉ lệ traffic đề xuất** (chỉnh lại khi có analytics thật):

| Thành phần                                                    | Tỉ lệ |
| --------------------------------------------------------------- | ------- |
| S4. Tủ bếp                                                    | 35%     |
| S3. Công thức                                                 | 25%     |
| S5. Đi chợ                                                    | 20%     |
| S2. Recommendation                                              | 10%     |
| S6. Thực đơn → nấu                                         | 5%      |
| Thông báo (`GET /api/notifications`, `GET /api/users/me`) | 5%      |

| Kiểu tải           | Cấu hình                                                                             | Theo dõi                                                     |
| -------------------- | -------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| `SMOKE`            | 1 VU mỗi thành phần, 2 phút                                                        | Tất cả `check` đều pass                                 |
| `LOAD`             | Tăng lên `NORMAL_RATE` (2 phút), giữ 15 phút, giảm                             | Mọi threshold trong mục 2.2                                 |
| `STRESS`           | `NORMAL_RATE` → ×2 → ×3, mỗi bậc giữ 5 phút                                  | Tài nguyên nào hết trước (CPU, DB pool, RAM)            |
| `SPIKE`            | `NORMAL_RATE` → ×5 trong 10s, giữ 1 phút, về lại `NORMAL_RATE` trong 3 phút | Thời gian hồi phục, service có bị Render restart không  |
| `SOAK` / Endurance | `NORMAL_RATE` = 60% `MAX_RATE`, **2 giờ** (`SOAK_DURATION`)                 | RAM tăng dần? Số connection Neon? p95 cuối so với đầu? |
| `BREAKPOINT`       | ×0.5 → ×20 `NORMAL_RATE` tuyến tính trong 20 phút, dừng khi p95 vượt SLO hoặc lỗi > 5% | **Xác định `MAX_RATE`**                       |

---

### S8. Mở app hàng loạt sau push notification

- **Loại:** user journey ngắn, tải dồn vào một thời điểm.
- **Bối cảnh:** worker gửi cảnh báo hết hạn khoảng 8h sáng (`expiration_scan_job`), sau đó nhiều người cùng mở app.
- **Luồng:**
  1. `GET /api/users/me`
  2. `GET /api/notifications`
  3. `PATCH /api/notifications/{notification_id}` (đánh dấu đã đọc)
  4. `GET /api/inventory/summary`
  5. `GET /api/inventory/batches`

| Kiểu tải | Cấu hình                                                          | Theo dõi                                               |
| ---------- | ------------------------------------------------------------------- | ------------------------------------------------------- |
| `SMOKE`  | 1 VU                                                                | 2xx                                                     |
| `SPIKE`  | 100 VU (`SPIKE_VUS`) bắt đầu cùng lúc, mỗi VU chạy 1 vòng (`per-vu-iterations`) | p95, lỗi, thời gian để toàn bộ request hoàn tất |

> Chạy lại `seed_loadtest.sql` trước mỗi lần chạy S8 để thông báo trở về `UNREAD`.

---

## 4. Loại khỏi load test

| Endpoint                                                                                                                                  | Lý do                                                                      | Cách xử lý                                                          |
| ----------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| `/api/extractions/*` (photo, OCR, ASR, text, barcode)                                                                                   | Gọi OpenAI/Groq: **tốn tiền**, bị rate limit phía nhà cung cấp | Chỉ `SMOKE` 1 VU. Nếu muốn test tải, trỏ provider sang WireMock |
| `POST /api/freshness/batches/{id}/assessment`                                                                                           | Gọi OpenAI                                                                 | Như trên                                                             |
| `/api/auth/register`, `/register/resend-otp`, `/password/reset`, `/password/change`, `/users/me/email/*`, `/users/me/phone/*` | Gửi OTP qua SMS/email thật, có rate limit theo IP (sẽ nhận 429)        | Không test tải. Chỉ kiểm thử chức năng                          |
| `/api/send-notification`, `/api/send-web-notification`                                                                                | Gửi push thật qua FCM                                                     | Không test                                                            |
| `/api/health/error`, `/test-*`                                                                                                        | Endpoint debug                                                              | Không test                                                            |
| `/api/admin/*`, `/api/rating/admin/*`                                                                                                 | Ít dùng, chỉ dành cho admin                                             | Không test                                                            |

---

## 5. Thứ tự thực hiện

1. Chuẩn bị staging, Neon branch, seed tài khoản và dữ liệu.
2. `SMOKE` toàn bộ S0 → S8, sửa script cho tới khi tất cả pass.
3. S0 `BREAKPOINT`: lấy mốc giới hạn của server rỗng.
4. S1 và S2 (`LOAD`, `STRESS`, `BREAKPOINT`): biết giới hạn của các điểm nặng CPU.
5. S3 → S6 `LOAD`: kiểm tra từng luồng nghiệp vụ.
6. S7 `BREAKPOINT`: xác định `MAX_RATE`, cập nhật mục 2.3.
7. S7 `LOAD`, `STRESS` và `SPIKE`, cộng S5 và S8 `SPIKE`.
8. S7 `SOAK`: chạy cuối cùng, vì tốn thời gian nhất.
9. Tối ưu (pool size, cache user trong Redis, thêm worker, nâng gói Render, …) rồi **chạy lại đúng bài test cũ** để so sánh trước và sau.

---

## 6. Kết quả

Mỗi lần chạy bằng `run.sh` sinh ra hai file trong `performance/logs/<profile>_test/` (`smoke_test/`, `load_test/`, `stress_test/`, `spike_test/`, `soak_test/`, `breakpoint_test/`):

| File | Nội dung |
|---|---|
| `<UTC>_<kịch bản>_<profile>[_<label>].json` | Số liệu k6: tổng quan, theo nhóm (`by_kind`), **theo từng endpoint** (`by_endpoint`), kết quả threshold, checks, metric gốc |
| `<UTC>_<kịch bản>_<profile>[_<label>].notes.md` | Mẫu để **bạn tự điền** số liệu phía server: CPU/RAM Render, connection Neon, log lỗi |

Hai file này là đầu vào để viết báo cáo (Giai đoạn 3).

---

## 7. Cấu trúc thư mục

```
performance/
  LOAD_TEST_PLAN.md            ← tài liệu này
  README.md                    ← hướng dẫn chạy từng bước
  run.sh                       ← chạy 1 kịch bản + tạo file ghi chú
  seed/
    seed_loadtest.sql          ← Giai đoạn 1: seed dữ liệu test (chạy lại được)
  scripts/
    lib/
      config.js                ← BASE_URL, PROFILE, SLO → thresholds
      http.js                  ← request() gắn tag, check status, Idempotency-Key
      auth.js                  ← login trong setup(), tự refresh token, chia nhóm user
      data.js                  ← pantry, từ khóa tìm kiếm
      journeys.js              ← hành trình S0–S8 (dùng lại trong S7)
      summary.js               ← ghi file kết quả JSON
    s0_health.js … s8_notification_spike.js
  logs/                        ← Giai đoạn 2: kết quả, mỗi kiểu tải một thư mục
    smoke_test/  load_test/  stress_test/  spike_test/  soak_test/  breakpoint_test/
```
