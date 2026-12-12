# Đo chi phí ảnh nguyên liệu

Script: `src/backend/scripts/eval_ingredient_photo.py`; chạy bằng module từ `src/backend`.
Đây là eval trực tiếp các component backend, không gọi endpoint HTTP; không đo upload, xác thực hay latency trên thiết bị.

## Trạng thái source

- Backend FastAPI gọi `AIExtractionService.process_ingredients_photo`: guard → kiểm tra loại ảnh → nhận diện → khớp catalog; API tiếp tục chuẩn hóa/dedup line items.
- Script cũ chỉ gọi recognizer. Script hiện tại thêm `OpenAIImageGuard`, dùng cùng `INGREDIENTS_PHOTO_ACCEPTED` (nguyên liệu hoặc nhãn thực phẩm), strict decode và deadline 12s/60s theo cấu hình. Ảnh bị guard loại chỉ gọi một bước; retry có thể làm số request lớn hơn hai.
- Nhận diện dùng prompt production, mặc định 720px, reasoning `low`, không tăng tương phản. Matching/dedup và các phép chấm giữ nguyên.
- `image-evals/answers.yaml`: 33 ảnh, `dev=10`, **`test=23`**. Chọn `--split test` để đo 23 ảnh.
- Source mặc định và file `.env`/`.env.production` cục bộ cho model nhận diện `gpt-5.6-terra`; model lọc mặc định `gpt-4o-mini`. File env cục bộ không chứng minh cấu hình đang chạy trên Render.
- Chưa chạy lại API thật; số 830 input / 363 output là số lịch sử của recognizer, không dùng thay usage mới hoặc suy đoán usage guard.

## Xác minh cấu hình trên server

Chạy trong shell của service API trên Render, từ thư mục backend:

```bash
python -c 'from src.core.setting import OPENAI_OCR_GUARD_MODEL, OPENAI_INGREDIENT_PHOTO_MODEL, INGREDIENT_PHOTO_MAX_DIM; print("guard=", OPENAI_OCR_GUARD_MODEL); print("recognizer=", OPENAI_INGREDIENT_PHOTO_MODEL); print("max_dim=", INGREDIENT_PHOTO_MAX_DIM)'
```

Chạy eval ở môi trường có cùng các biến này và API key/project cần đo. Script in model thực tế được cấu hình lúc bắt đầu; CSV ghi cả model yêu cầu và model trả về. Không in API key.

## Bảng giá và lệnh chạy

Giá Standard, USD/1 triệu token, kiểm tra ngày 2026-12-11:

| Model | Input | Cached input | Output |
| --- | ---: | ---: | ---: |
| `gpt-5.6-terra` | 2 | 0.20 | 12 |
| `gpt-4o-mini` | 0.15 | 0.075 | 0.60 |

Nguồn: [OpenAI pricing](https://developers.openai.com/api/docs/pricing.md), [Terra](https://developers.openai.com/api/docs/models/gpt-5.6-terra), [4o mini](https://developers.openai.com/api/docs/models/gpt-4o-mini).
Script tự chọn giá theo model cấu hình từ `OPENAI_STANDARD_PRICES`, bản chụp bảng giá OpenAI đã xác minh ngày 2026-12-11. Không cần nhập giá token. Model chưa có giá đã xác minh sẽ bị từ chối trước khi gọi API; cần cập nhật bảng theo nguồn OpenAI khi đổi model hoặc khi OpenAI đổi giá. Đây không phải thao tác tải bảng giá trực tiếp mỗi lần chạy.

**Người dùng tự chạy lệnh dưới đây.** Mặc định tính bằng USD, không cần truyền tỷ giá. Nếu muốn quy đổi thêm VND, thêm `--usd-vnd` với tỷ giá bạn chọn. Dùng thư mục output mới cho đợt đo đầu tiên để giữ kết quả cũ.

```bash
cd src/backend
uv run python -m scripts.eval_ingredient_photo run \
  --images ../../image-evals/ingredient-photos \
  --answers ../../image-evals/answers.yaml \
  --out ../../image-evals/runs/cost-test-720 \
  --max-dim 720 --split test --repeats 1 \
  --no-enhance-contrast
```

Lệnh `run` không cần truyền giá hay tỷ giá khi tính USD; giá input/output/cached tự lấy theo model. Nếu có truyền tỷ giá, giá trị không hữu hạn hoặc không dương bị từ chối trước khi gọi API. Không thêm `--prompt-file` nếu muốn đo prompt production.

Chạy lại cùng lệnh sẽ gọi lại tập ảnh và **nối thêm CSV với `run_id` mới**; JSON từng ảnh được thay bằng kết quả mới nhất. Thêm `--resume` để bỏ qua JSON đã thành công và có usage kiểu mới; JSON cũ thiếu guard được chạy lại. Không chạy đồng thời nhiều command vào cùng thư mục output.

## CSV và cách đọc chi phí

`image-evals/runs/cost-test-720/costs.csv` được tạo tự động, mỗi dòng là một bước gọi API của một ảnh. Header được kiểm tra trước khi gọi; CSV khác cấu trúc sẽ bị từ chối, không tự ghi đè dữ liệu cũ.

Các cột:

- Định danh: `run_id`, `timestamp_utc`, `file`, `max_dim`, `repeat`, `stage` (`guard` hoặc `recognition`).
- Đối soát: `requested_model`, `response_model`, `response_id`, `http_attempts`.
- Token: `prompt_tokens`, `cached_tokens`, `completion_tokens`.
- Giá: `input_price_per_1m`, `cached_input_price_per_1m`, `output_price_per_1m`, `usd_vnd`.
- Kết quả: `cost_usd`, `cost_vnd`, `usage_status`, `error`.

Chi phí USD = `((input − cached) × giá input + cached × giá cached + output × giá output) / 1_000_000`.
Reasoning đã nằm trong completion tokens, không cộng lần nữa. Giá cached được chọn cùng bảng giá model, không cần truyền thủ công.

Cột `usd_vnd` và `cost_vnd` để trống khi không quy đổi; `cost_complete` vẫn đánh giá đủ chi phí theo USD. Cộng `cost_usd` theo `run_id` để lấy tổng của từng command, rồi theo `stage` để tách guard/nhận diện. CSV ghi ngay sau khi nhận response, trước khi parse nội dung; do đó vẫn giữ tiền của ảnh guard loại hoặc response JSON không hợp lệ. Cột `error` mô tả lỗi request; lỗi parse/verdict nằm ở JSON từng ảnh.

`usage_status=unknown` để trống chi phí, không xem là miễn phí. `partial_retry` nghĩa là có nhiều HTTP attempt nhưng chỉ nhận usage của response cuối; chi phí ghi được chỉ là phần biết được. Đối chiếu [OpenAI Usage](https://platform.openai.com/usage) hoặc log theo model/thời gian khi gặp timeout/retry; script không thể suy ra token của request không trả response. Các JSON này có `cost_complete=false` và không được đưa vào trung bình chi phí đầy đủ.

Progress hiện `known_cum_cost` bằng USD của **command hiện tại**, gồm cả hai bước; không bao gồm các ảnh bị bỏ qua bởi resume. CSV giữ lịch sử tất cả command, kể cả lượt lỗi đã chạy lại.

## Chấm kết quả

```bash
uv run python -m scripts.eval_ingredient_photo grade \
  --answers ../../image-evals/answers.yaml \
  --out ../../image-evals/runs/cost-test-720
```

`grade` không gọi API, đọc JSON mới nhất mỗi ảnh, dùng chi phí đã lưu cho JSON mới (gồm lượt lỗi có usage đầy đủ). Với JSON cũ, giá tự chọn theo model lưu trong metadata, vốn chỉ có recognizer; model chưa xác minh giá sẽ báo lỗi. Báo cáo ghi rõ phạm vi này và số lượt thiếu chi phí toàn luồng. CSV là nguồn đối soát lịch sử phí; bảng grade là kết quả tập ảnh hiện tại. Token/latency trong bảng grade vẫn chỉ đo recognizer.
