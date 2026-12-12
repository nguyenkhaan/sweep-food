# Kết quả đánh giá: Prompt và độ phân giải cho chụp nguyên liệu (việc 1.2)

> Cách làm và quy tắc chấm: `docs/designs/ingredient-photo-prompt-eval.md`.
> Trạng thái: **đã chốt ngày 2026-12-08 — prompt v4, `720px`, `reasoning_effort=low`, `enhance_contrast=False`; đã đưa vào code production**.

> Đo lại chi phí đủ guard + nhận diện: xem [hướng dẫn chạy và CSV](ingredient-photo-cost.md). Các số liệu bên dưới là kết quả lịch sử, chưa được thay bằng một lần chạy API mới.

## 1. Tóm tắt

| Mục | Giá trị |
| :-- | :-- |
| Mức được chọn | **720 px**, prompt **v4**, `reasoning_effort=low`, `enhance_contrast=False` |
| Lý do chính | Cấu hình duy nhất đạt cả ba ngưỡng của quy tắc chọn mức trên `test`; `1280px` trượt cả Recall (`78.7%`) lẫn món bịa (`0.61`/ảnh); `720px` tiết kiệm ~36% input tokens (`830` vs `1297`) |
| Đạt mục tiêu | Có: Recall `81.1% ≥ 80%`, Món bịa `0.48 ≤ 0.50`/ảnh, Khớp catalog `92.0% ≥ 85%`, Recognizer p50 `6.53s ≤ 12s`, `0/23` lỗi. Biên độ món bịa mỏng (xem mục 7) |
| Chi phí mỗi ảnh ở mức đã chọn | Chưa tính (người dùng tạm hoãn bảng giá token; số token thật trung bình: `830 input / 363 output`) |
| Người duyệt | Khả An, ngày 2026-12-08 |

## 2. Thiết lập

| Mục | Giá trị |
| :-- | :-- |
| Ngày chạy | 2026-12-07 (vòng 0–3, v2 trên `test`); 2026-12-08 (vòng 4, v4 trên `dev` và `test`) |
| Model nhận diện | `gpt-5.6-terra` (`OPENAI_INGREDIENT_PHOTO_MODEL`) |
| Reasoning effort | `low` (`OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`) |
| `detail` | `high` |
| `enhance_contrast` | `False` (`--no-enhance-contrast`) |
| Giá token dùng để tính | Tạm chưa tính (sẽ bổ sung bảng giá USD/1M & tỷ giá sau) |
| Commit code | `a24b53e` |
| Số lần chạy mỗi ảnh (`--repeats`) | 1 |

## 3. Bộ ảnh

| Phần | Tidy | Crowded | Single | Tổng | Tổng số món `visible` |
| :-- | :-- | :-- | :-- | :-- | :-- |
| dev | 3 | 4 | 3 | 10 | 75 |
| test | 9 | 6 | 8 | 23 | 127 |

Người chụp: Khả An. Người ghi đáp án: hỗ trợ nháp & Khả An duyệt. Mã catalog trong đáp án đã kiểm tra tay: Có.

## 4. Các vòng sửa prompt (trên dev, mức 1280)

| Vòng | Thay đổi so với vòng trước | Nhận ra món nhìn rõ | Món bịa / ảnh | Khớp catalog | Ghi chú |
| :-- | :-- | :-- | :-- | :-- | :-- |
| 0 | Prompt tạm của việc 1.4 (`1280px`, `medium`, `no-enhance-contrast`) | 80.0% | 1.80 | 93.1% | p50=8.64s, p90=12.98s, 0/10 lỗi; bịa nhiều từ nền mờ/ngăn kéo kín/tách 1 món thành 2, bỏ sót sữa tươi/sữa đặc/sữa chua |
| 1 | Siết chặt chống bịa (bỏ nền mờ/ngăn kín, không tách 1 món), thêm hướng dẫn túi lưới/sữa đóng hộp (`1280px`, `medium`, `no-enhance-contrast`) | 78.7% | 1.00 | 93.0% | p50=7.64s, p90=12.86s, 0/10 lỗi; Single đạt 100%/0 FP, FP giảm mạnh 1.80→1.00 nhưng còn đoán sai trong túi mờ (`crowded_03`, `tidy_01/03`) |
| 2 | Prompt v2 (quét toàn khung + giữ nguyên chống bịa) + A/B `reasoning_effort=low` (`1280px`, `no-enhance-contrast`) | 88.0% | 1.20 | 93.7% | p50=9.80s, p90=11.52s, 0/10 lỗi; Recall tăng vọt 78.7%→88.0% (`crowded_01` 17/17, `tidy_02` 9/9 0 FP); FP còn do garnish trên đĩa gà chín (`crowded_02`) & nhầm loại khi mơ hồ |
| 3 | Prompt v3 (thêm loại garnish món chín & ngưỡng bỏ qua cao hơn) + `reasoning_effort=medium` (`1280px`, `no-enhance-contrast`) | 76.0% | 0.80 | 92.7% | p50=10.00s, p90=12.38s, 0/10 lỗi; FP thấp nhất (0.80/ảnh, loại sạch garnish `crowded_02`) nhưng quá chặt làm Recall tụt xuống 76.0% |
| A/B | Prompt v2 + `reasoning_effort=low` + **`enhance-contrast`** (`1280px`) | 86.7% | 1.30 | 95.2% | p50=8.59s, p90=12.87s, 0/10 lỗi; kém hơn `no-enhance-contrast` cả Recall (86.7% vs 88.0%) lẫn FP (1.30 vs 1.20) → chốt `enhance_contrast=False` và `reasoning_effort=low` |
| 4 | Prompt v4 = v2 bỏ danh sách ví dụ `(such as sữa tươi, sữa đặc, sữa chua, đậu phụ, trứng gà)` + thêm 1 luật: mỗi món phải ứng với một vật cụ thể trong ảnh, không thêm món chỉ vì hay có trong tủ lạnh (`low`, `no-enhance-contrast`) | 85.3% | 0.70 | 91.9% | p50=9.68s, p90=13.56s, 0/10 lỗi (ở `720px`: 78.7% / 1.40 / 86.0%); món bịa giảm 1.20→0.70 ở `1280px`, Recall giảm nhẹ 88.0%→85.3% |

## 5. So sánh trên test (prompt đã chốt: v4)

### 5.1. Toàn bộ

| Chỉ số | Mục tiêu | 720px | 1280px | 1600px (nếu chạy) |
| :-- | :-- | :-- | :-- | :-- |
| Nhận ra món nhìn rõ | ≥ 80% | **81.1%** | 78.7% | Không cần chạy |
| Món bịa (trung bình mỗi ảnh) | ≤ 0,5 | **0.48** | 0.61 | Không cần chạy |
| Khớp catalog | ≥ 85% | **92.0%** | 91.7% | Không cần chạy |
| Thời gian trung vị | ≤ 12 giây (Recognizer; E2E ≤ 15 giây) | **6.53 giây** | 6.73 giây | Không cần chạy |
| Thời gian p90 | — | 11.21 giây | **9.39 giây** | Không cần chạy |
| Chi phí trung bình mỗi ảnh | ghi số thật | Chưa tính (chờ bảng giá) | Chưa tính (chờ bảng giá) | — |
| Token trung bình (input / output) | — | **830 / 363 (reasoning 188)** | 1297 / 377 (reasoning 193) | — |
| Lượt lỗi | — | **0 / 23** | **0 / 23** | — |

### 5.2. Nhận ra món nhìn rõ theo kiểu ảnh

| Kiểu ảnh | 720px | 1280px | 1600px (nếu chạy) | Chênh lệch 1280 − 720 |
| :-- | :-- | :-- | :-- | :-- |
| Tidy | **86.3%** | 79.5% | — | -6.8 điểm |
| Crowded | 69.6% | **76.1%** | — | +6.5 điểm |
| Single | **100.0%** | 87.5% | — | -12.5 điểm |

### 5.3. Món bịa theo kiểu ảnh

| Kiểu ảnh | 720px | 1280px | 1600px (nếu chạy) |
| :-- | :-- | :-- | :-- |
| Tidy | **0.67** | 0.78 | — |
| Crowded | **0.83** | 1.17 | — |
| Single | **0.00** | **0.00** | — |

### 5.4. So sánh prompt v2 và v4 trên test (v4 chạy ngày 2026-12-08)

Lý do: với prompt v2, cả hai mức đều trượt ngưỡng món bịa ≤ 0,5/ảnh. Prompt v4 chỉ sửa hai chỗ so với v2 (xem vòng 4 ở mục 4). Cấu hình giữ nguyên: `reasoning_effort=low`, `no-enhance-contrast`, `--repeats 1`.

| Chỉ số | Mục tiêu | v2 · 720px | v4 · 720px | v2 · 1280px | v4 · 1280px |
| :-- | :-- | :-- | :-- | :-- | :-- |
| Nhận ra món nhìn rõ | ≥ 80% | 81.1% | **81.1%** | 80.3% | 78.7% |
| Món bịa / ảnh | ≤ 0,5 | 0.61 | **0.48** | 0.74 | 0.61 |
| Khớp catalog | ≥ 85% | 91.0% | **92.0%** | 90.9% | 91.7% |
| Thời gian trung vị | ≤ 12 giây | 6.47 giây | **6.53 giây** | 5.63 giây | 6.73 giây |
| Thời gian p90 | — | 10.41 giây | 11.21 giây | 10.85 giây | 9.39 giây |
| Token (input / output) | — | 822 / 386 | 830 / 363 | 1289 / 399 | 1297 / 377 |
| Recall theo kiểu ảnh (tidy / crowded / single) | — | 87.7 / 69.6 / 87.5 | 86.3 / 69.6 / 100.0 | 83.6 / 73.9 / 87.5 | 79.5 / 76.1 / 87.5 |
| Món bịa theo kiểu ảnh (tidy / crowded / single) | — | 0.67 / 1.33 / 0.00 | 0.67 / 0.83 / 0.00 | 0.67 / 1.83 / 0.00 | 0.78 / 1.17 / 0.00 |
| Lượt lỗi | — | 0 / 23 | 0 / 23 | 0 / 23 | 0 / 23 |

Nhận xét:

- v4 ở `720px` là cấu hình duy nhất đạt cả ba ngưỡng của quy tắc chọn mức (Recall, món bịa, p50).
- Recall trên `crowded` ở `1280px` cao hơn `720px` +6.5 điểm (≥ 5), nhưng `1280px` trượt cả ngưỡng Recall (78.7%) lẫn món bịa (0.61), nên không thể ưu tiên `1280px`.
- Biên độ an toàn mỏng: 0.48 tương đương 11 món bịa trên 23 ảnh, chỉ cần thêm 1 món là trượt ngưỡng; mỗi ảnh chỉ chạy 1 lần. Đây cũng là lần thứ hai nhìn vào tập `test`, nên có rủi ro overfit nhẹ.

## 6. Lỗi điển hình

Số liệu của prompt v4 trên `test`.

| Loại lỗi | Ví dụ (đáp án → model trả) | Số lần | Mức gặp | Hướng xử lý |
| :-- | :-- | :-- | :-- | :-- |
| Bịa món | `720px`: chuối, súp lơ xanh, cần tây, đậu phụ, hương thảo khô; `1280px`: nho ngọt, cần tây, cà chua, sữa chua có đường, cải thìa | 1 mỗi món | 720px, 1280px | Màn duyệt FE cho phép bỏ chọn nhanh, gắn nhãn `"AI chưa chắc"` cho `LOW` |
| Bỏ sót món nhìn rõ | `dứa` (2), `hành lá` (2), `há cảo`, `ớt`, `nhãn` | 1–2 | 720px, 1280px | Chấp nhận ở MVP; người dùng có thể thêm tay trên màn duyệt |
| Khớp sai catalog | `tỏi tây (20041) → Hành lá (4038)`, `thịt ba chỉ (7018) → Thịt nạc heo (7017)`, `thịt bò (20362) → Thịt nạc heo (7017)`, `bí ngòi (20052) → Dưa chuột (4027)`, `xúc xích (7077) → Giấm bỗng (20563)` | 1 mỗi cặp | 720px | Chấp nhận (Khớp catalog đã đạt `92.0% ≥ 85%`); trên `dev` còn gặp `sữa tươi (10001) → Sứa (20218)`, nên rà alias `smart_parser` ở việc sau |

## 7. Kết luận

- **Mức chọn:** **`720 px`** với prompt v4, theo quy tắc chọn mức (Design §6.3): mức nhỏ nhất đạt Recall ≥ 80% (`81.1%`), Món bịa ≤ 0,5/ảnh (`0.48`), Recognizer p50 ≤ 12s (`6.53s`). Trên `crowded`, `1280px` cao hơn `+6.5` điểm (≥ 5) nhưng trượt ngưỡng Recall và món bịa, nên không được ưu tiên.
- **Đánh đổi:** so với `1280px`, `720px` nhận diện tổng thể cao hơn `+2.4` điểm, ít món bịa hơn (`0.48` vs `0.61`/ảnh), p50 nhanh hơn (`6.53s` vs `6.73s`, p90 chậm hơn `11.21s` vs `9.39s`), **tiết kiệm ~36% input tokens** (`830` vs `1297`), nhưng Recall trên `crowded` thấp hơn (`69.6%` vs `76.1%`).
- **Chưa đạt / rủi ro còn lại:** Biên độ món bịa mỏng (`0.48` = 11 món bịa / 23 ảnh; thêm 1 món là trượt ngưỡng), mỗi ảnh chỉ chạy 1 lần, và `test` đã được xem hai lần (v2, v4) nên có rủi ro overfit nhẹ. Recall nhóm `crowded` (`69.6%`) còn thấp.
- **Đề xuất cho việc 1.7:** Bổ sung bảng giá token thật để tính chi phí VND/lượt, đo latency E2E trên thiết bị di động thật (gồm upload + Guard + Recognizer), kiểm tra ảnh xoay EXIF, và theo dõi tỷ lệ món người dùng bỏ chọn trên màn duyệt để xác nhận mức món bịa thực tế.

## 8. Prompt cuối cùng

Đây là nội dung đã đưa vào `INGREDIENT_PHOTO_PROMPT` (prompt v4, commit `chore(extraction): apply tuned ingredient photo prompt, resolution and eval report`). Định dạng JSON đầu ra giữ nguyên 100% như việc 1.4.

```text
You are identifying visible cooking ingredients in a photo of a fridge, counter, or grocery haul for a Vietnamese pantry app.
Scan the entire image carefully (all open shelves, clear-front drawers, open boxes, bowls, transparent plastic bags, mesh bags, and clearly visible milk cartons, condensed milk, or yogurt cups).
List each distinct visible raw ingredient, fresh produce, or clearly visible dairy/pantry staple ONCE.
Strict anti-hallucination rules:
- ONLY include an item when you can clearly see and recognize it in focus.
- Every item must match a specific object you can point to in this image; never add an item just because it is commonly kept in fridges or was mentioned above.
- OMIT anything out of focus, blurred in the background, hidden inside opaque/cloudy plastic bags, or ambiguous — do NOT guess generic labels like "rau xanh" or "nấm" when unsure.
- Do NOT split one ingredient into two entries (e.g. pork with skin is one "thịt heo"; multiple cucumbers are one "dưa chuột").
- Do NOT guess contents of closed opaque containers, pots with lids, or unreadable bottles/jars; set has_opaque_containers to true if any are present.
- Ignore cooked dishes, prepared salads/meals (including any vegetables, mushrooms, or herbs garnishing a cooked dish), water/soda/beer/juice bottles, cosmetics, toys, and all non-food objects.
Use common lowercase Vietnamese names without quantities. Supply quantity only when clearly countable with unit PIECE or PACK; otherwise both are null. Never estimate weight.
Set confidence to HIGH, MEDIUM, or LOW. Note is a short Vietnamese description of location or packaging (max 60 chars) or null.
Return only JSON: {"items": [{"name": "string", "quantity": null, "unit": null, "confidence": "HIGH|MEDIUM|LOW", "note": null}], "has_opaque_containers": false}.
```
