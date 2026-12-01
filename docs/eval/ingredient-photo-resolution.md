# Kết quả đánh giá: Prompt và độ phân giải cho chụp nguyên liệu (việc 1.2)

> Cách làm và quy tắc chấm: `docs/designs/ingredient-photo-prompt-eval.md`.
> Trạng thái: **chưa đo**. Thay mọi `…` bằng số thật; không ghi số ước lượng.

## 1. Tóm tắt

| Mục | Giá trị |
| :-- | :-- |
| Mức được chọn | … px |
| Lý do chính | … |
| Đạt mục tiêu | Có / Không (nêu chỉ số chưa đạt) |
| Chi phí mỗi ảnh ở mức đã chọn | … đ |
| Người duyệt | Khả An, ngày … |

## 2. Thiết lập

| Mục | Giá trị |
| :-- | :-- |
| Ngày chạy | … |
| Model nhận diện | … (`OPENAI_INGREDIENT_PHOTO_MODEL`) |
| Reasoning effort | … |
| `detail` | high |
| Giá token dùng để tính | input … USD / 1M, output … USD / 1M, tỷ giá … đ/USD (nguồn: …) |
| Commit code | … |
| Số lần chạy mỗi ảnh (`--repeats`) | … |

## 3. Bộ ảnh

| Phần | Tidy | Crowded | Single | Tổng | Tổng số món `visible` |
| :-- | :-- | :-- | :-- | :-- | :-- |
| dev | … | … | … | … | … |
| test | … | … | … | … | … |

Người chụp: Khả An. Người ghi đáp án: Khả An. Mã catalog trong đáp án đã kiểm tra tay: Có / Không.

## 4. Các vòng sửa prompt (trên dev, mức 1280)

| Vòng | Thay đổi so với vòng trước | Nhận ra món nhìn rõ | Món bịa / ảnh | Khớp catalog | Ghi chú |
| :-- | :-- | :-- | :-- | :-- | :-- |
| 0 | Prompt tạm của việc 1.4 | …% | … | …% | … |
| 1 | … | …% | … | …% | … |
| 2 | … | …% | … | …% | … |
| 3 | … | …% | … | …% | … |

## 5. So sánh trên test (prompt đã chốt)

### 5.1. Toàn bộ

| Chỉ số | Mục tiêu | 720px | 1280px | 1600px (nếu chạy) |
| :-- | :-- | :-- | :-- | :-- |
| Nhận ra món nhìn rõ | ≥ 80% | …% | …% | …% |
| Món bịa (trung bình mỗi ảnh) | ≤ 0,5 | … | … | … |
| Khớp catalog | ≥ 85% | …% | …% | …% |
| Thời gian trung vị | ≤ 15 giây | … giây | … giây | … giây |
| Thời gian p90 | — | … giây | … giây | … giây |
| Chi phí trung bình mỗi ảnh | ghi số thật | … đ | … đ | … đ |
| Token trung bình (input / output) | — | … / … | … / … | … / … |
| Lượt lỗi | — | … / … | … / … | … / … |

### 5.2. Nhận ra món nhìn rõ theo kiểu ảnh

| Kiểu ảnh | 720px | 1280px | 1600px (nếu chạy) | Chênh lệch 1280 − 720 |
| :-- | :-- | :-- | :-- | :-- |
| Tidy | …% | …% | …% | … điểm |
| Crowded | …% | …% | …% | … điểm |
| Single | …% | …% | …% | … điểm |

### 5.3. Món bịa theo kiểu ảnh

| Kiểu ảnh | 720px | 1280px | 1600px (nếu chạy) |
| :-- | :-- | :-- | :-- |
| Tidy | … | … | … |
| Crowded | … | … | … |
| Single | … | … | … |

## 6. Lỗi điển hình

| Loại lỗi | Ví dụ (đáp án → model trả) | Số lần | Mức gặp | Hướng xử lý |
| :-- | :-- | :-- | :-- | :-- |
| Nhầm món giống nhau | … → … | … | … | Thêm alias vào smart parser / sửa prompt / chấp nhận |
| Bịa món | … | … | … | … |
| Bỏ sót món nhìn rõ | … | … | … | … |
| Khớp sai catalog | … → mã … | … | … | … |

## 7. Kết luận

- **Mức chọn:** … px, theo quy tắc ở mục 7 của file design (mức nhỏ nhất đạt cả ba ngưỡng, có xét chênh lệch trên ảnh tủ đầy).
- **Đánh đổi:** so với mức còn lại, nhận diện … điểm, chi phí … đ/ảnh, thời gian … giây.
- **Chưa đạt / rủi ro còn lại:** …
- **Đề xuất cho việc 1.7:** …

## 8. Prompt cuối cùng

Đây là nội dung đã đưa vào `INGREDIENT_PHOTO_PROMPT` (commit …). Định dạng JSON đầu ra giữ nguyên như việc 1.4.

```text
…
```
