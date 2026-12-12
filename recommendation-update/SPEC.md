# SPEC — Tối ưu hóa Recommendation & Cá nhân hóa Đa chiều

> **Ngày:** 2026-12-11  
> **Căn cứ:** [RESEARCH.md](./RESEARCH.md) · [API Contract](../docs/api-contract.md) · [Hồ sơ REC-0312](../3_12_2026_recomendation/SPEC.md)

---

## 1. Mục tiêu (Objective) & Giả định tường minh

### Mục tiêu
Nâng cấp `POST /recommendations` và `POST /meal-plans/proposals` để mỗi đề xuất món ăn tối ưu đồng thời 5 trục:
1. **Cứu đồ cận hạn (FEFO 24h)** & **Khớp tồn kho thực tế**.
2. **An toàn dị ứng tuyệt đối** (`allergies`, `disliked_ingredients`: luôn `CONFLICT` 100%, không bao giờ gợi ý giảm lượng).
3. **Thích ứng bệnh lý & chế độ ăn theo mô hình 3-Tier (`FIT` / `ADAPTABLE` / `CONFLICT`)** kèm hướng dẫn gia giảm cụ thể theo từng dòng nguyên liệu (`adaptations`).
4. **Xếp hạng cá nhân hóa thực sự** theo `diet`, `primary_goal`, `daily_kcal`, `daily_protein_g`, `cooking_styles`, `loved_ingredients`.
5. **Giải thích minh bạch (`fit_reasons`, `adaptations`, `explanation`)** trên cả `SuggestionCard` và `DishDetailScreen`.

### Quyết định Sản phẩm Đã Chốt (2026-12-11)
1. **Giữ nguyên mô hình LightGBM:** `lgbm_contextual.txt` 9 features (`FEATURE_COLS`) không thay đổi schema.
2. **`D1` — Đưa `nguoi_soi_than` (Sỏi thận) vào phạm vi chính thức:** Nâng `VALID_HEALTH_CONDITIONS` (BE) và `HealthCondition` (FE) từ 5 lên **6 tình trạng sức khỏe** (`nguoi_tieu_duong`, `nguoi_cao_huyet_ap`, `nguoi_benh_gout`, `nguoi_dau_da_day`, `an_kieng_keto_lowcarb`, `nguoi_soi_than`), bổ sung icon 3D `assets/icons/food_3d/health_kidney_stone.webp`, khóa `l10n`, và `MockApiClient`.
3. **`D2` — Bật mặc định "Ăn chay linh hoạt" + Mô tả trên Form cá nhân:** `diet == "vegetarian"` (`an_chay`) mặc định bật `allow_vegetarian_seasoning_swap = True`, ưu tiên món chay thuần (`FIT`) và gợi ý thay `nước mắm`/`dầu hào` sang gia vị chay (`ADAPTABLE` + `SUBSTITUTE`) cho món 100% thực vật; đồng thời hiển thị mô tả chế độ ăn chay linh hoạt ngay trên form cá nhân (`_StepDietAndHealth`).
4. **`D3` — Thẻ hướng dẫn chỉ đọc trên `DishDetailScreen`:** Hiển thị `CulinaryAdaptationCard` dạng thẻ hướng dẫn chỉ đọc ngay trên `_IngredientsCard`, giữ nguyên 100% định lượng trừ kho canonical và giỏ mua sắm.
5. **Song ngữ đầy đủ:** Toàn bộ chuỗi UI mới khai báo đủ trong `app_vi.arb` và `app_en.arb` (`flutter gen-l10n`).

---

## 2. Kiến trúc luồng xử lý mới

```mermaid
flowchart TD
    A["users.preferences (nutrition_profile + personalization_v1 + meal_plan_profile)"] --> B["CandidateGenerator (Inverted Index)"]
    B --> C["Gate 1: Hard Safety Filter (allergies, disliked, vegetarian core, health core CONFLICT)"]
    C -->|CONFLICT / UNKNOWN| D["Loại + SafetyDiagnostic"]
    C -->|Pass| E["Gate 2: Culinary Adaptation Analyzer (FIT vs ADAPTABLE + adaptations[])"]
    E --> F["RankerInference (LightGBM 9 features -> S_base)"]
    F --> G["Gate 3: Personalized Profile Re-ranker (S_final = S_base + delta_profile - P_adapt)"]
    G --> H["Feasibility Tiering + Urgent Round-Robin (top_k = 7)"]
    H --> I["Gate 4: Explainability Builder (fit_reasons + adaptations + localized explanation)"]
```

---

## 3. Ma trận Quy tắc 3-Tier & Gia giảm Nguyên liệu

| Trạng thái | Ý nghĩa | Hành động |
| :--- | :--- | :--- |
| `CONFLICT` | Xung đột cốt lõi không thể gia giảm (dị ứng, nguyên liệu tránh, món tráng miệng ngọt với tiểu đường, đồ muối khô với cao huyết áp, nội tạng/thịt đỏ/hải sản vỏ với gout, chiên/chua với đau dạ dày, tinh bột cốt lõi với keto). | **Loại hoàn toàn** khỏi kết quả. |
| `FIT` | Tự nhiên phù hợp với ràng buộc mà không cần sửa công thức. | Giữ nguyên công thức, **không phạt điểm**. |
| `ADAPTABLE` | Hợp lệ khi áp dụng 1–3 phép gia giảm trên `seasoning` / `garnish` / `secondary`. | Giữ lại kèm `adaptations[]`, **phạt nhẹ điểm** (`P_adapt`) để xếp dưới món `FIT` cùng tầng. |
| `UNKNOWN` | Thiếu dữ liệu bắt buộc (`incomplete_flag`, `nutrition_anomaly_flag`, rỗng nguyên liệu, hoặc dị ứng chưa xác minh nhãn theo quy tắc cũ). | Giữ hành vi fail-closed cho dị ứng/dữ liệu lỗi. |

### Quy tắc chi tiết cho 7 kịch bản

1. **`vegetarian` (`an_chay` — Ăn chay linh hoạt mặc định)**:
   - Bổ sung vào `_PLANT_PHRASES` các cụm thực phẩm chay (`nấm bào ngư`, `nấm sò`, `nấm hủ đùi gà`, `ba rọi chay`, `thịt 3 chỉ chay`, `vịt chay`, `gà chay`, `giò sống gà chay`, `bò chay`, `bò lát chay`, `thịt cua chay`, `thịt nguội chay`, `chả chay`, `hạt nêm chay`, `nước mắm chay`, `dầu hào chay`) và kiểm tra `category_vi` trước regex từ đơn.
   - Chặn cứng (`CONFLICT`) mọi nguyên liệu động vật thật ở `core`, `secondary`, `liquid_base` hoặc trong bước nấu (`instructions.steps`).
   - Mặc định `allow_vegetarian_seasoning_swap = True`: món chay thuần qua tầng `FIT` (`~99` món); món 100% thực vật (rau, củ, nấm, đậu phụ) chỉ vướng `nước mắm` hoặc `dầu hào` ở vai trò `seasoning`/`garnish` qua tầng `ADAPTABLE` (`9+` món) với `SUBSTITUTE` (*"Thay nước mắm bằng nước tương hoặc nước mắm chay"*, *"Thay dầu hào bằng dầu hào chay nấm hương"*), bị phạt nhẹ $P_{\text{adapt}}$ để xếp sau món chay thuần. Nếu người dùng kèm dị ứng `fish`/`shellfish`, Gate 1 (`allergies`) vẫn chặn cứng `CONFLICT`.
2. **`nguoi_tieu_duong` (Tiểu đường)**:
   - `CONFLICT`: Món tráng miệng (`chè`, `mứt`, `kẹo`, `bánh ngọt`) hoặc chất tạo ngọt ở vai trò `core`.
   - `ADAPTABLE`: Có `đường`, `sữa đặc`/`luyện nhũ`, `mật ong`, `nước hàng` ở `seasoning`/`secondary` hoặc `sugar_g_per_serving > 8g` → `OMIT` sữa đặc/luyện nhũ; `REDUCE` 50–70% đường/mật ong.
   - `FIT`: `sugar_g_per_serving <= 5g`, không chất tạo ngọt bổ sung.
3. **`nguoi_cao_huyet_ap` (Cao huyết áp)**:
   - `CONFLICT`: Đồ muối/khô cốt lõi (`cá khô`, `tôm khô`, `mực khô`, `mắm tôm`, `mắm ruốc`, `mắm nêm`, `trứng muối`, `dưa muối`, `cà muối`, `kim chi`, `lạp xưởng`).
   - `ADAPTABLE`: Có `muối`, `nước mắm`, `hạt nêm`, `bột canh`, `nước tương`, `dầu hào` với `sodium_mg_per_serving > 500mg` → `REDUCE` 30–50% gia vị mặn, gợi ý tăng hành/tỏi/gừng/sả.
   - `FIT`: `sodium_mg_per_serving <= 500mg`.
4. **`nguoi_benh_gout` (Bệnh Gout)**:
   - `CONFLICT`: Nội tạng (`lòng`, `gan`, `cật`, `tim`, `phèo`, `óc`, `dạ dày`), thịt đỏ (`bò`, `bê`, `dê`, `cừu`), hải sản có vỏ & cá giàu purine (`tôm`, `cua`, `ghẹ`, `sò`, `ngao`, `nghêu`, `ốc`, `hến`, `hàu`, `mực`, `bạch tuộc`, `cá cơm`, `cá trích`, `cá thu`), `bia`/`rượu` (miễn trừ cụm nấm thực vật trước khi khớp).
   - `ADAPTABLE`: Thịt gia cầm/heo nạc/cá nước ngọt khẩu phần lớn hoặc có đường/mật ong nêm → nhắc kiểm soát khẩu phần đạm vừa phải & giảm đường.
   - `FIT`: Đạm thực vật (`đậu phụ`, `nấm`, `đậu`), `trứng`, rau củ.
5. **`nguoi_dau_da_day` (Đau dạ dày)**:
   - `CONFLICT`: `Chiên/Rán`, `Ngâm/Muối chua`, nguyên liệu chua cốt lõi (`me`, `giấm`, `chanh` trong canh chua/gỏi, `dưa chua`, `măng chua`), hoặc `ớt`/`sa tế` ở `core`.
   - `ADAPTABLE`: `ớt`, `tiêu`, `sa tế`, `tương ớt` chỉ ở `seasoning`/`garnish` (trừ `ớt chuông`) → `OMIT` gia vị cay khi nấu.
   - `FIT`: Món mềm, không cay, không chua, ít dầu mỡ (`Canh`, `Súp`, `Hấp`, `Luộc`).
6. **`an_kieng_keto_lowcarb` (Keto / Low-carb)**:
   - `CONFLICT`: Tinh bột cốt lõi (`gạo`, `cơm`, `bún`, `phở`, `miến`, `mì`, `nui`, `bánh mì`, `khoai`, `bắp/ngô`, `bột mì`, `bột gạo`) hoặc `carbs_per_serving > 25g`.
   - `ADAPTABLE`: `15g < carbs_per_serving <= 25g` hoặc có `đường`, `sữa đặc`, `bột năng`, `bột bắp` lượng nhỏ → `OMIT` đường & bột tạo sánh.
   - `FIT`: `carbs_per_serving <= 15g`, không đường/tinh bột.
7. **`nguoi_soi_than` (Sỏi thận — Chính thức)**:
   - `CONFLICT`: Thực phẩm oxalat rất cao (`cải bó xôi`/`rau bina`, `khế`, `củ dền`, `măng`, `bột cacao`/`sô-cô-la`, `trà đặc`), nội tạng purine cao, đồ muối khô (`150` món).
   - `ADAPTABLE`: Giảm 30–50% muối/nước mắm/hạt nêm hoặc `sodium_mg_per_serving > 500mg`; kiểm soát đạm động vật `<= 150g/bữa` (`712` món).
   - `FIT`: Rau củ oxalat thấp, ít muối, đạm vừa phải (`213` món).

> **Tương thích `RestrictionDecision.status`:** Các món đạt `FIT` và `ADAPTABLE` vẫn ghi `RestrictionDecision.status = "SUPPORTED_IN_SCOPE"` ở tầng chẩn đoán an toàn để tương thích 100% với `safety_detail()` và `SafetyDiagnosticView` (`src/frontend/lib/shared/presentation/safety_diagnostic_view.dart`), trong khi tầng gia giảm được truyền tường minh qua `personalization_tier: Literal["FIT", "ADAPTABLE"]` và `adaptations: list[CulinaryAdaptationDTO]`.

---

## 4. Công thức Personalized Re-ranking (Không phá FEFO)

Giữ nguyên `S_base = lgbm_score` (hoặc heuristic fallback). Áp dụng điều chỉnh có biên chặn $\Delta_{\text{profile}} \in [-0.45, +0.45]$:

$$S_{\text{final}} = S_{\text{base}} + w_{\text{diet}} \cdot \phi_{\text{diet}} + w_{\text{target}} \cdot \phi_{\text{target}} + w_{\text{style}} \cdot \phi_{\text{style}} + w_{\text{loved}} \cdot \phi_{\text{loved}} - P_{\text{adapt}}$$

- $\phi_{\text{diet}} \in [-1, 1]$: `high_protein` (thưởng mật độ protein), `low_calorie` (thưởng `150–400 kcal`, phạt `> 550 kcal` / chiên rán), `more_veg` (thưởng tỷ lệ rau củ & chất xơ), `balanced` (thưởng cân đối, không vượt ngưỡng natri/đường p75).
- $\phi_{\text{target}} \in [0, 1]$: khi `meal_plan_profile.completed == True`, thưởng món có `kcal_per_serving` và `protein_per_serving` tiệm cận $\approx 35\%\text{–}40\%$ mục tiêu ngày.
- $\phi_{\text{style}} \in [0, 1]$: dùng chung hàm `compute_cooking_style_match()` cho cả Recommendation và Meal Plan.
- $\phi_{\text{loved}} \in \{0, 1\}$: khớp `loved_ingredients`.
- $P_{\text{adapt}} \ge 0$: `0.12` cho 1 dòng gia giảm, tối đa `0.25` cho nhiều dòng, đảm bảo món `FIT` luôn xếp trên món `ADAPTABLE` khi đồng hạng kho.

---

---

## 4B. Kiến trúc Dispatch Routing (`AI/recommendation/dispatch_router.py`)

Mọi yêu cầu gợi ý và lập thực đơn đi qua **1 bộ chuẩn hóa tồn kho (`StockNormalizer`)** (`GRAM`, `KG → 1000g`, `ML → g`, `LITER → 1000ml`, giữ lô `expires_at is None` với `urgency = 1`, `hours_to_expire = 999.0`) và **1 cổng `PersonalizationGate`** (Gate 1 Hard Safety + Gate 2 Culinary Adaptation + Gate 3 $\Delta_{\text{profile}}$), sau đó được **Dispatch Router** phân tuyến theo ngữ cảnh:

```mermaid
flowchart LR
    IN["Request + StockNormalizer + PersonalizationGate"] --> DR{"Dispatch Router"}
    DR -->|"Route A: 1 bữa tức thời (SLA < 120ms)"| RA["SINGLE_MEAL_LTR (LightGBM + delta_profile -> Top 7)"]
    DR -->|"Route B: Đổi 1 ô / Alternative trong tuần"| RB["RESIDUAL_SLOT_LTR (Trừ reserved_stock 48h -> Route A)"]
    DR -->|"Route C: Lịch 1-7 ngày có kho (SLA < 1.5s)"| RC["HYBRID_STRATIFIED_CPSAT (Pool K=64 -> Hint -> CP-SAT)"]
    DR -->|"Route D: Tủ rỗng (Cold-Start)"| RD["Recommender: fast-empty | Planner: Profile-Stratified K=64 -> CP-SAT"]
```

- **Route A (`SINGLE_MEAL_LTR`):** Không gọi CP-SAT; tối ưu bữa ăn ngay hôm nay (`0–48h` FEFO).
- **Route B (`RESIDUAL_SLOT_LTR`):** Trừ tạm lượng nguyên liệu đã được các bữa `PLANNED` trong 48h tới giữ chỗ (`reserved_stock`) trước khi chạy Route A.
- **Route C (`HYBRID_STRATIFIED_CPSAT`):** Dùng Stratified 4-Bucket Pool (`K = 64`) + Greedy Warm-Start Hint (`model.add_hint`) + CP-SAT chuẩn hóa (`max_time_in_seconds = 1.5`, `num_search_workers = 2`).
- **Route D (`COLD_START_CPSAT` / `EMPTY_PANTRY`):** `POST /recommendations` trả `empty` tức thì (`< 5 ms`); `POST /meal-plans/proposals` chọn `K = 64` ứng viên `FIT` điểm $\Delta_{\text{profile}}$ cao nhất chia đều theo `Món chính`, `Canh/Súp`, `Món nước/Sáng` để CP-SAT lập thực đơn đi chợ.

---

## 4C. Đặc tả Toán học Fusion LTR → CP-SAT

### 1. Stratified 4-Bucket Candidate Pool (`K = 64`) chống Diversity Starvation
- **Bucket 1 — Khẩn cấp `0–48h` (`quota = 20`):** Round-robin qua các lô hết hạn $\le 48\text{h}$, tối đa `6` món/mã nguyên liệu đạm chính.
- **Bucket 2 — Tồn kho `2–7 ngày` & đồ khô (`quota = 20`):** Xếp theo `horizon_stock_coverage` trên các lô hết hạn ngày 2–7.
- **Bucket 3 — Đa dạng cấu trúc bữa (`quota = 12`):** Món `Canh/Súp` + `Món nhẹ/Sáng/Gỏi`.
- **Bucket 4 — Cân bằng Dinh dưỡng & Hồ sơ `FIT` (`quota = 12`):** Top $\Delta_{\text{profile}}$ giúp CP-SAT đạt dải `[0.88, 1.12] × target_daily_kcal` và `target_daily_protein_g`.
- Quota dư ở bucket nào tự động dồn sang ứng viên có $S_{\text{final}}$ cao nhất chưa được chọn.

### 2. Chuẩn hóa Bậc Độ Lớn Hàm Mục tiêu CP-SAT (`optimizer.py`)
Giữ biến tồn kho ở **milli-unit (`1 g = 1.000`)** để phương trình bảo toàn kho `sum(parts) + purchase == demand` chính xác tuyệt đối, và đưa toàn bộ hệ số hàm mục tiêu về cùng hệ quy chiếu cân bằng:
- **Cứu kho cận hạn:** `+urgency * v` (`200 g` hết hạn ngày mai = `+1.400.000`; `200 g` không khẩn = `+200.000`).
- **Phạt mua thêm:** `-3 * purchase` (`200 g` mua thiếu = `-600.000`).
- **Điểm chất lượng & cá nhân hóa `S_final`:** `round(S_final * 250_000)` (`+1.0` điểm LightGBM = `+250.000`; $\Delta_{\text{profile}} \in [-0.45, +0.45]$ = `[-112.500, +112.500]`; phạt `ADAPTABLE` = `-37.500`).
- **Phạt lặp món (`repeat_penalty`):** `variety_high = -700_000`, `balanced = -300_000`, `batch_heavy = -50_000`.
- **Phạt lệch dinh dưỡng ngày:** `-800 * (under_kcal + over_kcal)` (`300 kcal` lệch = `-240.000`) và `-3_000 * under_prot` (`25 g` thiếu đạm = `-75.000`).
- **Thưởng gu bữa trưa (`lunch_scores`):** `+40_000 * lunch_match`.
- **Warm-Start Hint:** Giải thuật tham lam `< 1 ms` chọn món $S_{\text{final}}$ cao nhất không trùng liên tiếp làm `model.add_hint(x[p, r], 1/0)`.

---

## 5. Hợp đồng API & Mô hình dữ liệu (100% tương thích ngược)

```json
{
  "personalization_tier": "ADAPTABLE",
  "fit_reasons": [
    "Hợp tiểu đường khi giảm 1/2 đường nêm",
    "Giàu đạm · 32 g/suất",
    "Cứu 200 g ức gà cận hạn"
  ],
  "adaptations": [
    {
      "restriction_type": "health_condition",
      "restriction": "nguoi_tieu_duong",
      "action": "REDUCE",
      "ingredient_name": "Đường trắng",
      "ingredient_code": "11001",
      "original_display": "Đường (2 muỗng cà phê)",
      "suggested_display": "Giảm 50–70% (còn ~1/2 muỗng cà phê) hoặc bỏ hẳn",
      "reason": "Giảm đường đơn bổ sung giúp hạn chế tăng đường huyết sau ăn."
    }
  ]
}
```

- `RecommendationListResponseDTO.warnings`: dùng `"HEALTH_CONDITION_GUIDANCE_ONLY"` khi `health_conditions` khác rỗng; giữ `"ALLERGEN_CHECK_REQUIRED"` cho dị ứng.
- `MealPlanProposalItemDTO`: bổ sung `adaptations` & `fit_reasons` (mặc định `[]`).

---

## 6. Giao diện Frontend (`src/frontend/`)

- **Form cá nhân (`Stage1OnboardingFlowScreen` — `_StepDietAndHealth`)**:
  - Cập nhật `dietVegetarianDesc` trong `app_vi.arb` (*"Loại bỏ thịt, cá, hải sản, trứng. Ưu tiên món chay thuần và gợi ý thay nước mắm/dầu hào bằng gia vị chay cho món rau, nấm, đậu phụ."*) và `app_en.arb`.
  - Thêm hộp mô tả ngữ cảnh động (`AnimatedSize` info banner) ngay dưới lưới **Chế độ ưu tiên** hiển thị `state.diet.description(l10n)` khi chọn chế độ khác `balanced` (làm rõ cơ chế **Ăn chay linh hoạt** ngay lúc điền form mà không gây tràn chữ ở text scale `1.5x`).
  - Lưới **Lưu ý sức khỏe (chọn nhiều)** hiển thị đủ **6 ô (lưới 3×2 cân đối)** gồm ô mới **Sỏi thận** (`assets/icons/food_3d/health_kidney_stone.webp`).
- **`SuggestionCard`**: tận dụng `_FitReasonsPreview` sẵn có cho `fitReasons`; thêm chip `"Có gợi ý gia giảm"` khi `adaptations.isNotEmpty`.
- **`DishDetailScreen`**: thêm `CulinaryAdaptationCard` **dạng thẻ hướng dẫn chỉ đọc** ngay trên `_IngredientsCard` liệt kê từng dòng `REDUCE` / `OMIT` / `SUBSTITUTE`, kèm chú thích: *"Định lượng trừ kho và giỏ đi chợ giữ theo công thức chuẩn; bạn chủ động gia giảm lúc nêm"* (không có nút gạt thay đổi lượng trừ kho).

---

## 7. Lệnh thực thi chuẩn (Commands)

```powershell
# Backend (từ src/backend)
.\.venv\Scripts\pytest.exe -q src/test/test_restriction_decisions.py src/test/test_recommendation_ai_service.py src/test/test_ai_recommendation_engine.py src/test/test_meal_plan_proposal_service.py
.\.venv\Scripts\ruff.exe check AI/recommendation src/module/recommendations src/module/meal_plans
.\.venv\Scripts\mypy.exe --strict AI/recommendation/culinary_adaptations.py AI/recommendation/profile_reranker.py

# Frontend (từ src/frontend)
flutter gen-l10n
flutter analyze lib/features/suggestions lib/features/dishes lib/core/widgets/suggestion_card.dart
flutter test test/unit/suggestions test/widget/suggestions test/widget/dishes
```

---

## 8. Code Style mẫu (Python Rule Spec)

```python
@dataclass(frozen=True, slots=True)
class CulinaryAdaptation:
    restriction_type: Literal["health_condition", "diet"]
    restriction: str
    action: Literal["REDUCE", "OMIT", "SUBSTITUTE"]
    ingredient_name: str
    ingredient_code: str | None
    original_display: str
    suggested_display: str
    reason: str
```

---

## 9. Ranh giới (Boundaries)

- **Always do:** Chạy `pytest`, `ruff`, `flutter analyze`, `flutter test` trước khi chốt; giữ nguyên bất biến **Allergy `CONFLICT` thắng mọi `ADAPTABLE`**.
- **Ask first:** Bổ sung thêm tình trạng sức khỏe mới ngoài 6 mã đã chốt; thay đổi logic trừ kho theo mức gia giảm.
- **Never do:** Gợi ý giảm lượng cho dị ứng; sửa dữ liệu gốc `recipes.csv` mà không có duyệt nguồn; bỏ qua test `test_restriction_decisions.py`.

---

## 10. Tiêu chí nghiệm thu (`R1–R10`)

| ID | Kịch bản kiểm thử | Kết quả bắt buộc |
| :--- | :--- | :--- |
| `R1` | Tiểu đường gặp món chè/bánh ngọt cốt lõi | `CONFLICT` — bị loại khỏi kết quả |
| `R2` | Tiểu đường gặp món mặn/kho có đường hoặc sữa đặc | `ADAPTABLE` — sinh `adaptations` giảm đường / bỏ sữa đặc |
| `R3` | Tiểu đường + Dị ứng sữa gặp món có sữa đặc | `CONFLICT` — **dị ứng sữa chặn cứng**, không cho qua dưới dạng `ADAPTABLE` |
| `R4` | Cao huyết áp gặp cá khô/mắm ruốc vs canh có nước mắm | Cá khô `CONFLICT`; canh có nước mắm `ADAPTABLE` giảm 30–50% |
| `R5` | Gout gặp lòng/bò/tôm vs đậu phụ/trứng/ức gà | Lòng/bò/tôm `CONFLICT`; đậu phụ/trứng/ức gà qua lọc |
| `R6` | Đau dạ dày gặp món chiên/canh chua vs món hấp rắc tiêu | Chiên/chua `CONFLICT`; hấp rắc tiêu `ADAPTABLE` bỏ tiêu/ớt |
| `R7` | Keto gặp cơm/bún/khoai vs thịt/rau ít đường/bột năng | Cơm/bún `CONFLICT`; thịt/rau ít đường `ADAPTABLE` |
| `R8` | Ăn chay linh hoạt với nấm bào ngư (`nấm sò`), bò lát chay, và rau xào nước mắm | Mở `~99` món chay thuần (`FIT`) + `~9` món rau/đậu phụ (`ADAPTABLE` gợi ý đổi nước tương/dầu hào chay); nếu kèm dị ứng `fish` thì món có `nước mắm` vẫn bị chặn `CONFLICT` |
| `R9` | Cùng tủ lạnh, đổi `diet` (`high_protein` vs `low_calorie` vs `more_veg`) | Thứ tự xếp hạng và `fit_reasons` thay đổi đúng mục tiêu |
| `R10` | `POST /meal-plans/proposals` cho user tiểu đường + cao huyết áp | Trả về thực đơn hợp lệ thay vì `INFEASIBLE` |
| `R11` | Hồ sơ `nguoi_soi_than` (Sỏi thận) | Chặn cải bó xôi/khế/củ dền/nội tạng/cá khô (`CONFLICT`); gợi ý giảm 30–50% muối/nước mắm (`ADAPTABLE`) |
| `R12` | Form cá nhân (`_StepDietAndHealth`) | Chọn `Ăn chay` hiển thị mô tả ăn chay linh hoạt; lưới Lưu ý sức khỏe hiển thị & lưu được `Sỏi thận` (`nguoi_soi_than`) lên `PATCH /users/profile/conditional` |
| `R13` | Đồng nhất đơn vị tồn kho (`StockNormalizer`) | Lô `1.5 KG` thịt và `1 LITER` sữa được nhận diện đúng `1500 g` / `1000 ml` ở cả Recommendation và Meal Plan |
| `R14` | Chống Diversity Starvation chân trời 7 ngày | Tủ có 1 lô gà `12h` + 3 lô cá/đậu phụ/rau ngày 3–5 → Stratified Pool `K = 64` giữ đủ cả 4 lô và CP-SAT phân bổ dùng dần theo ngày |
| `R15` | Hiệu chuẩn hàm mục tiêu CP-SAT | `variety_high` / `balanced` không lặp 1 món chỉ vì tiết kiệm vài gam gia vị; cùng mức cứu kho thì món `FIT` thắng `ADAPTABLE` |
| `R16` | Dispatch Routing & Latency SLA | Route A `< 150 ms` (không gọi CP-SAT); Route C (7 ngày × 3 bữa) hội tụ `< 1.500 ms` nhờ Warm-Start Hint; Route D lập được thực đơn đi chợ khi tủ rỗng |
