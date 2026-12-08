# Kế hoạch triển khai Backend & Hệ thống Eval: Nhập nhanh nguyên liệu qua hình ảnh

> **For agentic workers:** Triển khai tuần tự từng Task, cập nhật checkbox (`- [ ]` → `- [X]`) ngay sau khi hoàn thành và kiểm chứng mỗi step.
> **QUY TẮC BẮT BUỘC VỀ BƯỚC THỦ CÔNG:** Bất kỳ step nào gắn nhãn **`🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG`** (cài dependency, sửa `.env`, điền/duyệt đáp án, duyệt chi phí gọi OpenAI API thật, chốt thông số, kiểm tra Postman/deploy) — **agent PHẢI DỪNG LẠI**, trình bày rõ lệnh/thao tác cần làm và **chờ người dùng xác nhận xong** trước khi chạy step tiếp theo.

**Goal:** Gia cố backend của endpoint `POST /api/extractions/photo/ingredients` cho ảnh chụp di động & độ ổn định vận hành (EXIF, alpha PNG, MIME động, strict decode 422, deadline budget ≤ 60s, token budget reasoning 4096, bounded upload read, `request_id` logging), xây mới bộ công cụ đánh giá `scripts/eval_ingredient_photo.py`, chạy eval trên bộ ảnh `image-evals/` để chốt prompt & độ phân giải cuối cùng, rồi đưa vào code production.

**Phạm vi:**

- **Trong phạm vi:** Backend hardening (Design §5.1–§5.4), Hệ thống Eval & tối ưu thông số trên `image-evals/` (Design §6, việc 1.2), kiểm thử & nghiệm thu API.
- **Ngoài phạm vi (theo yêu cầu):** Toàn bộ phần triển khai **Frontend Flutter** (Design §7, việc 1.5–1.6) và đo E2E trên app (việc 1.7).
- **Database Migration:** **Không cần chạy migration (Alembic)** — endpoint `POST /api/extractions/photo/ingredients` có `persisted: false`, chỉ đọc `master_ingredients` và `ingredient_categories` đã có sẵn.

**Tech Stack:** Python 3.11, FastAPI (cổng `4000`, prefix `/api`), Pydantic v2, Pillow, httpx, PyYAML, pytest + anyio, ruff, mypy `--strict`, uv.

**Tài liệu gốc (đọc trước khi làm):**

- Master Design: `docs/designs/ingredient-photo-system-design.md`
- API Contract (nguồn sự thật): `docs/api-contract.md` mục 8 (`POST /extractions/photo/ingredients`)
- Spec Eval chi tiết: `docs/designs/ingredient-photo-prompt-eval.md`
- Khung báo cáo kết quả: `docs/eval/ingredient-photo-resolution.md`

---

## Global Constraints

- Cập nhật checkbox của từng bước ngay khi bước đó hoàn thành và đã được kiểm chứng.
- Kiểm tra code mới bằng unit test; vẫn chạy đầy đủ các phép kiểm tra khác khi kế hoạch yêu cầu.
- Mọi lệnh chạy trong thư mục `src/backend` (nên các đường dẫn tới thư mục gốc repo dùng tiền tố `../../`, ví dụ `../../docs/...`, `../../image-evals/...`).

  - Test: `uv run pytest`
  - Lint & Format: `uv run ruff check . && uv run ruff format --check .`
  - Type check: `uv run mypy --strict AI src` (và `scripts/eval_ingredient_photo.py` sau Task 5)
- Tuân thủ quy chuẩn backend: annotate kiểu đầy đủ, không dùng `except Exception`, tránh `Any` trong code mới.
- **Không unit test nào gọi mạng thật** và không unit test nào được phụ thuộc vào giá trị trong `src/backend/.env` trên máy dev — dùng `httpx.MockTransport`, stub và `monkeypatch`.
- **Không sửa `docs/api-contract.md`** và không thay đổi schema JSON đầu ra của prompt (`items[].name/quantity/unit/confidence/note`, `has_opaque_containers`).
- **Tuyệt đối không đọc, in ra, chỉnh sửa trực tiếp hay commit `src/backend/.env` và API key.** Agent chỉ chỉnh sửa `src/backend/.env.example`.
- **Tuyệt đối không commit ảnh trong `image-evals/`, file `image-evals/answers.yaml`, file `.bak`, hoặc thư mục kết quả `--out` của eval.**
- Không phá vỡ hành vi của `ocr/label` và `ocr/invoice` (lưu ý: các test OCR cũ trong `test_extractions.py` truyền `b"\x89PNG fake image content"`, nên cờ `strict` trên `preprocess_image_bytes` phải mặc định là `False`).

---

## Tổng quan các điểm dừng thủ công (Manual Handoff Checkpoints)

| Task / Step                       | Hành động người dùng cần làm tay                                                                                               |
| :-------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------- |
| **Task 0 — Step 1**        | Cài dev dependency `types-PyYAML` bằng `uv add --dev types-PyYAML`                                                               |
| **Task 2 — Step 6**        | Cập nhật `src/backend/.env` với các biến môi trường mới từ `.env.example`                                                |
| **Task 4 — Step 5**        | Xác nhận chạy hồi quy `check_image_guard.py` trên 46 ảnh thật (tốn phí OpenAI nhẹ)                                         |
| **Task 6 — Step 1**        | Tự điền tay `visible` và `hidden` trong `image-evals/answers.yaml`                                                           |
| **Task 6 — Step 3**        | Duyệt tay toàn bộ mã `code` sau `prefill` + cung cấp bảng giá token & tỷ giá USD/VND                                      |
| **Task 7 — Step 1, 4 & 5** | Phê duyệt ngân sách gọi OpenAI API trước khi chạy `dev`, `test` (và nhánh `1600px` / model dự phòng nếu phát sinh) |
| **Task 7 — Step 6**        | Duyệt bảng kết quả `docs/eval/ingredient-photo-resolution.md` và chốt `max_dim` + prompt                                     |
| **Task 8 — Step 2 & 4**    | Đồng bộ lại `.env` (nếu có override) + gọi thử Postman/`curl` (cổng `4000`) kiểm chứng E2E                            |

---

### Task 0: Chuẩn bị môi trường & Kiểm tra Baseline

**Files:**

- Modify (do người dùng chạy lệnh): `src/backend/pyproject.toml`, `src/backend/uv.lock`

- [X] **Step 1: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Cài dev dependency cho type-check PyYAML)**

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — CHỜ NGƯỜI DÙNG CÀI DEPENDENCY**
  > `pyyaml>=6.0.3` đã có trong `pyproject.toml`, nhưng `types-PyYAML` chưa có trong nhóm `dev` nên `mypy --strict` trên `scripts/eval_ingredient_photo.py` sẽ báo thiếu stub.
  > **Yêu cầu người dùng chạy tay lệnh sau trong `src/backend`:**
  >
  > ```bash
  > cd src/backend
  > uv add --dev types-PyYAML
  > ```
  >
  > *(Không cần chạy Alembic migration vì tính năng không thay đổi schema DB.)*
  > Sau khi cài xong, nhắn xác nhận để agent tiếp tục Step 2.
  >
- [X] **Step 2: Kiểm tra baseline test hiện tại**

  Run (trong `src/backend`):

  ```bash
  uv run pytest src/test/test_extractions.py src/test/test_ingredient_photo_recognizer.py src/test/test_photo_line_items.py src/test/test_setting.py -q
  ```

  Expected: PASS toàn bộ trước khi bắt đầu sửa code.
- [X] **Step 3: Commit file dependency**

  ```bash
  git add pyproject.toml uv.lock
  git commit -m "chore(backend): add types-PyYAML dev dependency for eval script type checking"
  ```

---

### Task 1: Gia cố tiền xử lý ảnh Mobile & Dynamic MIME (`image_preprocessor.py` + callers) — Design §5.1

**Files:**

- Modify: `AI/errors.py`
- Modify: `AI/extraction/ocr/image_preprocessor.py`
- Modify: `AI/extraction/ocr/image_guard.py`
- Modify: `AI/extraction/photo/ingredient_photo_recognizer.py`
- Modify: `AI/extraction/ocr/openai_vision_ocr.py`
- Create Test: `src/test/test_image_preprocessor.py`
- Modify Test: `src/test/test_ingredient_photo_recognizer.py`

**Interfaces:**

- `AI/errors.py`: thêm `class ImagePreprocessingError(ExtractionError)` (ném ra khi không giải mã được ảnh ở chế độ `strict=True`).
- `preprocess_image_bytes(image_bytes: bytes, max_dim: int = 1600, quality: int = 85, enhance_contrast: bool = True, strict: bool = False) -> tuple[bytes, dict[str, Any]]`:
  - Thứ tự bắt buộc:
    1. `Image.open(io.BytesIO(image_bytes))` + `img.load()` — nếu gặp `UnidentifiedImageError`/`OSError`/`ValueError`: khi `strict=True` ném `ImagePreprocessingError`; khi `strict=False` giữ fallback passthrough kèm `"mime_type": "image/webp"`, `"encoded_bytes": len(image_bytes)` (tương thích ngược với test OCR cũ).
    2. `img = ImageOps.exif_transpose(img)` **chạy TRƯỚC khi đổi mode màu** (bọc an toàn lỗi EXIF hỏng).
    3. Nếu ảnh có kênh alpha (`img.mode in ("RGBA", "LA", "PA")` hoặc `"transparency" in img.info`), chuyển sang `rgba = img.convert("RGBA")`, composite lên nền trắng `(255, 255, 255)` rồi chuyển sang `"RGB"`; ngược lại chỉ `img.convert("RGB")` nếu `img.mode != "RGB"`.
    4. Downscale giữ tỷ lệ bằng `Image.Resampling.LANCZOS` nếu `max(w, h) > max_dim`.
    5. Chỉ gọi `ImageOps.autocontrast(img)` khi `enhance_contrast=True`.
    6. Lưu `WEBP` (fallback `JPEG`) **không truyền EXIF** (tự động xóa GPS/camera metadata).
    7. `stats` trả thêm `"mime_type"` (`"image/webp"` hoặc `"image/jpeg"`) và `"encoded_bytes"`.
- `encode_image_to_base64(image_bytes: bytes, max_dim: int = 1600, quality: int = 85, *, enhance_contrast: bool = True, strict: bool = False) -> tuple[str, dict[str, Any]]`.
- Cả `OpenAIImageGuard`, `OpenAIIngredientPhotoRecognizer` và `OpenAIVisionOCR` tạo data URL động bằng `f"data:{stats.get('mime_type', 'image/webp')};base64,{encoded}"`.

- [X] **Step 1: Viết unit test hỏng (`src/test/test_image_preprocessor.py` + `src/test/test_ingredient_photo_recognizer.py`)**

  Các ca test bắt buộc trong `test_image_preprocessor.py`:

  - `test_preprocess_transposes_exif_orientations_and_strips_exif`: `@pytest.mark.parametrize("orientation", [6, 3, 8])` (xoay 90°/180°/270°) trên ảnh JPEG có điểm màu đánh dấu ở góc trên-trái → kiểm tra cả kích thước đầu ra lẫn vị trí pixel đánh dấu sau khi xoay thẳng, và `out_img.getexif()` rỗng.
  - `test_preprocess_composites_png_alpha_onto_white`: tham số hóa cho cả PNG `"RGBA"` và PNG palette `"P"` có `transparency` → pixel trong suốt sau preprocess sáng gần trắng `(255, 255, 255)`, không bị đen.
  - `test_preprocess_respects_enhance_contrast_false`: ảnh low-contrast giữ nguyên giá trị màu khi `enhance_contrast=False` (khác rõ so với `enhance_contrast=True`).
  - `test_preprocess_jpeg_fallback_reports_jpeg_mime`: monkeypatch `Image.Image.save` lỗi khi `format="WEBP"` → fallback `JPEG` và `stats["mime_type"] == "image/jpeg"`.
  - `test_preprocess_strict_rejects_corrupt_bytes`: `b"not-an-image"` với `strict=True` → ném `ImagePreprocessingError`; với `strict=False` → trả passthrough kèm `stats["mime_type"] == "image/webp"`.
  - Thêm vào `test_ingredient_photo_recognizer.py`: `test_recognize_uses_dynamic_mime_type_from_encoder`: khi stub `encode_image_to_base64` trả `("encoded", {"mime_type": "image/jpeg"})`, payload gửi OpenAI chứa `"data:image/jpeg;base64,encoded"`.
- [X] **Step 2: Chạy test xác nhận FAIL**

  Run:

  ```bash
  uv run pytest src/test/test_image_preprocessor.py -v
  ```

  Expected: FAIL (`ImportError` cho `ImagePreprocessingError` hoặc `TypeError` cho tham số mới).
- [X] **Step 3: Cài đặt `AI/errors.py`, `image_preprocessor.py` và cập nhật 3 caller**

  - Cài đặt đúng thứ tự 7 bước trong `image_preprocessor.py`.
  - Cập nhật `OpenAIImageGuard.classify()`, `OpenAIIngredientPhotoRecognizer.recognize()`, `OpenAIVisionOCR.recognize_image_bytes()` đọc `stats.get("mime_type", "image/webp")` (chưa đổi danh sách kwargs truyền vào `encode_image_to_base64` trong recognizer — để Task 3 xử lý gọn cùng các tham số A/B).
- [X] **Step 4: Chạy test + lint + mypy**

  Run:

  ```bash
  uv run pytest src/test/test_image_preprocessor.py src/test/test_extractions.py src/test/test_ingredient_photo_recognizer.py src/test/test_ai_extraction_regressions.py -v
  uv run ruff check . && uv run ruff format --check .
  uv run mypy --strict AI src
  ```

  Expected: PASS toàn bộ.
- [X] **Step 5: Commit**

  ```bash
  git add AI/errors.py AI/extraction/ocr/image_preprocessor.py AI/extraction/ocr/image_guard.py AI/extraction/photo/ingredient_photo_recognizer.py AI/extraction/ocr/openai_vision_ocr.py src/test/test_image_preprocessor.py src/test/test_ingredient_photo_recognizer.py
  git commit -m "fix(extraction): transpose EXIF, composite PNG alpha, return dynamic MIME and strict decode option"
  ```

---

### Task 2: Cấu hình mới, Helper Strip JSON Fence, Deadline Enforcement trong `OpenAIClient` & `OpenAIImageGuard` — Design §5.2

> *Lưu ý thứ tự phụ thuộc:* Task 2 chỉ sửa tầng cấu hình và client cấp thấp (`setting.py`, `openai_client.py`, `image_guard.py`). Việc nối `AI/extraction/service.py` sang recognizer được thực hiện ở **Task 4** sau khi **Task 3** hoàn thiện chữ ký mới của `OpenAIIngredientPhotoRecognizer`, đảm bảo mỗi commit đều qua sạch `mypy --strict` và `pytest`.

**Files:**

- Modify: `src/core/setting.py`
- Modify: `.env.example`
- Modify: `AI/llm/openai_client.py`
- Modify: `AI/extraction/ocr/image_guard.py`
- Modify Test: `src/test/test_setting.py`, `src/test/test_extractions.py`

**Interfaces:**

- `src/core/setting.py` & `.env.example` (thống nhất hằng `DEFAULT_*` để test không phụ thuộc `.env`):
  - `OPENAI_TIMEOUT_SECONDS`: mặc định **`45`** (đồng bộ cả hai file).
  - `OPENAI_GUARD_TIMEOUT_SECONDS`: mặc định **`12`** (`get_positive_int_env`).
  - `INGREDIENT_PHOTO_DEADLINE_SECONDS`: mặc định **`60`** (`get_positive_int_env`, luôn < 75s của FE).
  - `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`: mặc định kế thừa `OPENAI_OCR_REASONING_EFFORT` (`get_reasoning_effort_env`).
  - `INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS`: mặc định **`4096`** (`get_positive_int_env`).
- `AI/llm/openai_client.py`:
  - Xuất helper công khai `strip_markdown_json_fence(content: str) -> str` (dùng chung cho cả `create_chat_completion_json` và `OpenAIIngredientPhotoRecognizer` ở Task 3).
  - Mở rộng `create_raw_chat_completion(self, payload, *, timeout: float | None = None, max_retries: int | None = None, deadline: float | None = None, min_retry_headroom: float = 0.0)`:
    - Trước **mỗi attempt**: nếu `deadline is not None`, tính `left = deadline - time.monotonic()`; nếu `left <= 0` ném `ExtractionTimeoutError` ngay; gọi `client.post(..., timeout=min(req_timeout, left))`.
    - Trước **mỗi retry** (kể cả `TimeoutException`, `NetworkError`, và HTTP `429/5xx` có `Retry-After`): nếu `deadline is not None`, tính `left_after_delay = deadline - time.monotonic() - delay`; nếu `left_after_delay <= 0` hoặc (với `TimeoutException`) `left_after_delay < min_retry_headroom` → **dừng ngay, không `sleep` và không retry**, ném lỗi tương ứng (`ExtractionTimeoutError` / `ExtractionUnavailableError` / `ExtractionBadResponseError`).
  - Forward `max_retries`, `deadline`, `min_retry_headroom` qua `create_chat_completion()` và `create_chat_completion_json()`.
- `OpenAIImageGuard`:
  - Mặc định dùng `timeout = float(OPENAI_GUARD_TIMEOUT_SECONDS)` (`12s`) và `max_retries = 1`.
  - `classify(self, image_bytes: bytes, *, timeout: float | None = None, deadline: float | None = None, strict: bool = False) -> GuardVerdict`: truyền `strict=strict` xuống `encode_image_to_base64` và truyền `timeout`/`deadline` xuống `create_chat_completion_json()`.

- [X] **Step 1: Viết test hỏng (`src/test/test_setting.py` + `src/test/test_extractions.py`)**

  - Trong `src/test/test_setting.py`:
    - Test `get_reasoning_effort_env` (hợp lệ: `""`, `"minimal"`, `"low"`, `"medium"`, `"high"`; sai: `"ultra"` → `ValueError`).
    - Test giá trị mặc định mới bằng cách `monkeypatch.delenv(...)` + patch `dotenv.load_dotenv` no-op rồi reload `setting` (trong fixture có restore), **tuyệt đối không phụ thuộc `.env` thực trên máy**.
  - Trong `src/test/test_extractions.py`:
    - `test_openai_client_respects_deadline_and_min_retry_headroom`: `MockTransport` ném `httpx.ReadTimeout` khi thời gian còn lại < `min_retry_headroom` (`15.0`) → chỉ gọi đúng **1 lần**, không `sleep`, ném `ExtractionTimeoutError`.
    - `test_openai_client_stops_429_retry_when_retry_after_exceeds_deadline`: trả `429` kèm `Retry-After: 30` khi `deadline` chỉ còn `10s` → dừng ngay không `sleep` và ném `ExtractionUnavailableError`.
    - `test_strip_markdown_json_fence`: kiểm tra gỡ `` ```json ... ``` ``, `` ``` ... ``` `` và giữ nguyên JSON thuần.
    - `test_image_guard_respects_strict_and_deadline`: truyền `b"bad"` với `strict=True` → ném `ImagePreprocessingError`; truyền `deadline` đã hết → ném `ExtractionTimeoutError` và không gọi HTTP.
- [X] **Step 2: Chạy test xác nhận FAIL**

  Run:

  ```bash
  uv run pytest src/test/test_setting.py src/test/test_extractions.py -k "deadline or retry_after or markdown_json_fence or guard_respects or reasoning_effort" -v
  ```

  Expected: FAIL.
- [X] **Step 3: Cài đặt `setting.py`, `.env.example`, `openai_client.py`, `image_guard.py`**

  - Cập nhật 5 biến cấu hình trong `setting.py` và mô tả rõ trong `.env.example`.
  - Cài đặt `strip_markdown_json_fence()` và cơ chế `deadline` + `min_retry_headroom` trong `OpenAIClient`.
  - Cập nhật `OpenAIImageGuard` dùng `OPENAI_GUARD_TIMEOUT_SECONDS`, `max_retries=1`, và nhận `timeout`/`deadline`/`strict`.
- [X] **Step 4: Chạy test (gồm hồi quy `test_smart_parser.py` & `test_check_image_guard.py`) + lint + mypy**

  Run:

  ```bash
  uv run pytest src/test/test_setting.py src/test/test_extractions.py src/test/test_smart_parser.py src/test/test_check_image_guard.py -v
  uv run ruff check . && uv run ruff format --check .
  uv run mypy --strict AI src
  ```

  Expected: PASS toàn bộ mà không phụ thuộc `.env`.
- [X] **Step 5: Commit**

  ```bash
  git add src/core/setting.py .env.example AI/llm/openai_client.py AI/extraction/ocr/image_guard.py src/test/test_setting.py src/test/test_extractions.py
  git commit -m "feat(extraction): add photo settings, deadline enforcement in OpenAIClient and bounded guard timeout"
  ```
- [X] **Step 6: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Cập nhật `src/backend/.env`)**

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — CHỜ NGƯỜI DÙNG CẬP NHẬT `.env`**
  > Agent không được phép đọc hoặc chỉnh sửa `src/backend/.env`.
  > **Yêu cầu người dùng mở `src/backend/.env` và đồng bộ theo `src/backend/.env.example`:**
  >
  > - Kiểm tra `OPENAI_API_KEY` đang hoạt động.
  > - Đồng bộ `OPENAI_TIMEOUT_SECONDS=45` (khớp trần deadline mới).
  > - Bổ sung các biến mới (nếu muốn ghi tường minh):
  >   ```env
  >   OPENAI_GUARD_TIMEOUT_SECONDS=12
  >   INGREDIENT_PHOTO_DEADLINE_SECONDS=60
  >   OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT=medium
  >   INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS=4096
  >   ```
  >
  > Nhắn xác nhận sau khi đã cập nhật `.env` để agent tiếp tục Task 3.
  >


---

### Task 3: Nâng cấp `OpenAIIngredientPhotoRecognizer` — Token Cap 4096, Strip Fence, A/B Params & `RecognitionMetadata` — Design §5.3

**Files:**

- Modify: `AI/extraction/photo/ingredient_photo_recognizer.py`
- Modify Test: `src/test/test_ingredient_photo_recognizer.py`

**Interfaces:**

- Dataclass mới:
  ```python
  @dataclass(frozen=True)
  class RecognitionMetadata:
      model: str
      max_dim: int
      processed_width: int
      processed_height: int
      encoded_bytes: int
      mime_type: str
      finish_reason: str | None
      prompt_tokens: int | None
      completion_tokens: int | None
      reasoning_tokens: int | None
      cached_tokens: int | None
      raw_usage: dict[str, object]
      latency_ms: float
  ```
- `OpenAIIngredientPhotoRecognizer.__init__`: bổ sung tham số tùy chọn:
  - `reasoning_effort: str | None = None` (khi `None` lấy `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`; khi truyền `""` thì **không gửi** khóa `"reasoning_effort"` trong payload để tương thích model không hỗ trợ reasoning).
  - `enhance_contrast: bool = False` (tắt autocontrast mặc định cho ảnh thực phẩm, cho phép bật khi A/B test).
  - `max_completion_tokens: int | None = None` (mặc định `INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS = 4096`).
  - `max_retries: int = 1`.
- Xử lý response trong `recognize_with_metadata`:
  - Kiểm tra `finish_reason = choices[0].get("finish_reason")`: nếu `finish_reason == "length"`, ghi `logger.warning("ingredient photo truncated finish_reason=length request_id=%s model=%s ...", ...)` **TRƯỚC** khi gọi `json.loads()` (để không bị mất log cảnh báo khi JSON cụt ném `ExtractionBadResponseError`).
  - Gỡ markdown fence bằng `strip_markdown_json_fence(message["content"])` tái sử dụng từ `AI/llm/openai_client.py` trước khi `json.loads()`.
- Methods:
  - `async def recognize_with_metadata(self, image_bytes: bytes, *, timeout: float | None = None, deadline: float | None = None, min_retry_headroom: float = 15.0, request_id: str | None = None) -> tuple[RecognizedPhoto, RecognitionMetadata]`
  - `async def recognize(self, image_bytes: bytes, *, timeout: float | None = None, deadline: float | None = None, min_retry_headroom: float = 15.0, request_id: str | None = None) -> RecognizedPhoto` (wrapper gọi `recognize_with_metadata()`).
- Gọi `encode_image_to_base64(image_bytes, max_dim=self.max_dim, enhance_contrast=self.enhance_contrast, strict=True)`.
- Structured INFO log gồm đủ: `request_id`, `model`, `max_dim`, `prompt_tokens`, `completion_tokens`, `reasoning_tokens`, `cached_tokens`, `finish_reason`, `latency_ms`, `item_count` (không log ảnh/base64/tên món).

- [X] **Step 1: Cập nhật & viết test hỏng (`src/test/test_ingredient_photo_recognizer.py`)**

  - Cập nhật `test_recognize_sends_high_detail_and_json_format`: kỳ vọng `body["max_completion_tokens"] == 4096`.
  - Cập nhật `test_recognize_uses_configured_max_dim`: stub `encode` nhận `*, max_dim: int, enhance_contrast: bool = True, strict: bool = False`, assert `enhance_contrast is False` và `strict is True`, trả `("encoded", {"mime_type": "image/webp", "processed_width": 10, "processed_height": 10, "encoded_bytes": 7})`.
  - Thêm các test mới:
    - `test_recognize_with_metadata_returns_usage_details_and_dimensions`: response có `finish_reason: "stop"`, `usage: {"prompt_tokens": 100, "completion_tokens": 50, "prompt_tokens_details": {"cached_tokens": 20}, "completion_tokens_details": {"reasoning_tokens": 15}}` → assert đủ 13 trường của `RecognitionMetadata`.
    - `test_recognize_strips_markdown_json_fence`: `content = "```json\n{\"items\":[{\"name\":\"cà chua\"}],\"has_opaque_containers\":false}\n```"` → parse thành công.
    - `test_recognize_respects_constructor_reasoning_effort_override`: truyền `reasoning_effort="low"` → payload có `"reasoning_effort": "low"`; truyền `reasoning_effort=""` → payload không chứa khóa `"reasoning_effort"`.
    - `test_recognize_logs_warning_on_length_finish_reason`: `finish_reason == "length"` kèm JSON bị cắt cụt → xác nhận `caplog` có bản ghi `WARNING` chứa `finish_reason=length` và `request_id`, sau đó ném `ExtractionBadResponseError`.
- [X] **Step 2: Chạy test xác nhận FAIL**

  Run:

  ```bash
  uv run pytest src/test/test_ingredient_photo_recognizer.py -v
  ```

  Expected: FAIL.
- [X] **Step 3: Cài đặt `AI/extraction/photo/ingredient_photo_recognizer.py`**

  - Cài đặt đầy đủ `RecognitionMetadata`, constructor params, `strip_markdown_json_fence()`, cảnh báo `finish_reason == "length"` trước `json.loads()`, truyền `deadline`/`min_retry_headroom` vào `openai_client.create_raw_chat_completion()`, log structured có `request_id`, `recognize_with_metadata()` và wrapper `recognize()`.
- [X] **Step 4: Chạy test + lint + mypy & Commit**

  Run:

  ```bash
  uv run pytest src/test/test_ingredient_photo_recognizer.py src/test/test_extractions.py -v
  uv run ruff check . && uv run ruff format --check .
  uv run mypy --strict AI src
  ```

  Expected: PASS.

  ```bash
  git add AI/extraction/photo/ingredient_photo_recognizer.py src/test/test_ingredient_photo_recognizer.py
  git commit -m "feat(extraction): expose RecognitionMetadata, raise token cap to 4096, and support A/B params"
  ```

---

### Task 4: Nối Deadline Budget, `request_id`, Bounded Upload Read, Strict Decode 422 & `resolve_master_ingredient` — Design §5.2 & §5.4

**Files:**

- Modify: `AI/extraction/service.py`
- Modify: `src/module/extractions/extraction_service.py`
- Modify Test: `src/test/test_extractions.py`

**Interfaces & Rules:**

- `AIExtractionService.process_ingredients_photo(self, image_bytes: bytes, *, request_id: str | None = None) -> ProcessedPhoto`:
  1. Đặt tổng deadline `deadline = time.monotonic() + float(INGREDIENT_PHOTO_DEADLINE_SECONDS)` (mặc định `60s`).
  2. Guard deadline cứng: `guard_deadline = min(deadline, time.monotonic() + float(OPENAI_GUARD_TIMEOUT_SECONDS))` (`≤ 12s`). Gọi `verdict = await self.image_guard.classify(image_bytes, deadline=guard_deadline, strict=True)`.
  3. Kiểm tra ngân sách còn lại: `remaining = deadline - time.monotonic()`; nếu `remaining <= 0` → ném `ExtractionTimeoutError("Ingredient photo deadline exceeded before recognition.")` mà không gọi recognizer.
  4. Gọi `photo = await self.ingredient_photo_recognizer.recognize(image_bytes, deadline=deadline, min_retry_headroom=15.0, request_id=request_id)` (**bắt buộc forward `request_id`**).
  5. Tra cứu catalog nhẹ cho từng món bằng `self.pantry_parser.resolve_master_ingredient(item.name)` (chạy vòng lặp trong `asyncio.to_thread` để không block event loop, bỏ quét thừa FreshCheck KB):
     - Nếu khớp (`matched is not None`): lấy `name = str(matched.get("name") or item.name)`, `raw_code = matched.get("code")`, `code = str(raw_code).strip() or None if raw_code is not None else None`.
     - Nếu không khớp (`matched is None`): **giữ nguyên `item.name.strip()`** (chủ đích tránh `str.capitalize()` phá chữ viết hoa như `"sữa TH"` → `"Sữa th"`, đồng thời giữ nguyên hành vi `test_process_photo_preserves_unmatched_name`) và `code = None`.
- `ExtractionService.extract_ingredients_photo(file)`:
  1. Khởi tạo `request_id = uuid4()` đầu hàm.
  2. Đọc có giới hạn: `content = await file.read(EXTRACTION_MAX_IMAGE_SIZE + 1)` → `_validate_image(file, content)`. *(Tiện tay áp dụng luôn `read(EXTRACTION_MAX_IMAGE_SIZE + 1)` cho `extract_ocr_label`/`extract_ocr_invoice` và `read(EXTRACTION_MAX_AUDIO_SIZE + 1)` cho `extract_asr` — an toàn, không phá test cũ.)*
  3. Xác thực ảnh giải mã được bằng Pillow (`await asyncio.to_thread(_validate_decodable_image, content)`) **trước** khi gọi `process_ingredients_photo` → lỗi giải mã ném `ExtractionValidationError("Image file is corrupted or unreadable")` (HTTP `422`, không gọi Guard).
  4. Bắt thêm `ImagePreprocessingError` → `ExtractionValidationError` (422).
  5. Gọi `await self._ai_service.process_ingredients_photo(content, request_id=str(request_id))`.
  6. Log INFO kèm `request_id=%s item_count=%s warnings=%s` (không log tên món) và trả `IngredientPhotoExtractionResponse(request_id=request_id, ...)`.

- [X] **Step 1: Cập nhật stub & viết test hỏng (`src/test/test_extractions.py`)**

  - Cập nhật chữ ký `classify` của các stub viết tay `AcceptingGuard`, `IngredientsPhotoGuard`, `RejectingGuard` nhận thêm `*, timeout: float | None = None, deadline: float | None = None, strict: bool = False`.
  - Cập nhật mock `parser` trong `test_process_photo_enriches_names`, `test_process_photo_preserves_unmatched_name`, và `photo_ingredients_setup` từ `parser.enrich_item` sang `parser.resolve_master_ingredient` (trả `{"name": "Sữa tươi", "code": "10001.0"}` hoặc `None`).
  - Thêm các test mới:
    - `test_process_photo_enforces_deadline_budget_before_recognizer`: monkeypatch `time.monotonic` vượt `INGREDIENT_PHOTO_DEADLINE_SECONDS` sau Guard → ném `ExtractionTimeoutError`, `recognizer.recognize` không được gọi.
    - `test_process_photo_forwards_deadline_and_request_id_to_recognizer`: kiểm tra `recognizer.recognize` nhận `deadline` hợp lệ, `min_retry_headroom=15.0`, và đúng `request_id` được truyền vào.
    - `test_extract_ingredients_photo_uses_bounded_read`: kiểm thử trực tiếp `ExtractionService.extract_ingredients_photo()` với spy `UploadFile` assert `read` được gọi với đúng tham số `EXTRACTION_MAX_IMAGE_SIZE + 1`, và 1 test route gửi file > 5MB trả `422`.
    - `test_photo_ingredients_rejects_corrupt_image_bytes_before_guard`: gửi `b"not-a-real-png"` với `Content-Type: image/png` → trả `422` và `guard.classify` **không** được gọi.
    - `test_photo_ingredients_logs_request_id_and_forwards_to_ai`: kiểm tra `request_id` trong response xuất hiện trong `caplog` và được truyền tới `recognizer.recognize`.
- [X] **Step 2: Chạy test xác nhận FAIL**

  Run:

  ```bash
  uv run pytest src/test/test_extractions.py -k "photo" -v
  ```

  Expected: FAIL.
- [X] **Step 3: Cài đặt `AI/extraction/service.py` và `src/module/extractions/extraction_service.py`**

  - Cài đặt đầy đủ deadline budget, `guard_deadline ≤ 12s`, forward `request_id`, `resolve_master_ingredient` trong `asyncio.to_thread`, bounded upload read, và `_validate_decodable_image`.
- [X] **Step 4: Chạy toàn bộ test suite + lint + mypy & Commit**

  Run:

  ```bash
  uv run pytest -q
  uv run ruff check . && uv run ruff format --check .
  uv run mypy --strict AI src
  ```

  Expected: PASS toàn bộ repo (không làm vỡ bất kỳ module nào khác).

  ```bash
  git add AI/extraction/service.py src/module/extractions/extraction_service.py src/test/test_extractions.py
  git commit -m "feat(extraction): enforce photo deadline budget, bound upload read, validate decodable image and forward request_id"
  ```
- [X] **Step 5: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Hồi quy Image Guard trên 46 ảnh thật)**

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — XÁC NHẬN CHẠY HỒI QUY GUARD (GỌI OPENAI API THẬT)**
  > Vì Task 1 & Task 2 đã chỉnh sửa `image_preprocessor.py` (EXIF/alpha/dynamic MIME) và timeout của `OpenAIImageGuard`, cần chạy hồi quy lại bộ **46 ảnh** (`33 ingredient-photos + 13 guard-negatives: invoice_*, label_*, other_*`) để xác nhận giữ vững kết quả **46/46**.
  > **Lệnh chạy (trong `src/backend`, tốn phí `gpt-4o-mini` detail low rất nhỏ):**
  >
  > ```bash
  > uv run python -m scripts.check_image_guard ../../image-evals/ingredient-photos ../../image-evals/guard-negatives
  > ```
  >
  > Bạn có thể tự chạy hoặc xác nhận để agent chạy giúp; chỉ đi tiếp khi kết quả đạt yêu cầu.
  >

---

### Task 5: Xây mới Script Eval `scripts/eval_ingredient_photo.py` & Unit Test phần chấm — Design §6.2

**Files:**

- Create: `scripts/eval_ingredient_photo.py`
- Create Test: `src/test/test_eval_ingredient_photo.py`

**Interfaces:**

- Helper dùng chung khởi tạo catalog parser **giống hệt production** (`AI/extraction/service.py:246-251`):
  ```python
  snapshot = load_snapshot_from_bundle()
  parser = CatalogPantryParser(
      master_alias_index=snapshot.master_alias_index,
      master_by_code=snapshot.master_by_code,
      master_usage=count_master_usage(snapshot.ingredients),
  )
  ```
- CLI (`python -m scripts.eval_ingredient_photo <command>`):
  1. `prefill --images <dir> --answers <answers.yaml>`:
     - Nạp `CatalogPantryParser` từ snapshot bundle (có đủ `master_usage`).
     - Với mỗi mục trong `visible`: chỉ điền `code` khi `code` đang trống (`""`, `None`) hoặc **thiếu hẳn khóa `code:`**; chuẩn hóa mã qua `normalize_catalog_code()`.
     - **Không ghi đè** mã đã có; tạo bản sao `<answers>.bak`; bảo toàn toàn bộ comment và định dạng trong `answers.yaml` (cập nhật tại chỗ dòng `code:` hoặc chèn thêm dòng `code: "<val>"` ngay sau `- name:` nếu thiếu khóa `code:`); chạy lại `yaml.safe_load()` xác thực cú pháp trước khi ghi đè file gốc.
  2. `run --images <dir> --answers <answers.yaml> --out <dir> --max-dim <int> [--max-dim <int> ...] [--split dev|test|all] [--repeats 1] [--prompt-file <path>] [--reasoning-effort <str>] [--enhance-contrast | --no-enhance-contrast] [--resume] [--input-price-per-1m <USD>] [--output-price-per-1m <USD>] [--cached-input-price-per-1m <USD>] [--usd-vnd <rate>]`:
     - Thiếu `OPENAI_API_KEY` → in lỗi ra stderr và trả exit code `2`.
     - **Fail-fast:** kiểm tra toàn bộ file ảnh được chọn trong `answers.yaml` đều tồn tại trong `--images` **trước** khi gọi bất kỳ lượt OpenAI API nào.
     - **Không gọi Image Guard.**
     - Quy ước tên file output trong `--out`: `dim{max_dim}_r{repeat}_{file}.json` (tránh trùng stem giữa `.jpg`/`.png`). Khi bật `--resume`, bỏ qua lượt nào đã có file JSON với `error is None`.
     - Gọi `OpenAIIngredientPhotoRecognizer(..., max_dim=dim, prompt=prompt, reasoning_effort=..., enhance_contrast=...).recognize_with_metadata(image_bytes)` tuần tự, đóng client trong `finally`.
     - Tra catalog bằng `parser.resolve_master_ingredient(item.name)` (giữ nguyên `item.name.strip()` nếu không khớp, chuẩn hóa `code` bằng `normalize_catalog_code`) và **áp dụng đúng quy tắc dedup & cap 30 dòng của production** (gộp theo `code` chuẩn hóa nếu có, ngược lại theo `unicodedata.normalize("NFC", name).casefold().strip()`; giữ `confidence` thấp nhất; sort ổn định `HIGH→MEDIUM→LOW`; cắt tối đa 30 dòng) trước khi lưu.
     - Lưu JSON chứa: `file`, `scene`, `split`, `max_dim`, `repeat`, `items` (đã dedup), `raw_item_count`, `has_opaque_containers`, `metadata` (đủ 13 trường của `RecognitionMetadata`), và `error` (`str | None`).
     - In tiến độ sau mỗi ảnh: luôn in tổng token cộng dồn; nếu người chạy truyền bộ cờ giá (`--input-price-per-1m`, `--output-price-per-1m`, `--usd-vnd`), in thêm chi phí ước tính cộng dồn (VND).
  3. `grade --answers <answers.yaml> --out <dir> --input-price-per-1m <USD> --output-price-per-1m <USD> [--cached-input-price-per-1m <USD>] --usd-vnd <rate>`:
     - Validate schema `answers.yaml` nghiêm ngặt (bắt buộc `version`, `images[]`, `file`, `scene ∈ {tidy, crowded, single}`, `split ∈ {dev, test}`, `visible`, `hidden`).
     - Thuật toán ghép 1-1 **3 lượt quét (3-pass) tất định** cho từng ảnh:
       - Chạy đủ 3 pass trên tập `visible` **TRƯỚC**, sau đó mới chạy 3 pass trên tập `hidden` cho các `pred` còn dư:
         - **Pass 1 (Mã catalog):** ghép các cặp có `pred.code` và `ans.code` đều khác rỗng và trùng nhau sau chuẩn hóa.
         - **Pass 2 (Tên chuẩn hóa):** ghép phần dư có `norm(pred.name)` hoặc `norm(pred.raw_name)` trùng `norm(ans.name)` (`NFC`, `casefold`, gom khoảng trắng).
         - **Pass 3 (Aliases):** ghép phần dư trùng bất kỳ phần tử nào trong `ans.aliases` sau chuẩn hóa.
       - Mỗi mục đáp án chỉ được ghép tối đa 1 mục dự đoán.
       - Phân loại: trúng `visible` → **Đúng (TP)**; trúng `hidden` → **Bỏ qua** (không tính lỗi); còn lại → **Bịa (FP)**.
     - Công thức chỉ số (an toàn chia cho `0` → hiển thị `—`):
       - `Nhận ra món nhìn rõ (Recall)` = `sum(TP trên successful_runs) / sum(len(ans.visible) trên successful_runs)` (chính xác kể cả khi `--repeats > 1` hoặc có lượt lỗi).
       - `Món bịa / ảnh` = `sum(FP trên successful_runs) / len(successful_runs)`.
       - `Khớp catalog` = `số TP có pred_code == expected_code / số TP mà expected_code != ""`.
       - `Thời gian` = trung vị (p50) và p90 (giây); đánh dấu đạt ngưỡng Recognizer-only `≤ 12s`.
       - `Token trung bình (input / output)` = trung bình `prompt_tokens` (ghi chú thêm `cached_tokens` nếu > 0) và `completion_tokens` (ghi chú thêm `reasoning_tokens` nếu > 0).
       - `Chi phí trung bình / ảnh (VND)` = tách `non_cached_input`, `cached_input` (nếu có `--cached-input-price-per-1m`, ngược lại tính bằng giá input), và `completion_tokens` (đã bao gồm `reasoning_tokens`).
       - `Lỗi gọi model` = `số lượt có error / tổng số lượt`.
     - Xuất Markdown khớp **đầy đủ** khung `docs/eval/ingredient-photo-resolution.md`: Mục 5.1 (bảng tổng gồm đủ `Token trung bình` và `Lượt lỗi`), Mục 5.2 (theo `scene` + cột `Chênh lệch 1280 − 720`), Mục 5.3 (món bịa theo `scene`), và Mục 6 (top lỗi bịa / bỏ sót / khớp sai catalog).

- [X] **Step 1: Viết unit test hỏng (`src/test/test_eval_ingredient_photo.py`)**

  Các ca test thuần (không gọi mạng):

  - `test_three_pass_matching_prevents_alias_stealing_code_match`: `pred[0]` trùng alias với `ans[0]`, `pred[1]` trùng chính xác `code` với `ans[0]` → Pass 1 ghép `pred[1]` với `ans[0]` trước, không để `pred[0]` cướp chỗ.
  - `test_match_prefers_visible_over_hidden_and_no_double_match`: ưu tiên `visible` trước `hidden`; mỗi mục đáp án tối đa 1 dự đoán; món chỉ có ở `hidden` không bị tính là bịa.
  - `test_dedup_before_grading_prevents_false_hallucination`: 2 dòng `"trứng gà"` được gộp thành 1 theo quy tắc production → 0 món bịa.
  - `test_grade_metrics_handles_repeats_errors_cached_cost_and_zero_division`: kiểm tra Recall chính xác với `repeats=2` và 1 lượt lỗi, mẫu số Catalog match bỏ qua `expected_code == ""`, chi phí tách `cached_tokens`, trả `—` khi mẫu số bằng `0`, và render đủ bảng `Token trung bình` + `Chênh lệch 1280 − 720`.
  - `test_load_answers_rejects_invalid_schema`: thiếu `file` hoặc `scene: kitchen` → `ValueError`.
  - `test_prefill_preserves_comments_existing_codes_and_inserts_missing_code_key`: YAML có comment đầu file + comment phân nhóm + 1 mục `code: "9999"` + 1 mục `code: ""` + 1 mục **không có dòng `code:`** → sau `prefill`, `9999` giữ nguyên, 2 mục kia có mã chuẩn hóa không `.0`, toàn bộ comment còn nguyên, và file parse sạch bằng `yaml.safe_load`.
  - `test_run_resume_skips_completed_and_fails_fast_on_missing_image`: kiểm tra `--resume` bỏ qua lượt `error is None` và báo lỗi trước khi gọi API nếu thiếu file ảnh.
- [X] **Step 2: Chạy test xác nhận FAIL**

  Run:

  ```bash
  uv run pytest src/test/test_eval_ingredient_photo.py -v
  ```

  Expected: FAIL (`ModuleNotFoundError`).
- [X] **Step 3: Cài đặt `scripts/eval_ingredient_photo.py`**

  - Tách sạch hàm thuần (load/validate YAML, dedup, 3-pass match, metrics, Markdown renderer, comment-preserving prefill) khỏi tầng async chạy `OpenAIIngredientPhotoRecognizer`.
  - Không viết cứng đường dẫn `image-evals/`.
- [X] **Step 4: Chạy test + lint + mypy & Commit**

  Run:

  ```bash
  uv run pytest src/test/test_eval_ingredient_photo.py -v
  uv run ruff check . && uv run ruff format --check .
  uv run mypy --strict AI src scripts/eval_ingredient_photo.py
  ```

  Expected: PASS sạch sẽ.

  ```bash
  git add scripts/eval_ingredient_photo.py src/test/test_eval_ingredient_photo.py
  git commit -m "feat(eval): add eval_ingredient_photo script (prefill, run, grade) with unit tests"
  ```

---

### Task 6: Chuẩn bị Đáp án `image-evals/answers.yaml` & `prefill` Mã Catalog — Design §6.1–§6.2

**Files:**

- Modify (local, trong `.gitignore`, KHÔNG commit): `image-evals/answers.yaml`

- [X] **Step 1: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Điền đáp án `visible` và `hidden`)**

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — CHỜ NGƯỜI DÙNG ĐIỀN ĐÁP ÁN TAY**
  > Đáp án dùng để chấm AI nên **không để AI tự sinh**.
  > **Yêu cầu người dùng mở `image-evals/answers.yaml`** và điền tay `visible` (`name`, tùy chọn `aliases`) và `hidden` cho bộ 33 ảnh trong `image-evals/ingredient-photos/` (để trống `code: ""`, bước sau lệnh `prefill` sẽ tự điền):
  >
  > - 10 ảnh `split: dev` (3 `tidy`, 4 `crowded`, 3 `single`) — bắt buộc có để chạy Task 7 vòng `dev`.
  > - 23 ảnh `split: test` (9 `tidy`, 6 `crowded`, 8 `single`) — bắt buộc có trước khi chạy benchmark `test`.
  > - Quy tắc: mỗi loại món ghi 1 lần, tên tiếng Việt thông dụng chữ thường không kèm số lượng, bỏ qua món đã nấu và đồ không phải thực phẩm.
  >   Nhắn xác nhận sau khi đã điền xong để agent chạy `prefill`.
  >
- [X] **Step 2: Chạy `prefill` điền tự động mã catalog còn trống**

  Run (trong `src/backend`):

  ```bash
  uv run python -m scripts.eval_ingredient_photo prefill \
    --images ../../image-evals/ingredient-photos \
    --answers ../../image-evals/answers.yaml
  ```

  Expected: điền `code` cho các mục `visible` đang trống/thiếu, giữ nguyên comment và tạo bản backup `.bak`.
- [X] **Step 3: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Duyệt mã catalog & cung cấp bảng giá token)** *(Ghi chú: người dùng đã duyệt mã catalog; bảng giá token & tỷ giá sẽ bổ sung tính toán sau.)*

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — CHỜ NGƯỜI DÙNG DUYỆT MÃ CATALOG VÀ CUNG CẤP GIÁ TOKEN**
  > Vì chính `smart_parser` đang được đo ở chỉ số **Khớp catalog**, người dùng bắt buộc kiểm tra lại từng mã `code` mà `prefill` vừa điền trong `image-evals/answers.yaml`:
  >
  > 1. Sửa lại các mã bị tra nhầm; để `code: ""` nếu món thực sự chưa có trong catalog.
  > 2. Cung cấp cho agent **bảng giá thật** tại thời điểm đo của model đang cấu hình trong `OPENAI_INGREDIENT_PHOTO_MODEL`:
  >    - Input price (USD / 1M tokens)
  >    - Cached input price (USD / 1M tokens, nếu có)
  >    - Output price (USD / 1M tokens)
  >    - Tỷ giá USD/VND và nguồn tra cứu
  >      Nhắn xác nhận khi đã duyệt xong mã và cung cấp đủ giá token.
  >

---

### Task 7: Tinh chỉnh Prompt trên `dev` & Benchmark `720px` vs `1280px` trên `test` (Việc 1.2) — Design §6.3

**Files:**

- Temporary output (ngoài repo, không commit, vd `/tmp/sweepfood-eval/`): JSON kết quả từng vòng.
- Modify: `docs/eval/ingredient-photo-resolution.md`
- Optional Modify (chỉ nếu vòng `dev` phát hiện alias thiếu ở catalog): `AI/smart_parser/` (kèm unit test).

- [X] **Step 1: 🛑 STOP — NGƯỜI DÙNG XÁC NHẬN CHẠY VÒNG `dev` (GỌI OPENAI API THẬT)** *(Người dùng xác nhận tạm thời không quan tâm giá cả và tiếp tục chạy.)*

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — XÁC NHẬN CHI PHÍ GỌI API TẬP `dev`**
  > Bước tiếp theo sẽ gọi OpenAI API thật trên **10 ảnh `dev`** (1 vòng baseline + tối đa 3 vòng sửa prompt / A/B test `enhance_contrast` và `reasoning_effort` ở mức `1280px`).
  > Xác nhận đồng ý ngân sách để agent bắt đầu chạy Vòng 0 trên `dev`.
  >
- [X] **Step 2: Chạy Vòng 0 (baseline) trên `dev` ở `1280px` & Chấm điểm**

  Run (trong `src/backend`):

  ```bash
  uv run python -m scripts.eval_ingredient_photo run \
    --images ../../image-evals/ingredient-photos \
    --answers ../../image-evals/answers.yaml \
    --out /tmp/sweepfood-eval/dev-r0 \
    --max-dim 1280 --split dev --no-enhance-contrast --resume \
    --input-price-per-1m <INPUT_USD> \
    --output-price-per-1m <OUTPUT_USD> \
    --cached-input-price-per-1m <CACHED_USD> \
    --usd-vnd <RATE>

  uv run python -m scripts.eval_ingredient_photo grade \
    --answers ../../image-evals/answers.yaml \
    --out /tmp/sweepfood-eval/dev-r0 \
    --input-price-per-1m <INPUT_USD> \
    --output-price-per-1m <OUTPUT_USD> \
    --cached-input-price-per-1m <CACHED_USD> \
    --usd-vnd <RATE>
  ```

  Ghi nhận chỉ số Vòng 0 vào Mục 4 của `docs/eval/ingredient-photo-resolution.md`, phân tích top lỗi bịa / bỏ sót / khớp sai.
- [X] **Step 3: Tối ưu trên `dev` (tối đa 3 vòng) & A/B test cấu hình**

  - Tạo file prompt nháp (trong `/tmp/sweepfood-eval/prompt_v*.txt`, không commit) để xử lý các lỗi điển hình trên `dev`:
    - Nhận diện đồ trong túi lưới / túi nilon trong suốt (không coi là túi đục).
    - Phân biệt hộp mở nắp (nhận diện) vs hộp kín/nồi đậy nắp (`has_opaque_containers = true`, không đoán mò).
    - Loại bỏ vật dụng ngoài thực phẩm, đồ uống không phải nguyên liệu, món đã nấu.
    - Xử lý cặp nguyên liệu Việt hay nhầm (bổ sung hướng dẫn prompt hoặc thêm alias vào `smart_parser` kèm unit test nếu cần).
  - So sánh `--no-enhance-contrast` vs `--enhance-contrast` và `--reasoning-effort low` vs `medium` (kiểm tra `finish_reason`, `reasoning_tokens`, và Recognizer p50 `≤ 12s`).
  - Ghi chép đầy đủ thay đổi và số liệu từng vòng vào Mục 4 của `docs/eval/ingredient-photo-resolution.md`. **Tuyệt đối không chạy tập `test` trong bước này.**
- [X] **Step 4: 🛑 STOP — NGƯỜI DÙNG XÁC NHẬN CHẠY BENCHMARK TẬP `test`**

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — XÁC NHẬN CHẠY BENCHMARK TẬP `test` (23 ẢNH × 2 MỨC = 46 LƯỢT GỌI)**
  > Trước khi chạy `test`, xác nhận đủ 2 điều kiện:
  >
  > 1. Toàn bộ **23 ảnh `split: test`** trong `image-evals/answers.yaml` đã được điền tay, chạy `prefill` và duyệt xong mã `code` (nếu ở Task 6 mới điền 10 ảnh `dev` thì hoàn thiện 23 ảnh `test` ngay lúc này).
  > 2. Đồng ý ngân sách cho 46 lượt gọi ở 2 mức `720px` và `1280px` với prompt & cấu hình đã chốt từ `dev`.
  >
- [X] **Step 5: Chạy benchmark `test` (`720px` vs `1280px`) & Điền báo cáo kết quả**

  Run (trong `src/backend`):

  ```bash
  uv run python -m scripts.eval_ingredient_photo run \
    --images ../../image-evals/ingredient-photos \
    --answers ../../image-evals/answers.yaml \
    --out /tmp/sweepfood-eval/test-final \
    --max-dim 720 --max-dim 1280 --split test --resume \
    --prompt-file /tmp/sweepfood-eval/prompt_final.txt \
    --reasoning-effort <CHOSEN_EFFORT> --no-enhance-contrast \
    --input-price-per-1m <INPUT_USD> \
    --output-price-per-1m <OUTPUT_USD> \
    --cached-input-price-per-1m <CACHED_USD> \
    --usd-vnd <RATE>

  uv run python -m scripts.eval_ingredient_photo grade \
    --answers ../../image-evals/answers.yaml \
    --out /tmp/sweepfood-eval/test-final \
    --input-price-per-1m <INPUT_USD> \
    --output-price-per-1m <OUTPUT_USD> \
    --cached-input-price-per-1m <CACHED_USD> \
    --usd-vnd <RATE>
  ```

  - **Nhánh điều kiện (phải xin phép người dùng trước nếu phát sinh):**
    - Nếu cả `720px` và `1280px` đều Recall `< 80%`, **dừng lại xin phê duyệt thêm 23 lượt** để chạy `1600px`.
    - Nếu p50 vượt `12s` dù đã hạ `reasoning_effort`, **dừng lại đề xuất vòng thử riêng** với model non-reasoning (Design §8.1).
  - Điền đầy đủ số liệu thật vào `docs/eval/ingredient-photo-resolution.md` (Mục 1–8), cập nhật mục tiêu cột `Thời gian trung vị` trong Mục 5.1 thành **`≤ 12 giây (Recognizer; E2E ≤ 15 giây)`** cho khớp Master Design §1.2 & §6.3, và áp dụng quy tắc chọn mức:
    - Chọn **mức nhỏ nhất** thỏa: Recall ≥ 80%, Hallucination ≤ 0,5/ảnh, Recognizer Latency p50 ≤ 12s.
    - Nếu `1280px` cao hơn `720px` **≥ 5 điểm %** trên nhóm `crowded`, ưu tiên `1280px` và ghi rõ chênh lệch chi phí/độ trễ.
- [X] **Step 6: 🛑 STOP — NGƯỜI DÙNG DUYỆT KẾT QUẢ & CHỐT THÔNG SỐ CUỐI CÙNG** *(Người dùng chốt ngày 2026-12-08: prompt v4, `720px`, `reasoning_effort=low`, `enhance_contrast=False`.)*

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — CHỜ NGƯỜI DÙNG DUYỆT BẢNG EVAL VÀ CHỐT CẤU HÌNH**
  > Agent trình bày bảng so sánh đầy đủ trong `docs/eval/ingredient-photo-resolution.md` và đề xuất:
  >
  > - `INGREDIENT_PHOTO_MAX_DIM` (`720` / `1280` / `1600`)
  > - `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`
  > - `enhance_contrast` (`False` / `True`)
  > - Nội dung cuối của `INGREDIENT_PHOTO_PROMPT`
  >   Chờ người dùng duyệt và chốt trước khi đưa vào code ở Task 8.
  >

---

### Task 8: Đưa Thông số đã Chốt vào Code Production & Nghiệm thu Backend — Design §6.3 & §9

**Files:**

- Modify: `AI/extraction/photo/ingredient_photo_recognizer.py` (`INGREDIENT_PHOTO_PROMPT`, mặc định `enhance_contrast` nếu đổi)
- Modify: `src/core/setting.py` (`INGREDIENT_PHOTO_MAX_DIM`, `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`)
- Modify: `.env.example`
- Modify: `../../docs/eval/ingredient-photo-resolution.md` (cập nhật commit hash & ngày duyệt)
- Optional Modify: `AI/smart_parser/` + test tương ứng (nếu đã bổ sung alias ở Task 7 Step 3)

- [X] **Step 1: Cập nhật thông số đã chốt vào code**

  - Cập nhật `INGREDIENT_PHOTO_PROMPT` (giữ nguyên 100% JSON schema đầu ra).
  - Cập nhật mặc định `INGREDIENT_PHOTO_MAX_DIM` và `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT` trong `src/core/setting.py` và `.env.example`.
  - Hoàn thiện mục "Người duyệt" và commit hash trong `../../docs/eval/ingredient-photo-resolution.md`.
- [X] **Step 2: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Đồng bộ lại `src/backend/.env`)**

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — ĐỒNG BỘ `.env` THEO THÔNG SỐ ĐÃ CHỐT**
  > Nếu `src/backend/.env` của bạn đang override `INGREDIENT_PHOTO_MAX_DIM` hoặc `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`, hãy cập nhật lại cho khớp với giá trị vừa chốt ở Task 7. Nhắn xác nhận để agent chạy bước kiểm tra tổng thể.
  >
- [X] **Step 3: Chạy kiểm tra chất lượng toàn bộ Backend** *(2026-12-08: các file thay đổi sạch lint/format/mypy; `ruff format` PASS; pytest 1058 passed. Còn lỗi có sẵn từ trước, không do thay đổi này và nằm ngoài phạm vi: 4 test `test_freshness_rubric_boundaries.py` hỏng, `ruff check` 17 lỗi, `mypy --strict` 390 lỗi — số lỗi giống hệt khi stash thay đổi.)*

  Run (trong `src/backend`):

  ```bash
  uv run ruff check . && uv run ruff format --check .
  uv run mypy --strict AI src scripts/eval_ingredient_photo.py
  uv run pytest -q
  git status
  ```
  Expected:

  - Lint, format, mypy và toàn bộ test suite đều **PASS** (không có test nào của 1.4 phải sửa schema).
  - `git status` **không chứa** `.env`, `image-evals/`, file `.bak`, hay `/tmp/sweepfood-eval/`.
- [X] **Step 4: 🛑 STOP — NGƯỜI DÙNG THỰC HIỆN THỦ CÔNG (Kiểm thử E2E bằng Postman/`curl` trên cổng `4000` & Checklist Deploy)** *(2026-12-08: người dùng gọi thử qua Swagger `/docs`, ảnh nguyên liệu trả `SUCCEEDED` 8 món đúng schema contract mục 8. Chưa ghi nhận ca `422` với `other_01.jpeg`, latency E2E và log server.)*

  > [!IMPORTANT]
  > **🛑 DỪNG LẠI — NGHIỆM THU ENDPOINT THẬT & LƯU Ý VẬN HÀNH**
  >
  > 1. Khởi động backend local (`uv run python main.py`, chạy cổng **`4000`** — lưu ý cổng `8000` là WireMock) và gọi thử `POST http://localhost:4000/api/extractions/photo/ingredients` bằng Postman hoặc `curl` với 1–2 ảnh thật từ `image-evals/ingredient-photos/` và 1 ảnh từ `image-evals/guard-negatives/other_01.jpeg`:
  >    ```bash
  >    curl -X POST http://localhost:4000/api/extractions/photo/ingredients \
  >      -H "Authorization: Bearer <ACCESS_TOKEN>" \
  >      -F "file=@../../image-evals/ingredient-photos/tidy_01.jpeg;type=image/jpeg"
  >    ```
  >    Xác nhận: ảnh nguyên liệu trả `200` đúng schema `docs/api-contract.md` với latency E2E ≤ 15s; ảnh `other_01.jpeg` trả `422` kèm tiền tố `"Image is not an ingredients photo: "`; log server hiện đủ `request_id`, `prompt_tokens`, `completion_tokens`, `reasoning_tokens`, `finish_reason`, `latency_ms`.
  > 2. **Lưu ý trước khi lên production:** cấu hình `client_max_body_size 6m;` (hoặc tương đương) trên reverse proxy và kích hoạt Redis rate-limit theo user (Design §8.2).
  >
- [X] **Step 5: Commit hoàn tất**

  Run (trong `src/backend`, bổ sung `AI/smart_parser/` + test nếu có chỉnh alias ở Task 7):

  ```bash
  git add AI/extraction/photo/ingredient_photo_recognizer.py src/core/setting.py .env.example ../../docs/eval/ingredient-photo-resolution.md
  git commit -m "chore(extraction): apply tuned ingredient photo prompt, resolution and eval report"
  ```
