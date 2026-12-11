# RESEARCH — Chẩn đoán & Kiến trúc Tối ưu hóa Cá nhân hóa Recommendation

> **Ngày:** 2026-12-11  
> **Phạm vi:** `src/backend/AI/recommendation/`, `src/backend/src/module/recommendations/`, `src/backend/src/module/meal_plans/`, `src/frontend/lib/features/suggestions/`, `src/frontend/lib/features/dishes/`  
> **Dữ liệu đối chứng:** Catalog `1.075` công thức, `10.406` dòng nguyên liệu, `1.399` master ingredients (`src/backend/AI/data/catalog/`)

---

## 1. Tóm tắt vấn đề (Executive Summary)

Luồng gợi ý món ăn (`POST /recommendations`) và lập thực đơn tuần (`POST /meal-plans/proposals`) hiện tại của SweepFood đã giải quyết tốt 3 bài toán nền tảng:
1. Khớp nguyên liệu trong tủ lạnh với `1.075` công thức Việt Nam (kể cả độ co giãn số lượng `quantity_elasticity.py`).
2. Ưu tiên cứu thực phẩm cận hạn theo **FEFO 24h** (`select_urgent_round_robin`, `rescue_weight_g`).
3. Chặn cứng dị ứng dương tính theo 8 nhóm (`allergies`) và nguyên liệu người dùng tránh (`disliked_ingredients`).

Tuy nhiên, phần **Cá nhân hóa (Personalization)** — vốn đã được xây dựng đầy đủ UI ở Frontend (Stage 1 & Stage 2 Onboarding, Food Profile) và lưu vào `users.preferences` — **đang bị vô hiệu hóa hoặc bỏ qua gần như hoàn toàn ở tầng Recommendation**:
- **5/5 tình trạng sức khỏe** (`nguoi_tieu_duong`, `nguoi_cao_huyet_ap`, `nguoi_benh_gout`, `nguoi_dau_da_day`, `an_kieng_keto_lowcarb`) hiện cho ra **`0 / 1.075` món qua lọc**.
- **4/5 chế độ ăn ưu tiên** (`high_protein`, `low_calorie`, `more_veg`, `balanced`) và toàn bộ dữ liệu Stage 2 (`primary_goal`, `daily_kcal`, `daily_protein_g`, `cooking_styles`, `loved_ingredients`) **không ảnh hưởng đến điểm số hay thứ tự xếp hạng** trên `POST /recommendations`.
- **Chế độ ăn chay (`vegetarian` / `an_chay`)** đang chặn nhầm **`36 / 101` món** có gắn tag `ăn chay` do lỗi nhận diện tên nấm và đồ giả chay.
- Hệ thống **chưa có cơ chế gia giảm & thay thế thông minh** (ví dụ: món kho/xào có đường hoặc sữa đặc cho người tiểu đường chỉ cần gợi ý giảm 50–100% đường/sữa đặc thay vì xóa trắng món).

---

## 2. Bốn lỗ hổng kiến trúc phát hiện từ mã nguồn thực tế

### Lỗ hổng #1 — 5 tình trạng sức khỏe làm tê liệt 100% gợi ý (`0 / 1.075` món qua lọc)

- **Vị trí mã nguồn:**
  - `src/backend/AI/recommendation/restriction_decisions.py` (dòng 80–85): mọi `scenario` không nằm trong `{"custom"} | VEGETARIAN_SCENARIOS` đều trả về `RestrictionDecision("health_condition", scenario, "UNKNOWN", ...)`.
  - `src/backend/AI/recommendation/scenario_rules.py` (dòng 281–285): `candidate_is_safe()` chỉ cho phép `UNKNOWN` đi qua nếu `restriction_type == "allergy"`, còn `health_condition` bị **chặn tuyệt đối**.
  - `src/backend/AI/recommendation/scenario_rules.py` (dòng 99–123): hai hàm `has_gout_forbidden_ingredients()` và `is_spicy()` đang là **dead code** (không được gọi ở bất kỳ đâu). Ngoài ra, `has_gout_forbidden_ingredients()` cũ chặn toàn bộ nhóm `"Thịt và sản phẩm chế biến"` và `"Thủy sản và sản phẩm chế biến"` (`951 / 1.075` món bị chặn, kể cả ức gà hay cá nước ngọt nạc).
- **Hệ quả đo thực tế trên `1.075` món:**
  - `nguoi_tieu_duong`: **`0 / 1.075`**
  - `nguoi_cao_huyet_ap`: **`0 / 1.075`**
  - `nguoi_benh_gout`: **`0 / 1.075`**
  - `nguoi_dau_da_day`: **`0 / 1.075`**
  - `an_kieng_keto_lowcarb`: **`0 / 1.075`**
  - Cả `POST /recommendations` lẫn `POST /meal-plans/proposals` đều trả rỗng hoặc `INFEASIBLE`.

### Lỗ hổng #2 — 4 chế độ ăn ưu tiên & toàn bộ hồ sơ Stage 2 bị bỏ qua trên `POST /recommendations`

- **Vị trí mã nguồn:**
  - `src/frontend/lib/shared/domain/dietary_preference.dart` (dòng 5–6) và `docs/api-contract.md` (dòng 710) quy định `high_protein`, `low_calorie`, `more_veg`, `balanced` là *"ưu tiên xếp hạng"*.
  - `src/backend/src/module/recommendations/recommendation_ai_service.py` (`_prepare_request` dòng 176–183 & `_with_user_profile` dòng 315–330): chỉ đọc 5 khóa gốc (`household_size`, `diet`, `health_conditions`, `allergies`, `disliked_ingredients`), **không đọc** `personalization_v1` (`primary_goal`) và `meal_plan_profile` (`targets.daily_kcal`, `targets.daily_protein_g`, `cooking_styles`, `loved_ingredients`).
  - `src/backend/AI/recommendation/contextual_features.py` (`FEATURE_COLS`) và `src/backend/AI/recommendation/engine.py` (dòng 150–274): LightGBM chấm điểm chỉ dựa trên 9 đặc trưng kho/độ phức tạp (`core_coverage`, `core_missing_count`, `secondary_coverage`, `shopping_gap_items`, `rescue_weight_g`, `nutrition_confidence`, `kcal_per_serving`, `protein_per_serving`, `prep_complexity`), **không hề dùng `diet`, `scenario_types`, `cooking_styles`, `loved_ingredients` hay mục tiêu `kcal/protein`**.
  - `src/backend/AI/recommendation/engine.py` (dòng 98–116) & `src/backend/src/module/recommendations/recommendation_mapper.py` (dòng 75–77, 90–97): `EngineRecommendation` không có `fit_reasons`, nên API luôn trả `fit_reasons: []` và `explanation` tiếng Anh cứng `"AI-ranked from pantry availability, expiry, and shopping gaps."`, dù Frontend `SuggestionCard` (`src/frontend/lib/core/widgets/suggestion_card.dart` dòng 144–149) đã có sẵn `_FitReasonsPreview`.
  - Ngược lại, `MealPlanProposalService` (`src/backend/src/module/meal_plans/meal_plan_proposal_service.py` dòng 26–50, 115–131) lại có `_style_matches` và cộng điểm `loved_ingredients`, gây bất nhất giữa Gợi ý món lẻ và Thực đơn tuần.

### Lỗ hổng #3 — Chế độ Ăn chay (`vegetarian` / `an_chay`) chặn nhầm `36 / 101` món gắn tag `ăn chay`

- **Đo thực nghiệm:** Trong `101` món có `diet_tags` chứa `ăn chay`, chỉ `65` món qua được `candidate_is_safe()`.
- **Nguyên nhân:**
  1. Master code `20004` có `master_ingredient_name = "Nấm bào ngư (nấm sò)"` (nhóm `"Rau, quả, củ dùng làm rau"`). `_animal_texts()` trong `scenario_rules.py` không xóa cụm `"nấm sò"` / `"nấm bào ngư"`, khiến regex `\bsò\b` trong `ANIMAL_KEYWORDS` bắt nhầm nấm bào ngư thành hải sản có vỏ (sò).
  2. `_PLANT_PHRASES` (`scenario_rules.py` dòng 60–65) thiếu nhiều tên nguyên liệu giả chay có trong catalog: `ba rọi chay`, `thịt 3 chỉ chay`, `vịt chay`, `gà chay`, `giò sống gà chay`, `bò chay lát`, `bò lát chay`, `thịt cua chay`, `thịt nguội chay`, `nấm hủ đùi gà`.
  3. Ngoài ra, có `9` món rau/đậu phụ thuần thực vật chưa gắn tag `ăn chay` chỉ vướng `nước mắm` hoặc `dầu hào` ở vai trò `seasoning` (*Rau muống xào tỏi*, *Rau cải xoong xào tỏi*, *Nộm su hào cà rốt*, *Đậu hũ kho rau củ*...).

### Lỗ hổng #4 — Chưa có cơ chế Gia giảm & Thay thế thông minh và mở rộng bệnh lý mới (`nguoi_soi_than`)

- **Phân phối dinh dưỡng thực tế trên `1.075` món:**
  - `calories_per_serving`: p25 = `153.0`, p50 = `245.2`, p75 = `380.3`, p90 = `576.2` kcal
  - `protein_per_serving`: p25 = `11.8`, p50 = `19.0`, p75 = `29.2`, p90 = `43.3` g
  - `carbs_per_serving`: p25 = `5.9`, p50 = `11.4`, p75 = `21.2`, p90 = `42.9` g
  - `sugar_g_per_serving`: p25 = `1.8`, p50 = `3.6`, p75 = `6.4`, p90 = `11.2` g
  - `sodium_mg_per_serving`: p25 = `284.3`, p50 = `623.6`, p75 = `1086.3`, p90 = `1744.0` mg
  - `fiber_g_per_serving`: p25 = `0.8`, p50 = `1.6`, p75 = `2.8`, p90 = `4.6` g
- **Tiềm năng gia giảm trong ẩm thực gia đình Việt Nam:**
  - `430 / 1.075` món có dòng chất tạo ngọt (`đường`, `sữa đặc`/`luyện nhũ`, `mật ong`, `mạch nha`, `nước hàng`).
  - `828 / 1.075` món có gia vị mặn (`nước mắm`, `muối`, `hạt nêm`, `nước tương`, `dầu hào`).
  - `684 / 1.075` món có gia vị cay (`ớt`, `tiêu`, `sa tế`, `tương ớt`).
  - Phần lớn nằm ở `ingredient_role in ("seasoning", "garnish", "secondary")`, hoàn toàn có thể **giảm 30–70%, bỏ hoặc thay thế** khi nấu tại nhà thay vì chặn trắng món ăn.
- **Về Sỏi thận (`nguoi_soi_than`):** Quét toàn bộ `src/` và `docs/` xác nhận hiện `VALID_HEALTH_CONDITIONS` chỉ có 5 mã, **chưa có `nguoi_soi_than`**. Cần thiết kế **Declarative Condition Rule Registry** để kích hoạt 5 bệnh lý sẵn có và sẵn sàng cắm thêm `nguoi_soi_than` ở Phase 5 mà không phải viết lại engine.

---

## 3. Cơ sở khoa học & Ranh giới An toàn Y tế

| Nhóm ràng buộc | Nguyên tắc y khoa / dinh dưỡng tham chiếu | Quy tắc áp dụng trong SweepFood |
| :--- | :--- | :--- |
| **Dị ứng (`allergies`, 8 nhóm)** & **Nguyên liệu tránh (`disliked_ingredients`)** | Nguy cơ sốc phản vệ & nhiễm chéo (FDA/FARE) — lượng rất nhỏ vẫn gây phản ứng. | **KHÔNG BAO GIỜ gợi ý giảm lượng.** Chặn cứng 100% (`CONFLICT`) ở mọi vai trò nguyên liệu. |
| **Tiểu đường (`nguoi_tieu_duong`)** | WHO khuyến nghị đường tự do `< 10%` năng lượng (tối ưu `< 5%`, ~25g/ngày); ADA ưu tiên chất xơ & đạm nạc, tránh đường đơn hấp thu nhanh. | Loại món ngọt cốt lõi (`chè`, `mứt`, `bánh ngọt`); cho phép món mặn/canh/kho/xào kèm gợi ý **giảm 50–70% đường hoặc bỏ sữa đặc**. |
| **Cao huyết áp (`nguoi_cao_huyet_ap`)** | ADA & DASH giới hạn natri `< 2.300 mg/ngày` (tối ưu `< 1.500 mg/ngày`). | Loại đồ muối/khô cốt lõi (`cá khô`, `mắm ruốc`, `dưa muối`, `trứng muối`); gợi ý **giảm 30–50% muối/nước mắm/hạt nêm**. |
| **Bệnh Gout (`nguoi_benh_gout`)** | Tránh thực phẩm purine rất cao (nội tạng, thịt đỏ, hải sản có vỏ, cá cơm/cá trích, bia/rượu) và đường fructose; đạm thực vật/trứng/đậu phụ an toàn hơn. | Loại nội tạng, thịt đỏ, hải sản có vỏ, cá giàu purine, bia/rượu; giữ đạm thực vật, trứng, thịt gia cầm/heo nạc/cá nước ngọt kèm nhắc khẩu phần vừa phải. |
| **Đau dạ dày (`nguoi_dau_da_day`)** | Tránh đồ chiên ngập dầu, đồ chua/lên men kích thích axit, và gia vị cay nóng. | Loại món `Chiên/Rán`, `Ngâm/Muối chua`, món chua cốt lõi (`me`, `dưa chua`, `măng chua`); gợi ý **bỏ ớt/tiêu/sa tế** nếu chỉ là gia vị/trang trí. |
| **Keto / Low-carb (`an_kieng_keto_lowcarb`)** | Cắt giảm tinh bột cốt lõi và đường ẩn trong xốt/bột tạo sánh. | Loại món có tinh bột cốt lõi (`gạo`, `bún`, `phở`, `khoai`, `bắp`); gợi ý **bỏ đường nêm & bột năng/bột bắp** ở món đạm + rau. |
| **Sỏi thận (`nguoi_soi_than`)** *(mở rộng)* | Hạn chế thực phẩm oxalat rất cao (`cải bó xôi`, `khế`, `củ dền`), giảm natri (giảm canxi niệu), tránh nội tạng purine cao. | Thiết kế sẵn trong Rule Registry (chờ xác nhận mở UI): loại oxalat rất cao + nội tạng + đồ muối khô; gợi ý giảm muối nêm. |

> **Ranh giới minh bạch:** Mọi món qua lọc `health_conditions` đều đi kèm warning `"HEALTH_CONDITION_GUIDANCE_ONLY"` và thông điệp *"Gợi ý tham khảo dinh dưỡng và cách gia giảm khi nấu tại nhà, không thay thế chỉ định y khoa"*.

---

## 4. So sánh 3 phương án kiến trúc & Quyết định

| Tiêu chí | Phương án 1: Train lại LightGBM thêm feature cá nhân hóa | Phương án 2 (Khuyến nghị): 3-Tier Rule & Adaptation Engine + Post-LightGBM Profile Re-ranker | Phương án 3: Gọi LLM sinh lời khuyên gia giảm real-time |
| :--- | :--- | :--- | :--- |
| **Độ trễ `POST /recommendations`** | `< 150 ms` | **`< 150 ms`** | `+3.000–8.000 ms` (không đạt SLA) |
| **Tương thích `lgbm_contextual.txt`** | Phá vỡ schema 9 features | **Giữ nguyên 100%** | Không liên quan |
| **Giải thích từng dòng nguyên liệu (`adaptations`)** | Không làm được (black-box) | **Chính xác, quyết định luận (deterministic)** | Dễ hallucination thông tin y tế |
| **Chi phí vận hành** | Thấp | **Bằng 0 (không tốn token LLM)** | Cao theo lượng request |
| **Dùng chung cho Meal Plan** | Phức tạp | **Dùng chung trực tiếp** | Không khả thi cho 50 ứng viên |

**Kết luận:** Chọn **Phương án 2**.

---

## 5. Kết quả mô phỏng thực nghiệm trên `1.075` món (Trước vs Sau)

| Hồ sơ kiểm tra | Hiện tại (`candidate_is_safe`) | Sau tối ưu (Mô phỏng trên `1.075` món) | Ghi chú |
| :--- | :---: | :---: | :--- |
| `balanced` (không bệnh nền) | `1.010 / 1.075` | `1.010 / 1.075` | Giữ nguyên hàng rào dữ liệu thiếu |
| `vegetarian` (`an_chay`) | `65 / 1.075` | **`~99 / 1.075`** *(+9 món nếu bật đổi gia vị chay)* | Hết chặn nhầm nấm sò & đồ giả chay |
| `nguoi_tieu_duong` | `0 / 1.075` | **`602` Fit + `465` Adaptable** (`8` Hard-blocked) | Mở 99% món mặn/canh kèm gợi ý giảm đường/sữa đặc |
| `nguoi_cao_huyet_ap` | `0 / 1.075` | **`234` Fit + `777` Adaptable** (`64` Hard-blocked) | Loại đồ muối/khô; gợi ý giảm 30–50% gia vị mặn |
| `nguoi_benh_gout` | `0 / 1.075` | **`686` Eligible** (`389` Hard-blocked) | Loại nội tạng/thịt đỏ/hải sản có vỏ/bia rượu |
| `nguoi_dau_da_day` | `0 / 1.075` | **`302` Fit + `397` Adaptable** (`376` Hard-blocked) | Loại chiên/chua/lên men; gợi ý bỏ ớt/tiêu |
| `an_kieng_keto_lowcarb` | `0 / 1.075` | **`384` Fit + `285` Adaptable** (`406` Hard-blocked) | Loại tinh bột cốt lõi; gợi ý bỏ đường/bột sánh |
| `nguoi_soi_than` *(mới — D1)* | Chưa có mã | **`213` Fit + `712` Adaptable** (`150` Hard-blocked) | Loại oxalat rất cao, nội tạng, đồ muối khô; giảm 30–50% muối |

---

## 6. Nghiên cứu Học thuật & Công nghiệp: Fusion Recommender (LTR) + OR-Tools (CP-SAT)

Việc kết hợp giữa **Learning-to-Rank (LightGBM)** và **Combinatorial Optimization (Google OR-Tools CP-SAT)** là bài toán kinh điển của hướng nghiên cứu **Smart "Predict, then Optimize" (SPO)** / **Decision-Focused Learning (DFL)**:

1. **Decision Regret khi tách rời dự đoán và tối ưu (`Elmachtoub & Grigas, 2022` [1]):**
   - Nếu Stage 1 (LightGBM) chỉ tối ưu điểm dự báo cục bộ cho từng món đơn lẻ mà không xét cấu trúc ràng buộc nhiều ngày của Stage 2 (CP-SAT), tập ứng viên đưa vào bộ giải sẽ tạo ra *decision regret* lớn — đặc biệt khi dữ liệu tồn kho trải dài nhiều ngày và có ràng buộc đa dạng/dinh dưỡng.
2. **Over-Pruning & Diversity Starvation (`Mandi et al., 2022` [2]; `Mandi et al., 2024` [3]):**
   - Cắt ngọn `top-K` tham lam theo điểm LTR đơn lẻ (như `ordered[:50]` hiện tại) khiến tập ứng viên bị đồng nhất hóa quanh một tín hiệu mạnh (ví dụ 40 món cùng dùng 1 lô thịt gà cận hạn 24h).
   - Hệ quả là bộ giải CP-SAT bị **"đói nghiệm đa dạng" (diversity starvation)**: thiếu món canh/món nhẹ để ghép bữa, thiếu món tiêu thụ các lô hết hạn ở ngày 2–7, và thiếu món bù trừ Kcal/Đạm cả ngày.
3. **Stratified Candidate Retrieval, Quota Allocation & MMR (`Carbonell & Goldstein, 1998` [4]):**
   - Kiến trúc phễu 2 tầng công nghiệp giải quyết Over-Pruning bằng **Stratified Multi-Bucket Retrieval** (chia hạn ngạch quota cho từng nhóm vai trò: khẩn cấp `0–48h`, tồn kho `2–7 ngày`, đa dạng cấu trúc món `Canh/Súp/Nhẹ`, và cân bằng dinh dưỡng `FIT`) trước khi đưa vào bộ giải tổ hợp.
4. **Food Recommender + ILP/CP & Y tế Công cộng Việt Nam (`Trattner & Elsweiler, 2017` [5][6]; `OR-Tools CP-SAT` [7]; `Viện Dinh dưỡng Quốc gia` [8]; `WHO` [9]; `ADA` [10]):**
   - `Trattner & Elsweiler` chứng minh công thức trực tuyến thường vượt ngưỡng muối/đường của WHO, nên hệ thống gợi ý món ăn bắt buộc phải kết hợp lớp điều chỉnh/ràng buộc dinh dưỡng với tối ưu hóa thực đơn nhiều bữa.
   - Theo điều tra quốc gia STEPS của **Viện Dinh dưỡng Quốc gia (Bộ Y tế)** [8], người trưởng thành Việt Nam tiêu thụ trung bình **8,1–9,4 g muối/ngày** (gần gấp đôi khuyến nghị `< 5 g muối / ~2.000 mg natri/ngày` của WHO [9] & Bộ Y tế), trong đó **hơn 80% lượng muối đến từ gia vị nêm/chấm khi nấu tại nhà** (nước mắm, bột canh, hạt nêm). Đây là căn cứ thực tiễn trực tiếp cho mô hình **3-Tier `ADAPTABLE`** (giảm 30–50% gia vị mặn, giảm 50–100% đường tự do `< 25 g/ngày`, bỏ ớt/tiêu, hạn chế muối + oxalat cho sỏi thận).
   - Tài liệu chính thức của **Google OR-Tools CP-SAT** [7] nhấn mạnh: mọi hệ số hàm mục tiêu phải được chuẩn hóa về cùng bậc độ lớn nguyên (integer scaling) và nên dùng **Solution Hints (`model.add_hint`)** để CDCL hội tụ nhanh trong ngân sách độ trễ thực tế.

---

## 7. Bốn Lỗi Fusion & Dispatch Routing trong `optimizer.py` & `meal_plan_proposal_service.py`

Kiểm tra trực tiếp mã nguồn `src/backend/AI/meal_planning/optimizer.py` và `src/backend/src/module/meal_plans/meal_plan_proposal_service.py` phát hiện **4 lỗi nghiêm trọng**:

1. **Lỗi Fusion #1 — Triệt tiêu hàm mục tiêu trong CP-SAT (`10.000×` Scale Annihilation):**
   - Trong `optimizer.py` (dòng 33), `_amount()` quy đổi `GRAM`/`ML` sang **milli-unit** (`1 g = 1.000`), nên `200 g = 200.000`.
   - Dòng 172–176 cộng `urgency * v` (`200 g × 7 = +1.400.000`) và phạt `-10 * purchase` (`100 g = -1.000.000`).
   - Trong khi đó, dòng 99–106 & 143–155 chỉ nhân điểm LightGBM với `100` (`+100..+400`), `cooking_styles` ở `meal_plan_proposal_service.py` (dòng 124) chỉ là `+0.05` (`+5` điểm), `loved_ingredients` (dòng 130) là `+0.02` (`+2` điểm), `repeat_penalty` là `-300` điểm, và phạt lệch `500 kcal` chỉ là `-500` điểm.
   - **Hệ quả:** Tiết kiệm **`0,05 gam`** mua thêm (`50 mg × 10 = 500` điểm) đè bẹp hoàn toàn điểm LightGBM (`~300`), `repeat_penalty` (`-300`), lệch `500 kcal` (`-500`), và lớn gấp **`100 lần`** điểm `cooking_styles` (`+5`).
2. **Lỗi Fusion #2 — Lệch chân trời thời gian (`24h` LightGBM vs `7 ngày` CP-SAT) & Cắt ngọn `Top-50`:**
   - LightGBM (`contextual_features.py` dòng 39: `URGENT_HOURS = 24.0`) chỉ nhìn thấy lô hết hạn trong 24h; mọi lô hết hạn ngày 2–7 có `rescue_weight_g = 0`.
   - `meal_plan_proposal_service.py` (dòng 142–145) cắt cứng `ordered[:50]` theo điểm 24h, gây **Diversity Starvation** cho lịch 7 ngày.
3. **Lỗi Fusion #3 — Mất đơn vị `KG`/`ML`/`LITER` và bỏ rơi lô `expires_at is None`:**
   - `meal_plan_proposal_service.py` (dòng 91) gán `"quantity_g": batch.current_quantity if batch.unit.value == "GRAM" else 0` → lô `1.5 KG` thịt, `ML`, `LITER` bị biến thành **`0 g`** trước LightGBM.
   - Dòng 82 loại bỏ mọi lô `expires_at is None`, khiến CP-SAT tưởng thiếu đồ khô/gia vị và phạt mua oan.
4. **Lỗi Fusion #4 — Thiếu Bộ điều phối (Dispatch Router) giữa 4 ngữ cảnh gọi:**
   - `RecommendationAIService` và `MealPlanProposalService` đang tự chuẩn hóa kho và tự gọi lọc/chấm điểm rời rạc, chưa có **Dispatch Router** phân tuyến theo ngữ cảnh (1 bữa tức thời vs đổi 1 ô trong tuần có trừ tồn kho đã giữ chỗ vs lập lịch nhiều ngày vs tủ rỗng Cold-Start).

---

## 8. Tài liệu tham khảo (References)

- `[1]` Elmachtoub, A. N., & Grigas, P. (2022). *Smart "Predict, then Optimize"*. Management Science (arXiv:1710.08005). https://arxiv.org/abs/1710.08005
- `[2]` Mandi, J., Bucarey, V., Mulamba, M., & Guns, T. (2022). *Decision-Focused Learning: Through the Lens of Learning to Rank*. ICML (arXiv:2112.03609). https://arxiv.org/abs/2112.03609
- `[3]` Mandi, J., Kotary, J., Berden, S., Mulamba, M., Bucarey, V., Guns, T., & Fioretto, F. (2024). *Decision-Focused Learning: Foundations, State of the Art, Benchmark and Future Opportunities*. JAIR (arXiv:2307.13565). https://arxiv.org/abs/2307.13565
- `[4]` Carbonell, J., & Goldstein, J. (1998). *The Use of MMR, Diversity-Based Reranking for Reordering Documents and Producing Summaries*. ACM SIGIR. https://dl.acm.org/doi/10.1145/290941.291025
- `[5]` Trattner, C., & Elsweiler, D. (2017). *Investigating the Healthiness of Internet-Sourced Recipes: Implications for Meal Planning and Recommender Systems*. WWW 2017. https://dl.acm.org/doi/10.1145/3038912.3052573
- `[6]` Trattner, C., & Elsweiler, D. (2017). *Food Recommender Systems: Important Contributions, Challenges and Future Research Directions*. arXiv:1711.02760. https://arxiv.org/abs/1711.02760
- `[7]` Google OR-Tools. *CP-SAT Solver Documentation (Integer Scaling, Solution Hints, Parallel Search)*. https://developers.google.com/optimization/cp/cp_solver
- `[8]` Viện Dinh dưỡng Quốc gia — Bộ Y tế Việt Nam. *Khuyến nghị giảm muối, kiểm soát đường tự do và dinh dưỡng bệnh mạn tính không lây*. https://viendinhduong.vn
- `[9]` World Health Organization (WHO). *Healthy diet (Free sugars < 10% / < 5% energy, Sodium < 2,000 mg/day)*. https://www.who.int/news-room/fact-sheets/detail/healthy-diet
- `[10]` American Diabetes Association (ADA). *Food & Nutrition Guidelines*. https://diabetes.org/food-nutrition
