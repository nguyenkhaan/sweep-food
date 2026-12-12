# PLAN — Kế hoạch Triển khai Tối ưu hóa Recommendation & Cá nhân hóa

> **Ngày:** 2026-12-11  
> **Đặc tả tham chiếu:** [SPEC.md](./SPEC.md) · **Nghiên cứu nền:** [RESEARCH.md](./RESEARCH.md)

---

## 1. Đồ thị Phụ thuộc (Dependency Graph)

```mermaid
graph TD
    T11["Task 1.1: Sửa false-positive Ăn chay"] --> CP1["Checkpoint 1: Safety & Rule Gate"]
    T12["Task 1.2: Rule Registry 3-Tier (culinary_adaptations.py)"] --> CP1
    CP1 --> T21["Task 2.1: Post-LightGBM Profile Re-ranker"]
    CP1 --> T22["Task 2.2: Dispatch Router & Stratified Pool K=64"]
    T21 --> T23["Task 2.3: Chuẩn hóa CP-SAT & Explainability Engine"]
    T22 --> T23
    T23 --> T31["Task 3.1: Nối BE RecommendationAIService (Route A/B/D)"]
    T31 --> T32["Task 3.2: Đồng bộ MealPlanProposalService (Route C/D) & api-contract.md"]
    T32 --> CP2["Checkpoint 2: Backend & AI Integration"]
    CP2 --> T41["Task 4.1: FE Form cá nhân (Sỏi thận + Mô tả Ăn chay linh hoạt)"]
    T41 --> T42["Task 4.2: FE DTO, MockApiClient & l10n"]
    T42 --> T43["Task 4.3: FE SuggestionCard & CulinaryAdaptationCard (chỉ đọc)"]
    T43 --> CP3["Checkpoint 3: End-to-End R1-R16"]
```

---

## 2. Danh sách Task chi tiết

### Phase 1 — Nền tảng Rule Registry & Sửa lỗi Ăn chay

#### Task 1.1: Sửa false-positive Ăn chay & bật mặc định Ăn chay linh hoạt
- **Mô tả:** Cập nhật `_PLANT_PHRASES` và kiểm tra `category_vi` trong `scenario_rules.py` để không chặn nhầm nấm bào ngư (`nấm sò`) và đồ giả chay (`ba rọi chay`, `bò lát chay`, `vịt chay`, `giò sống gà chay`...). Bật mặc định `allow_vegetarian_seasoning_swap = True`: món chay thuần qua `FIT` (`~99` món), món 100% thực vật chỉ vướng `nước mắm`/`dầu hào` ở `seasoning` qua `ADAPTABLE` (`SUBSTITUTE` sang gia vị chay), vẫn chặn cứng nếu kèm dị ứng `fish`/`shellfish`.
- **Files:** `src/backend/AI/recommendation/scenario_rules.py`, `src/backend/src/test/test_restriction_decisions.py`
- **Acceptance criteria:** `~99 / 101` món chay thuần qua `FIT` + `~9` món rau/đậu phụ qua `ADAPTABLE`; `0` món thịt/cá thật lọt qua.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_restriction_decisions.py`
- **Dependencies:** None | **Scope:** Small (2 files)

#### Task 1.2: Mở rộng `VALID_HEALTH_CONDITIONS` (`nguoi_soi_than`) & Rule Registry 3-Tier
- **Mô tả:** Thêm `"nguoi_soi_than"` vào `VALID_HEALTH_CONDITIONS` trong `nutrition_profile.py` (tổng **6** tình trạng). Tạo `culinary_adaptations.py` định nghĩa quy tắc 3-Tier (`FIT / ADAPTABLE / CONFLICT`) cho đủ **6** tình trạng sức khỏe + ăn chay linh hoạt. Tích hợp vào `restriction_decisions.py` và `scenario_rules.py`, đảm bảo bất biến **Allergy `CONFLICT` luôn thắng Health `ADAPTABLE`**. Cập nhật 2 assertion cũ ở `test_restriction_decisions.py` (dòng 35, 55).
- **Files:** `src/backend/src/module/user/nutrition_profile.py`, `src/backend/AI/recommendation/culinary_adaptations.py`, `src/backend/AI/recommendation/restriction_decisions.py`, `src/backend/AI/recommendation/scenario_rules.py`, `src/backend/src/test/test_culinary_adaptations.py`
- **Acceptance criteria:** Đạt `R1–R8`, `R11`; 0 ca rò rỉ dị ứng; cả 6 bệnh lý đều mở được tập món `FIT`/`ADAPTABLE` thực trên `1.075` món.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_culinary_adaptations.py src/test/test_restriction_decisions.py`
- **Dependencies:** None | **Scope:** Medium (5 files)

### Checkpoint 1: Safety & Rule Gate
- [ ] `0` ca rò rỉ dị ứng (`R3` pass).
- [ ] Cả 6 bệnh lý + ăn chay linh hoạt cho kết quả thực trên catalog `1.075` món.

---

### Phase 2 — Post-LightGBM Personalized Re-ranker & Explainability

#### Task 2.1: Xây `profile_reranker.py` dùng chung cho Recommendation & Meal Plan
- **Mô tả:** Implement công thức `S_final = S_base + delta_profile - P_adapt` (chặn biên `[-0.45, +0.45]`) cho `diet`, `primary_goal`, `daily_kcal`, `daily_protein_g`, `cooking_styles`, `loved_ingredients` và phạt nhẹ `ADAPTABLE`.
- **Files:** `src/backend/AI/recommendation/profile_reranker.py`, `src/backend/src/test/test_profile_reranker.py`
- **Acceptance criteria:** Đạt `R9`; không phá vỡ thứ tự ưu tiên tầng FEFO 24h.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_profile_reranker.py`
- **Dependencies:** Checkpoint 1 | **Scope:** Small (2 files)

#### Task 2.2: Xây dựng `dispatch_router.py` (`StockNormalizer` + `Stratified Pool K=64` + 4 Routes)
- **Mô tả:** Tạo `dispatch_router.py` chuẩn hóa tồn kho (`KG/GRAM/ML/LITER` + giữ lô `expires_at=None`), triển khai `Stratified 4-Bucket Pool (K=64)` chống Diversity Starvation, và điều phối 4 tuyến `SINGLE_MEAL_LTR`, `RESIDUAL_SLOT_LTR`, `HYBRID_STRATIFIED_CPSAT`, `COLD_START_CPSAT`.
- **Files:** `src/backend/AI/recommendation/dispatch_router.py`, `src/backend/src/test/test_dispatch_router.py`
- **Acceptance criteria:** Đạt `R13`, `R14`, `R16`.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_dispatch_router.py`
- **Dependencies:** Checkpoint 1 | **Scope:** Medium (2 files)

#### Task 2.3: Chuẩn hóa Hàm Mục tiêu CP-SAT + Warm-Start Hint & Explainability Engine
- **Mô tả:** Hiệu chuẩn hệ số milli-unit trong `optimizer.py`, thêm Warm-Start Hint (`model.add_hint`), đặt `max_time_in_seconds = 1.5`, `num_search_workers = 2`; đồng thời bổ sung `fit_reasons`, `adaptations`, `personalization_tier` vào `EngineRecommendation` (`engine.py`).
- **Files:** `src/backend/AI/meal_planning/optimizer.py`, `src/backend/AI/recommendation/engine.py`, `src/backend/src/test/test_meal_plan_optimizer.py`, `src/backend/src/test/test_ai_recommendation_engine.py`
- **Acceptance criteria:** Đạt `R15`, `R16`; `EngineResult` trả đầy đủ `fit_reasons` (1–3 chip), `adaptations`, `personalization_tier`.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_meal_plan_optimizer.py src/test/test_ai_recommendation_engine.py`
- **Dependencies:** Task 2.1, Task 2.2 | **Scope:** Medium (4 files)

---

### Phase 3 — Nối Backend API & Đồng bộ Meal Plan

#### Task 3.1: Mở rộng `RecommendationAIService`, DTO & Mapper
- **Mô tả:** Đọc thêm `personalization_v1` và `meal_plan_profile` trong `_prepare_request()`; map `adaptations`, `personalization_tier`, `fit_reasons` trong `recommendation_dto.py` & `recommendation_mapper.py`; phát warning `HEALTH_CONDITION_GUIDANCE_ONLY`.
- **Files:** `src/backend/src/module/recommendations/recommendation_ai_service.py`, `src/backend/src/module/recommendations/recommendation_dto.py`, `src/backend/src/module/recommendations/recommendation_mapper.py`, `src/backend/src/test/test_recommendation_ai_service.py`
- **Acceptance criteria:** API `POST /recommendations` trả đúng contract mới, tương thích ngược 100%.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_recommendation_ai_service.py`
- **Dependencies:** Task 2.3 | **Scope:** Medium (4 files)

#### Task 3.2: Đồng bộ `MealPlanProposalService` & Cập nhật `docs/api-contract.md`
- **Mô tả:** Dùng chung `profile_reranker.py` và bộ lọc 3-Tier trong `meal_plan_proposal_service.py` để `POST /meal-plans/proposals` lập thực đơn được cho user có bệnh nền (`R10`); cập nhật `docs/api-contract.md`.
- **Files:** `src/backend/src/module/meal_plans/meal_plan_proposal_service.py`, `src/backend/src/module/meal_plans/meal_plan_dto.py`, `src/backend/src/test/test_meal_plan_proposal_service.py`, `docs/api-contract.md`
- **Acceptance criteria:** Đạt `R10`; `ruff` và `mypy --strict` xanh trên các file mới/sửa.
- **Verify:** `.\.venv\Scripts\pytest.exe -q src/test/test_meal_plan_proposal_service.py`
- **Dependencies:** Task 3.1 | **Scope:** Medium (4 files)

### Checkpoint 2: Backend & AI Integration
- [ ] `pytest` toàn bộ suite recommendation + meal_plans + restriction_decisions pass.
- [ ] `ruff check` và `mypy --strict` không lỗi.

---

### Phase 4 — Tích hợp Frontend Flutter

#### Task 4.1: Form cá nhân — Thêm `Sỏi thận` & Mô tả chế độ `Ăn chay linh hoạt`
- **Mô tả:** Thêm `HealthCondition.kidneyStone('nguoi_soi_than')` vào `nutrition_profile.dart`, tải icon `health_kidney_stone.webp` qua `tool/fetch_fluent_food_icons.py`, cập nhật `app_vi.arb` & `app_en.arb` (`healthCondKidneyStone`, `healthCondKidneyStoneDesc`, `dietVegetarianDesc`), và hiển thị hộp mô tả động cho chế độ ăn (đặc biệt làm rõ `Ăn chay linh hoạt`) + lưới 6 ô Lưu ý sức khỏe trên `stage1_onboarding_flow_screen.dart`.
- **Files:** `src/frontend/lib/shared/domain/nutrition_profile.dart`, `src/frontend/assets/icons/food_3d/health_kidney_stone.webp`, `src/frontend/lib/l10n/app_vi.arb`, `src/frontend/lib/l10n/app_en.arb`, `src/frontend/lib/features/personalization/presentation/screens/stage1_onboarding_flow_screen.dart`
- **Acceptance criteria:** Đạt `R12`; `flutter gen-l10n` và `flutter test test/widget/personalization` pass ở Light/Dark & `1.5x` text scale.
- **Verify:** `flutter gen-l10n && flutter test test/widget/personalization`
- **Dependencies:** Checkpoint 2 | **Scope:** Medium (5 files)

#### Task 4.2: Cập nhật DTO, Entity & `MockApiClient`
- **Mô tả:** Thêm `CulinaryAdaptationDto`, `personalizationTier`, `adaptations` vào `recommendation_dto.dart` & `dish_suggestion.dart`; cập nhật `MockApiClient` chấp nhận `nguoi_soi_than`, lọc chay linh hoạt và trả gợi ý gia giảm mẫu khi `BACKEND=mock`.
- **Files:** `src/frontend/lib/features/suggestions/data/models/recommendation_dto.dart`, `src/frontend/lib/features/suggestions/domain/entities/dish_suggestion.dart`, `src/frontend/lib/core/network/mock_api_client.dart`, `src/frontend/test/unit/suggestions/`
- **Acceptance criteria:** `build_runner` chạy sạch, parse đúng JSON mới & cũ, mock test pass.
- **Verify:** `flutter analyze && flutter test test/unit/suggestions`
- **Dependencies:** Task 4.1 | **Scope:** Medium (4 files)

#### Task 4.3: Hiển thị `CulinaryAdaptationCard` (chỉ đọc) trên `DishDetailScreen` & chip trên `SuggestionCard`
- **Mô tả:** Hiển thị chip `"Có gợi ý gia giảm"` trên `SuggestionCard` khi `adaptations.isNotEmpty`; xây widget chỉ đọc `CulinaryAdaptationCard` trên `DishDetailScreen` ngay trên `_IngredientsCard` (giữ nguyên lượng trừ kho chuẩn).
- **Files:** `src/frontend/lib/features/suggestions/presentation/widgets/suggestion_card_chips.dart`, `src/frontend/lib/features/dishes/presentation/widgets/culinary_adaptation_card.dart`, `src/frontend/lib/features/dishes/presentation/screens/dish_detail_screen.dart`, `src/frontend/test/widget/dishes/culinary_adaptation_card_test.dart`
- **Acceptance criteria:** Hiển thị đúng trong Light/Dark mode và text scale `1.5x` không overflow.
- **Verify:** `flutter test test/widget/suggestions test/widget/dishes`
- **Dependencies:** Task 4.2 | **Scope:** Medium (4 files)

### Checkpoint 3: End-to-End Acceptance
- [ ] Kiểm thử E2E trên Emulator (mock + local backend Docker) đạt cả 16 ca `R1–R16`.

---

## 3. Rủi ro & Biện pháp giảm thiểu

| Rủi ro | Mức độ | Biện pháp giảm thiểu |
| :--- | :---: | :--- |
| Hiểu nhầm gợi ý gia giảm thành chỉ định y khoa | Cao | Luôn kèm warning `HEALTH_CONDITION_GUIDANCE_ONLY` và banner miễn trừ trách nhiệm. |
| Xung đột dị ứng vs gia giảm (vd `sữa đặc` với người vừa tiểu đường vừa dị ứng sữa) | Cao | Bất biến kiến trúc: Gate 1 (`allergies`) chạy trước và chặn cứng `CONFLICT`; test `R3` bắt buộc. |
| Diversity Starvation khi cắt ngọn `top-50` trước CP-SAT | Cao | Dùng `Stratified 4-Bucket Pool (K=64)` trong `dispatch_router.py` (`R14`). |
| Scale Annihilation trong hàm mục tiêu CP-SAT | Cao | Hiệu chuẩn toàn bộ hệ số về hệ quy chiếu milli-unit cân bằng + Warm-Start Hint (`R15`). |
| Điểm cá nhân hóa lấn át cứu đồ cận hạn FEFO | Trung bình | Giới hạn $\Delta_{\text{profile}} \in [-0.45, +0.45]$ và giữ nguyên tầng `feasibility_rank_key`. |
| Vỡ test cũ `test_restriction_decisions.py` | Thấp | Cập nhật có chủ đích 2 assertion cũ sang mô hình 3-Tier mới kèm bộ test hồi quy đầy đủ. |

---

## 4. Nhật ký Quyết định Thiết kế Đã Chốt (`D1–D3`, 2026-12-11)

1. **`D1` (Sỏi thận):** Đưa luôn **`nguoi_soi_than` (Sỏi thận)** vào phạm vi chính thức (BE + AI + UI Onboarding/Settings), nâng từ 5 lên **6 tình trạng sức khỏe**.
2. **`D2` (Ăn chay linh hoạt):** Bật mặc định **Ăn chay linh hoạt** (`allow_vegetarian_seasoning_swap = True`) và hiển thị mô tả rõ ràng về chế độ này ngay trên Form cá nhân (`_StepDietAndHealth`).
3. **`D3` (UI Chi tiết món):** Hiển thị gợi ý gia giảm trên `DishDetailScreen` dưới dạng **Thẻ hướng dẫn chỉ đọc (`CulinaryAdaptationCard`)**, giữ nguyên lượng trừ kho chuẩn.

**Trạng thái:** Đã hoàn tất đặc tả & kế hoạch — **Sẵn sàng bước sang giai đoạn Implementation (Phase 1 → Phase 4)** khi có lệnh triển khai.
