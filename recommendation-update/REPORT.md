# Báo cáo Triển khai & Hướng dẫn Hoàn tất 100% (`recommendation-update`)

- **Nhánh hiện tại:** `feat/freshcheck-visual-flow`
- **Phạm vi:** Cá nhân hóa 3 tầng (`FIT` / `ADAPTABLE` / `CONFLICT`), bổ sung bệnh nền thứ 6 (`nguoi_soi_than`), **Ăn chay linh hoạt**, Profile Re-ranking, LTR ↔ CP-SAT Dispatch Routing, `CulinaryAdaptationCard` (read-only), và kiểm thử QA/QC.
- **Quyết định sản phẩm đã chốt & áp dụng:**
  - **D1:** Thêm `nguoi_soi_than` (Người sỏi thận) xuyên suốt BE (`VALID_HEALTH_CONDITIONS`), AI Rule Registry, và FE (`HealthCondition.kidneyStone`, `health_kidney_stone.webp`, `l10n`, `MockApiClient`).
  - **D2:** Bật **Ăn chay linh hoạt** mặc định (`allow_vegetarian_seasoning_swap = True`) và hiển thị mô tả trực tiếp trên form cá nhân hóa (`_StepDietAndHealth`).
  - **D3:** Hiển thị `CulinaryAdaptationCard` dạng **thẻ hướng dẫn chỉ đọc (read-only)** trên `DishDetailScreen`, giữ nguyên lượng trừ kho và danh sách mua sắm.

---

## 1. Danh sách Commit đã thực hiện (11 commits)

| Commit | Nội dung chính | File trọng yếu |
|---|---|---|
| `7f83ed2` | Thiết kế Research, Spec & Plan | `recommendation-update/{RESEARCH,SPEC,PLAN}.md` |
| `7466d8f` | Rule 3 tầng, `nguoi_soi_than`, sửa false-positive nấm/thịt chay & ăn chay linh hoạt | `AI/recommendation/culinary_adaptations.py`, `restriction_decisions.py`, `scenario_rules.py`, `src/module/user/nutrition_profile.py` |
| `4de9778` | Profile Re-ranker, Dispatch Router (`KG`/`LITER`/`None`, Stratified `K=64`), CP-SAT milli-unit + Warm-Start Hint (`1.5s`) | `AI/recommendation/profile_reranker.py`, `dispatch_router.py`, `engine.py`, `AI/meal_planning/optimizer.py` |
| `e602d9a` | Nối `profile_context`, `personalization_tier`, `adaptations`, `fit_reasons` vào API & cập nhật contract | `src/module/recommendations/*`, `src/module/meal_plans/*`, `src/module/safety_dto.py`, `docs/api-contract.md` |
| `16ada53` | Thêm `HealthCondition.kidneyStone`, icon 3D, mô tả ăn chay linh hoạt, `CulinaryAdaptationCard` & widget tests | `nutrition_profile.dart`, `stage1_onboarding_flow_screen.dart`, `culinary_adaptation_card.dart`, `dish_detail_screen.dart`, `app_{vi,en}.arb` |
| `b24b7d6` | Script smoke QA/QC E2E nội bộ (`R1–R16`, SLA Route A/C) | `src/backend/scripts/smoke_recommendation_update.py` |
| `acb0a3a` | Cập nhật `MockApiClient` phát `personalization_tier` & `adaptations` cho 6 bệnh nền + ăn chay linh hoạt | `src/frontend/lib/core/network/mock_api_client.dart`, `test/unit/personalization/mock_personalization_adaptations_test.dart` |
| `1a4344e` | Sắp xếp lại import theo `ruff` | `src/module/meal_plans/meal_plan_{dependency,router}.py` |
| `8114d45` | Audit phân bố 3 tầng & benchmark latency trên **1.075 món thật** | `src/backend/scripts/audit_real_catalog_personalization.py` |
| `58f3981` | Overlay Docker bind-mount 15 file backend mới + script HTTP E2E | `local-test/compose.recommendation-update.yaml`, `src/backend/scripts/e2e_local_backend_http.py` |
| `b6e5cd4` | Sửa runner unit test `mock_personalization_adaptations_test.dart` | `src/frontend/test/unit/personalization/mock_personalization_adaptations_test.dart` |

---

## 2. Kết quả Kiểm thử QA/QC & Benchmark thực tế

- **Backend `pytest` (11 file test Phase 1–3):** `188 passed in 8.57s`.
- **Backend `ruff check`:** Sạch trên các module AI & API chính.
- **QA/QC Smoke (`scripts/smoke_recommendation_update.py`):** `Route A = 11.3 ms (< 150 ms)`, `Route C = 1518.1 ms (< 2000 ms)`, `status = FEASIBLE`, `items = 14`.
- **Audit Catalog 1.075 món thật (`scripts/audit_real_catalog_personalization.py` + `lgbm_contextual.txt`):**

| Hồ sơ | FIT | ADAPTABLE | CONFLICT |
|---|---:|---:|---:|
| `nguoi_tieu_duong` | 584 (54.3%) | 415 (38.6%) | 76 (7.1%) |
| `nguoi_cao_huyet_ap` | 231 (21.5%) | 715 (66.5%) | 129 (12.0%) |
| `nguoi_benh_gout` | 637 (59.3%) | 0 (0.0%) | 438 (40.7%) |
| `nguoi_dau_da_day` | 272 (25.3%) | 365 (34.0%) | 438 (40.7%) |
| `an_kieng_keto_lowcarb` | 344 (32.0%) | 274 (25.5%) | 457 (42.5%) |
| `nguoi_soi_than` | 216 (20.1%) | 655 (60.9%) | 204 (19.0%) |
| `an_chay` (linh hoạt) | 0 (0.0%) | 14 (1.3%) | 1061 (98.7%) |
| `tieu_duong + shellfish` | 507 (47.2%) | 337 (31.3%) | 231 (21.5%) |

- **Độ trễ thật trên 1.075 món:**
  - **Route A (LightGBM):** `p50 = 45.2 ms`, `max = 46.1 ms` (đạt SLA `< 150 ms`).
  - **Route C (Stratified `K=64`, CP-SAT 7 ngày):** `p50 = 1691.5 ms`, `max = 1707.3 ms`, `status = FEASIBLE`, `items = 14`.
- **Frontend:**
  - `flutter analyze` sạch trên 10 file Phase 4.
  - `flutter test` (`test/unit/personalization`, `test/widget/personalization`, `test/widget/home`, `test/widget/dishes/culinary_adaptation_card_test.dart`): `29/29` passed + `mock_personalization_adaptations_test.dart` (`1/1` passed).
  - Đã build `app-debug.apk` thành công và cài lên `emulator-5554` (`Success`).

---

## 3. Những điểm tồn đọng / Chưa xác minh runtime

1. **Chưa chạy Live HTTP E2E qua Docker local backend (`127.0.0.1:4000/api`)** vì Docker Desktop không khởi động kịp trong 60s.
2. **Chưa kiểm tra trực quan (Visual QA) trên Android Emulator** (APK đã cài xong; cần chạy qua `flutter run -d emulator-5554` thay vì `am start`).
3. **2 cảnh báo lint nhỏ:**
   - `src/backend/scripts/e2e_local_backend_http.py:65`: `ruff` `DTZ011` (`date.today()` → nên dùng `datetime.now(UTC).date()`).
   - `src/frontend/lib/core/network/mock_api_client.dart` (dòng 1733, 1738, 1742): `info` `prefer_const_constructors`.
4. **Phát hiện dữ liệu catalog 1.075 món:** `an_chay (flexible)` hiện chỉ có `14` món `ADAPTABLE` (`1.3%`) và `0` món `FIT` — cần rà soát lại phân loại nguyên liệu `< 10g` (tránh gắn nhầm gia vị/nước dùng thành `core`) và bổ sung/duyệt món chay trong catalog.

---

## 4. Hướng dẫn từng bước để hoàn thành 100% công việc

### Bước A (5 phút) — Sửa 2 cảnh báo lint nhỏ
- Trong `src/backend/scripts/e2e_local_backend_http.py`, đổi `date.today().isoformat()` thành `datetime.now(UTC).date().isoformat()`.
- Trong `src/frontend/lib/core/network/mock_api_client.dart` (dòng 1733, 1738, 1742), thêm `const` vào constructor theo gợi ý `prefer_const_constructors`.

### Bước B (10–15 phút) — Chạy Live HTTP E2E trên Local Backend (Docker)
Mở **Docker Desktop** và đợi icon ổn định, sau đó chạy từ gốc repo:
```powershell
$env:SWEEPFOOD_ROOT = (Get-Location).Path
$local = "$env:LOCALAPPDATA\SweepFood\local-backend"
docker compose -p sweepfood-local -f "$local\compose.yaml" -f local-test/compose.recommendation-update.yaml up -d --wait
Invoke-RestMethod http://127.0.0.1:4000/api/health/ai
```
Khi `/api/health/ai` trả `ready`, chạy HTTP E2E:
```powershell
cd src/backend
.\.venv\Scripts\python.exe scripts/e2e_local_backend_http.py
```
**Tiêu chí đạt:** In ra `LIVE LOCAL BACKEND HTTP E2E PASSED!` (HTTP 200 cho cả `PATCH /users/profile`, `POST /recommendations` có `personalization_tier`/`adaptations`, và `POST /meal-plans/propose` 7 ngày).

### Bước C (15 phút) — Kiểm tra trực quan (Visual QA) trên Android Emulator
Chạy từ `src/frontend` (`$env:Path = "C:\src\flutter\bin;$env:Path"`):
- **Chế độ Mock (không cần Docker):**
  ```powershell
  flutter run -d emulator-5554 --dart-define-from-file=config/dev.json --dart-define=MOCK_AUTO_LOGIN=true
  ```
- **Chế độ BE Local (sau khi xong Bước B):**
  ```powershell
  flutter run -d emulator-5554 --dart-define-from-file="$env:LOCALAPPDATA\SweepFood\local-backend\flutter-android.json"
  ```
**Checklist kiểm tra trên màn hình:**
1. Form cá nhân hóa (bước Chế độ ăn & Bệnh nền): chọn **Ăn chay** → thấy hộp mô tả *Ăn chay linh hoạt*; thấy và bật/tắt được **Người sỏi thận**.
2. Màn gợi ý món: món có điều chỉnh hiển thị chip **Có thể điều chỉnh**.
3. Màn chi tiết món (`DishDetailScreen`): thấy thẻ **Hướng dẫn điều chỉnh món cho bạn** (read-only) ở cả **Light & Dark mode** và **font scale 1.3x**; kiểm tra số lượng nguyên liệu trừ kho và thêm vào giỏ hàng **không bị thay đổi**.

### Bước D (Dữ liệu gốc) — Audit & Làm sạch Catalog 1.075 món
- Rà soát nguyên liệu `< 10g` trong `recipe_ingredients.json` đang bị gắn nhầm `core` thay vì `seasoning` (nguyên nhân khiến nhiều món chay/bệnh nền bị `CONFLICT` oan).
- Xử lý outlier khối lượng, natri, đường, kcal và kiểm tra lại nguồn dữ liệu khiến `an_chay` chỉ có 14 món `ADAPTABLE`.

### Bước E (Hoàn thiện phát hành) — Dọn nốt `l10n` & Full Regression trước Merge
- Quét các chuỗi tiếng Việt cứng còn sót trong `src/frontend/lib/` chuyển sang `app_vi.arb` / `app_en.arb` và chạy `flutter gen-l10n`.
- (Tùy chọn) Hiển thị thêm `adaptations` trong màn chi tiết bữa của Meal Plan Proposal.
- Chạy full `pytest`, `flutter analyze`, `flutter test` và kiểm tra `git status` sạch (không commit `AGENTS.md` hay file rác) trước khi mở PR/merge.
