# Đo chi phí đọc tem và hóa đơn trên 25 ảnh

## Điều kiện còn thiếu

Chưa tìm thấy bộ 25 ảnh đang đo lại trong workspace. `image-evals/guard-negatives` chỉ có 4 ảnh `invoice_*` và 3 ảnh `label_*`, không đủ và chưa được xác nhận là tập thực nghiệm cần dùng. Cần xác định thư mục chứa đúng bộ 25 ảnh; không tự bổ sung ảnh khác để đủ số lượng.

Đặt bộ ảnh vào `image-evals/invoice-photos/`, hoặc thay đường dẫn `--images` dưới đây bằng thư mục thực tế. Có thể chứa các thư mục con; script lấy đuôi jpg/jpeg/png/webp/bmp/tif/tiff và yêu cầu tổng cộng đúng 25 ảnh, đọc kiểm tra tất cả ảnh trước khi gọi API. Không đặt ảnh kết quả/screenshot dashboard vào thư mục dataset.

Không cần đáp án chuẩn để đo chi phí. Muốn chấm độ chính xác tên hàng, số lượng, đơn vị hoặc ngày hết hạn thì cần thêm nhãn đáp án cho từng ảnh; script này chưa chấm các chỉ số đó.

## Model và phạm vi

- Guard: `OPENAI_OCR_GUARD_MODEL`, mặc định `gpt-4o-mini`; chấp nhận `food_label` và `invoice`.
- OCR: **`OPENAI_OCR_MODEL`**, hiện `.env` và `.env.production` cục bộ là `gpt-5.6-terra`. Không dùng biến `OPENAI_INGREDIENT_PHOTO_MODEL` của ảnh tủ lạnh.
- Reasoning: `OPENAI_OCR_REASONING_EFFORT`; `.env` và `.env.production` cục bộ đang đặt **`low`** (mặc định source là `medium`).
- Dùng trực tiếp `OpenAIImageGuard.classify` rồi `OpenAIVisionOCR.recognize_image_bytes`, cùng prompt, preprocessing tối đa 720px, timeout, token budget và số retry của production. Các bước xử lý catalog sau OCR và endpoint HTTP không nằm trong phép đo này.
- Model và reasoning được in khi bắt đầu. Cấu hình trên server chưa được xác minh trực tiếp; cần dùng cùng cấu hình khi so sánh với server.
- Giá Standard tự chọn từ bảng OpenAI đã xác minh trong script eval ảnh tủ lạnh. Không nhập giá hoặc tỷ giá; mặc định USD.

## Hai lệnh người dùng tự chạy

Từ thư mục gốc dự án:

```bash
cd src/backend
```

Lần 1:

```bash
uv run python -m scripts.eval_invoice_cost \
  --images ../../image-evals/invoice-photos \
  --out ../../image-evals/runs/invoice_cost_test_1
```

Lần 2, dùng nguyên bộ 25 ảnh và cùng cấu hình:

```bash
uv run python -m scripts.eval_invoice_cost \
  --images ../../image-evals/invoice-photos \
  --out ../../image-evals/runs/invoice_cost_test_2
```

Chỉ chạy sau khi thư mục dataset có đủ đúng 25 ảnh. Script không tự gọi API khi thiếu bộ ảnh. Để đối chiếu dashboard, ghi lại riêng mức chi tiêu tăng thêm của mỗi lần, cùng API key/project, model và khoảng thời gian; giữ số tiền chi tiết nếu có.

## File kết quả

- `image-evals/runs/invoice_cost_test_1/costs.csv`.
- `image-evals/runs/invoice_cost_test_2/costs.csv`.
- Mỗi lần có `run_id` mới. CSV nối thêm nếu chạy lại cùng `--out`. JSON kết quả và danh sách 25 ảnh `images.txt` nằm trong thư mục con theo `run_id`, giữ lịch sử từng lần.
- CSV cùng cấu trúc eval ảnh tủ lạnh; `stage=guard` hoặc `stage=ocr`. Ghi token input/cached/output, model yêu cầu/trả về, giá áp dụng, chi phí USD và trạng thái usage.
- Nếu cả 25 ảnh đều được guard chấp nhận và không cần retry: 50 dòng, gồm 25 guard + 25 OCR. Ảnh bị loại chỉ có guard; chi phí vẫn được giữ. Không dùng số dòng làm mẫu số chi phí trung bình/ảnh.
- Dòng `unknown` hoặc `partial_retry` cần đối soát usage. Tổng `known_total_usd` là phần chi phí biết được, chưa bảo đảm đủ khi có request không trả usage.
- Đây là đo chi phí, không phải kiểm định độ chính xác OCR; response có items rỗng vẫn có thể phát sinh phí.

Công thức USD cho từng dòng giống phần 1 báo cáo:

```text
((prompt_tokens − cached_tokens) × giá input
 + cached_tokens × giá cached
 + completion_tokens × giá output) / 1,000,000
```

Tổng theo `run_id`; chi phí trung bình = tổng / 25 khi xử lý đủ bộ 25 ảnh. Không cộng reasoning lần nữa vì đã nằm trong completion tokens.
