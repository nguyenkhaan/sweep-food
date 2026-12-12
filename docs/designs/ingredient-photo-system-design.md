# Thiết kế hệ thống: Nhập nhanh nguyên liệu qua hình ảnh (`POST /extractions/photo/ingredients`)

> **Trạng thái:** Bản thiết kế tổng thể (Master Design — đã qua rà soát độc lập đối chiếu với codebase thực tế).
> **Nguồn sự thật về contract:** `docs/api-contract.md` (mục 8 — `POST /extractions/photo/ingredients`).
> **Tài liệu chi tiết liên quan:**
> - Backend baseline (việc 1.3, 1.4): `docs/designs/ingredient-photo-backend.md`
> - Frontend integration (việc 1.5, 1.6): `docs/designs/ingredient-photo-frontend.md`
> - Prompt & độ phân giải eval (việc 1.2): `docs/designs/ingredient-photo-prompt-eval.md`
> - Bảng số liệu đo: `docs/eval/ingredient-photo-resolution.md`

---

## 1. Bối cảnh & Mục tiêu

### 1.1. Bài toán
Người dùng ứng dụng di động **SweepFood** muốn nhập nhanh nhiều nguyên liệu vào kho (`pantry`) bằng cách **chụp hoặc tải lên ảnh tủ lạnh, ngăn đá, khay đồ đi chợ hoặc nguyên liệu bày trên bàn**. Hệ thống phải:
1. Lọc ảnh không hợp lệ (ảnh người, cảnh, món đã nấu, hóa đơn, tài liệu khác) trước khi gọi model thị giác đắt tiền.
2. Nhận diện danh sách các nguyên liệu **nhìn thấy rõ**, tránh bịa món trong hộp kín/túi đục.
3. Chuẩn hóa tên tiếng Việt và ánh xạ sang danh mục nguyên liệu chuẩn (`master_ingredients` + `ingredient_categories`) để tương thích với luồng lưu kho, kiểm tra độ tươi (FreshCheck) và gợi ý món ăn.
4. Trả về danh sách để người dùng duyệt/chỉnh sửa số lượng trên app trước khi lưu vào kho (`persisted: false`).

### 1.2. Mục tiêu định lượng (Success Criteria)

| Chỉ số | Định nghĩa | Mục tiêu |
| :--- | :--- | :--- |
| **Tỷ lệ nhận đúng (Recall)** | Tổng món nhận đúng / Tổng món `visible` trên tập `test` | ≥ 80% |
| **Món bịa (Hallucination)** | Tổng món bịa / Tổng số ảnh trên tập `test` (sau khi chạy cùng bước dedup như production) | ≤ 0,5 món/ảnh |
| **Khớp catalog** | Món nhận đúng có mã trùng mã chuẩn trong đáp án / Tổng món nhận đúng có mã catalog hợp lệ | ≥ 85% |
| **Độ chính xác Guard (4 lớp)** | Phân loại đúng 4 nhóm (`ingredients_photo`, `food_label`, `invoice`, `other`) trên 46 ảnh `image-evals/`; riêng ảnh rác (`invoice_*`/`other_*`) phải bị chặn | ≥ 95% tổng thể (đã đạt **46/46** trên bộ hiện tại) |
| **Độ trễ trung vị (Latency p50)** | Tổng thời gian E2E của endpoint `POST /api/extractions/photo/ingredients` (bao gồm upload + Guard + Recognizer + DB) | **≤ 15 giây** E2E (ngưỡng riêng cho Recognizer trong eval 1.2: **≤ 12 giây** để chừa headroom cho Guard + mạng) |
| **Chi phí / lượt** | Tính từ `prompt_tokens`, `completion_tokens` (tách riêng `cached_tokens` và `reasoning_tokens`) | Ghi số liệu thật để cân đối gói Free/Premium |

### 1.3. Phạm vi & Phi mục tiêu (Non-Goals)
- **Trong phạm vi:** Kiến trúc end-to-end (Mobile FE ↔ FastAPI BE ↔ AI Pipeline ↔ PostgreSQL Catalog), các điểm gia cố Backend cho ảnh chụp di động và kiểm soát deadline/token, bộ công cụ đánh giá tự động trên `image-evals/`, tích hợp Flutter tái sử dụng màn duyệt hiện có, và chiến lược kiểm soát chi phí/độ trễ/bảo mật.
- **Ngoài phạm vi:**
  - Không tự động ghi vào bảng `inventory_batches` từ endpoint trích xuất (người dùng bắt buộc duyệt).
  - Không ước lượng khối lượng (`GRAM`/`KG`) từ ảnh đơn 2D; chỉ đếm đơn vị rời nhìn rõ (`PIECE`/`PACK`).
  - Không thay đổi contract JSON đã chốt trong `docs/api-contract.md` (chỉ đề xuất làm rõ câu chữ về giới hạn nén ảnh >5MB phía FE).
  - Không nhận diện món ăn đã nấu chín hoặc đồ không phải thực phẩm.

---

## 2. Đánh giá hiện trạng & Phân ranh giới Tái sử dụng vs Xây mới

Qua rà soát trực tiếp codebase, phần lõi Backend cho endpoint này (việc 1.3 & 1.4) đã được triển khai, nhưng còn thiếu **gia cố xử lý ảnh & độ ổn định vận hành** (EXIF, MIME fallback, file hỏng, deadline timeout, ngân sách reasoning token), **hệ thống eval (1.2)**, và **tích hợp Flutter (1.5 & 1.6)**.

| Thành phần | Vị trí trong dự án | Hiện trạng | Quyết định thiết kế |
| :--- | :--- | :--- | :--- |
| **API Route & DTO** | `src/backend/src/module/extractions/extraction_route.py`, `extraction_dto.py` | Đã có `POST /extractions/photo/ingredients` (mount dưới `/api` tại `src/app.py`), Pydantic `extra="forbid"`, enum thực tế là `PhotoConfidence` và `PhotoUnit`. | **Tái sử dụng** + thêm đọc upload giới hạn kích thước và truyền `request_id` vào log. |
| **Gộp, xếp hạng & cảnh báo** | `src/backend/src/module/extractions/photo_line_items.py` | Đã có gộp trùng theo `master_ingredient_id`/tên NFC, xếp hạng `HIGH→MEDIUM→LOW`, cắt 30 dòng, sinh 5 mã warning. | **Tái sử dụng nguyên trạng** (và tái dùng logic dedup trong script eval). |
| **Image Guard** | `src/backend/AI/extraction/ocr/image_guard.py`, `scripts/check_image_guard.py` | Đã hỗ trợ 4 nhóm (`food_label`, `invoice`, `ingredients_photo`, `other`), đã đạt **46/46** trên toàn bộ `image-evals/`. Đang hardcode `data:image/webp;base64,...`. | **Tái sử dụng** + đọc `mime_type` động từ preprocessor + chạy hồi quy lại trên 46 ảnh sau khi sửa preprocessor. |
| **Image Preprocessor** | `src/backend/AI/extraction/ocr/image_preprocessor.py` | Resize + WebP đã có, nhưng: (1) thiếu `exif_transpose` trước `convert("RGB")`, (2) bật cứng `enhance_contrast=True`, (3) fallback JPEG/raw bytes không trả `mime_type`, (4) ảnh hỏng lọt thẳng lên OpenAI, (5) PNG alpha không composite nền. | **Gia cố (Sửa bắt buộc — Mục 5.1).** |
| **Vision Recognizer & OpenAI Client** | `src/backend/AI/extraction/photo/ingredient_photo_recognizer.py`, `AI/llm/openai_client.py`, `src/core/setting.py` | Đã gọi OpenAI Vision và parse JSON. Tuy nhiên: (1) worst-case timeout + retry vượt xa 75s của FE và `OPENAI_TIMEOUT_SECONDS` lệch nhau giữa `setting.py` (30s) và `.env.example` (60s); (2) `max_completion_tokens=2048` dễ cắt cụt JSON khi bật `reasoning_effort=medium`; (3) không strip markdown JSON fence; (4) không trả `usage`/`finish_reason` cho eval và chưa nhận `reasoning_effort`/`enhance_contrast` qua constructor. | **Gia cố & Mở rộng (Mục 5.2 – 5.4).** |
| **Catalog Enrichment & DB Map** | `src/backend/AI/extraction/pantry_parser.py`, `AI/extraction/service.py`, `extraction_service.py` | Đã có `enrich_item()` + `_master_info_by_code()` (1 SQL query). `enrich_item()` hiện chạy sync trong event loop và quét thêm FreshCheck KB không dùng đến. | **Tái sử dụng** + tối ưu gọi `resolve_master_ingredient()` (hoặc `asyncio.to_thread`) và bổ sung alias sau vòng eval `dev`. |
| **Hệ thống Eval (1.2)** | `src/backend/scripts/eval_ingredient_photo.py` (chưa có) | Chưa có script `prefill`/`run`/`grade`; `image-evals/answers.yaml` còn trống; `docs/eval/ingredient-photo-resolution.md` chưa có số liệu. | **Xây mới** theo thiết kế Mục 6. |
| **Frontend Ingestion (1.5, 1.6)** | `src/frontend/lib/features/ingest/` | Mới có `label`, `receipt`, `voice`. `ScanJobDto.fromJson` ép `type=receipt` và `1.0 g`; `ReceiptReviewScreen` dùng `ListView` eager (gây bão FreshCheck với 30 món), thiếu chống double-tap, leak controller ở `_editItem`; `ScanFailedScreen` chưa nhận lý do lỗi. | **Mở rộng & tái sử dụng** `CameraCaptureScreen` + `ReceiptReviewScreen` + gia cố các điểm nghẽn UI (Mục 7). |

---

## 3. Kiến trúc tổng thể (End-to-End Architecture)

### 3.1. Sơ đồ luồng dữ liệu

```mermaid
flowchart LR
    subgraph Mobile["Flutter App (src/frontend)"]
        A["AddEntryChooserSheet<br/>Chọn 'Chụp nguyên liệu'"] --> B["CameraCaptureScreen<br/>Chụp hoặc chọn ảnh (giới hạn <= 5MB)"]
        B --> C["ScanRemoteDataSource<br/>POST multipart file"]
        H["ReceiptReviewScreen<br/>(Lazy ListView.builder + duyệt)"] --> I["POST /inventory/batches<br/>(Lưu tuần tự + chống trùng)"]
    end

    subgraph Backend["FastAPI Backend (src/backend)"]
        C --> D["extraction_route.py<br/>JWT Auth + Read bounded <= 5MB + MIME"]
        D --> E1["Preprocess Guard<br/>EXIF + 720px + dynamic MIME"]
        E1 --> F{"OpenAIImageGuard<br/>gpt-4o-mini, detail: low"}
        F -- "invoice / other" --> F1["HTTP 422<br/>Không gọi model chính"]
        F -- "ingredients_photo / food_label" --> E2["Preprocess Photo<br/>EXIF + max_dim + enhance_contrast=False"]
        E2 --> G["OpenAIIngredientPhotoRecognizer<br/>detail: high, deadline budget"]
        G --> J["CatalogPantryParser<br/>Chuẩn hóa tên & tra mã source_code"]
        J --> K["PostgreSQL<br/>1 query map master_ingredient_id + category"]
        K --> L["build_photo_line_items<br/>Gộp trùng, sort HIGH→LOW, cap 30, warnings"]
    end

    L -- "HTTP 200 (persisted: false)" --> H
    F1 -- "HTTP 422" --> M["ScanFailedScreen<br/>(Lý do cụ thể theo lỗi)"]
    G -- "HTTP 502 / 503 / 504" --> M
```

### 3.2. Sơ đồ tuần tự xử lý Request

```mermaid
sequenceDiagram
    actor User
    participant App as Flutter App
    participant API as FastAPI ExtractionService
    participant Guard as OpenAIImageGuard (gpt-4o-mini)
    participant Vision as OpenAIIngredientPhotoRecognizer
    participant Parser as CatalogPantryParser (in-process)
    participant DB as PostgreSQL

    User->>App: Chụp/chọn ảnh tủ lạnh (nén nếu > 5MB)
    App->>API: POST /api/extractions/photo/ingredients (Bearer JWT, multipart file)
    API->>API: Sinh request_id; đọc tối đa 5MB+1B; kiểm tra MIME & giải mã ảnh hợp lệ
    Note over API,Vision: End-to-end AI deadline budget ≤ 60s (Guard ≤ 12s, Recognizer = thời gian còn lại ≤ 45s)
    API->>Guard: Preprocess (EXIF + alpha + 720px) → classify()
    alt Category không thuộc {ingredients_photo, food_label}
        Guard-->>API: Verdict(other/invoice, reason tiếng Việt)
        API-->>App: 422 Unprocessable Content
        App-->>User: Mở ScanFailedScreen kèm lý do tiếng Việt từ Guard
    else Hợp lệ
        Guard-->>API: Verdict(ingredients_photo/food_label)
        API->>Vision: Preprocess (EXIF + alpha + max_dim, enhance_contrast=False) → recognize_with_metadata()
        Vision-->>API: RecognizedPhoto(items[], has_opaque_containers) + RecognitionMetadata
        API->>Parser: Tra mã catalog cho từng món (resolve_master_ingredient)
        Parser-->>API: {name, code}
        API->>DB: SELECT source_code, id, category_name WHERE source_code IN (...)
        DB-->>API: Mapping master_info
        API->>API: build_photo_line_items() → gộp, sort, cap 30, warnings, status
        API-->>App: 200 OK IngredientPhotoExtractionResponse (persisted=false)
        App-->>User: Mở màn Duyệt nguyên liệu (ReceiptReviewScreen)
    end
```

---

## 4. Hợp đồng API & Quy tắc dữ liệu (API Contract)

Giữ nguyên 100% schema JSON đã chốt trong `docs/api-contract.md` mục 8.

### 4.1. Request
- **Endpoint tương đối (`ApiPaths`, sau `API_BASE_URL` kết thúc bằng `/api`):** `POST /extractions/photo/ingredients`
- **Đường dẫn đầy đủ trên FastAPI (`src/backend/src/app.py`):** `POST /api/extractions/photo/ingredients`
- **Auth:** `Authorization: Bearer <access_token>` (bắt buộc)
- **Content-Type:** `multipart/form-data`
- **Field:** `file` — định dạng `image/jpeg`, `image/png`, `image/webp`; tối đa `EXTRACTION_MAX_IMAGE_SIZE` (5 MB).

### 4.2. Response (`200 OK`)

```json
{
  "request_id": "550e8400-e29b-41d4-a716-446655440000",
  "status": "PARTIAL",
  "provider": "SWEEP_FOOD_AI",
  "raw_text": "",
  "fields": {
    "line_items": [
      {
        "name": "Trứng gà",
        "raw_name": "trứng gà",
        "master_ingredient_id": "a1b2c3d4-...",
        "category": "Trứng và sản phẩm chế biến",
        "quantity": 6,
        "unit": "PIECE",
        "confidence": "HIGH",
        "note": "khay trứng ở cánh tủ"
      },
      {
        "name": "Rau muống",
        "raw_name": "rau muống",
        "master_ingredient_id": "e5f6a7b8-...",
        "category": "Rau, quả, củ dùng làm rau",
        "quantity": null,
        "unit": null,
        "confidence": "LOW",
        "note": "trong túi lưới ngăn dưới"
      }
    ]
  },
  "confidence": {},
  "warnings": ["ITEMS_IN_OPAQUE_CONTAINERS", "LOW_CONFIDENCE_ITEMS"],
  "persisted": false
}
```

> **Lưu ý triển khai:** Code backend hiện dùng tên enum `PhotoConfidence` và `PhotoUnit` (tương ứng `IngredientConfidence` và `PhotoQuantityUnit` trong bản thiết kế backend cũ). Trường `raw_name` giữ nguyên chuỗi đã `strip()` từ model (prompt yêu cầu chữ thường, code không ép hạ chữ).

### 4.3. Quy tắc nghiệp vụ cốt lõi (Business Rules)

1. **Ràng buộc `quantity` và `unit`:** Cả hai phải cùng có hoặc cùng `null` (Pydantic validator kiểm tra chéo). Chỉ chấp nhận `PIECE` hoặc `PACK` khi đếm rõ bằng mắt; không bao giờ ước lượng khối lượng (`GRAM`/`KG`). Số thập phân cho `PIECE` làm tròn xuống (`floor`), nếu `≤ 0` thì đưa cả hai về `null`.
2. **Gộp dòng trùng (Deduplication):**
   - Khóa gộp: `master_ingredient_id` nếu khớp catalog; ngược lại là `unicodedata.normalize("NFC", name).casefold().strip()`.
   - Cộng dồn `quantity` chỉ khi cả hai dòng đều có số và cùng `unit`; nếu không, giữ giá trị của dòng xuất hiện trước.
   - `confidence` sau gộp lấy mức **thấp hơn** (`LOW` < `MEDIUM` < `HIGH`) để không che giấu độ bất định.
   - `note` lấy giá trị đầu tiên khác `null`.
3. **Sắp xếp & Giới hạn:** Sắp xếp ổn định theo `HIGH` → `MEDIUM` → `LOW`, cắt tối đa `MAX_PHOTO_LINE_ITEMS = 30`.
4. **Thứ tự `warnings` & Trạng thái `status`:**
   - Thứ tự cố định: `NO_ITEMS_EXTRACTED` → `ITEMS_IN_OPAQUE_CONTAINERS` → `LOW_CONFIDENCE_ITEMS` → `UNMATCHED_ITEMS` → `ITEMS_TRUNCATED`.
   - `line_items` rỗng → `status = FAILED` (vẫn HTTP `200`).
   - Có món và `warnings` rỗng → `status = SUCCEEDED`.
   - Có món và có ít nhất 1 warning → `status = PARTIAL`.

### 4.4. Ma trận xử lý lỗi (Error Matrix)

| Tình huống | HTTP Status | Hành vi Backend (`exceptions.py` / `openai_client.py`) | Hành vi Frontend (xem Mục 7.1 — `ScanFailedArgs`) |
| :--- | :---: | :--- | :--- |
| Chưa đăng nhập / Token hết hạn | `401` | Auth middleware từ chối | Refresh token hoặc đưa về đăng nhập |
| File rỗng, > 5MB, sai MIME, hoặc file ảnh hỏng không giải mã được | `422` | `_validate_image()` / Pillow decode check ném `ExtractionValidationError` | Mở `ScanFailedScreen` với thông báo l10n *"Ảnh không hợp lệ hoặc quá lớn"* (không hiện raw chuỗi tiếng Anh) |
| Ảnh rác / hóa đơn / món đã nấu / ảnh màn hình | `422` | `ImageGuard` chặn trước khi gọi Vision, `detail` bắt đầu bằng `"Image is not an ingredients photo: <reason>"` | Mở `ScanFailedScreen`, bỏ tiền tố tiếng Anh và hiển thị trực tiếp `<reason>` tiếng Việt từ guard |
| Upstream lỗi `500/502/504`, trả JSON hỏng/cắt cụt hoặc model từ chối | `502` | `ExtractionBadResponseError` | Mở `ScanFailedScreen` báo lỗi xử lý AI + nút thử lại |
| Thiếu `OPENAI_API_KEY`, upstream `401/403/429/503`, hoặc `httpx.NetworkError` | `503` | `ExtractionUnavailableError` | Mở `ScanFailedScreen` báo dịch vụ AI tạm bận + thử lại sau |
| `httpx.TimeoutException` hoặc hết tổng deadline budget | `504` | `ExtractionTimeoutError` | Mở `ScanFailedScreen` báo quá thời gian chờ + gợi ý chụp rõ/gần hơn |
| Ảnh hợp lệ nhưng không có món rõ | `200` | `status: "FAILED"`, `warnings: ["NO_ITEMS_EXTRACTED"]` | FE coi là không có kết quả → mở `ScanFailedScreen` (tiêu đề `scanFailIngredientsTitle`) |

---

## 5. Thiết kế chi tiết Backend & Các điểm gia cố (Hardening)

Phần lớn backend đã có sẵn ở `src/backend/AI/extraction/` và `src/backend/src/module/extractions/`. Cần bổ sung **4 điểm gia cố kỹ thuật bắt buộc** trước khi chạy eval và tích hợp app:

### 5.1. Tiền xử lý ảnh an toàn cho ảnh Mobile (`image_preprocessor.py` + callers)
- **Các lỗ hổng hiện tại:**
  1. Thiếu `ImageOps.exif_transpose(img)` → ảnh chụp dọc từ iOS/Android có thể bị xoay ngang khi lưu WebP (do mất thẻ EXIF orientation).
  2. `encode_image_to_base64()` bật cứng `enhance_contrast=True` (tối ưu cho chữ mờ hóa đơn, dễ làm lệch màu tự nhiên của rau/thịt).
  3. Khi `img.save(..., format="WEBP")` lỗi và fallback sang `JPEG`, hàm không trả về `mime_type`, trong khi cả `OpenAIImageGuard`, `OpenAIIngredientPhotoRecognizer` và `OpenAIVisionOCR` đều ghi cứng `data:image/webp;base64,...`.
  4. Ảnh PNG có kênh alpha (như `tidy_10.png`, `tidy_11.png` trong `image-evals/`) khi `convert("RGB")` trực tiếp bị biến nền trong suốt thành nền đen.
  5. Khi `Image.open()` gặp `UnidentifiedImageError` (file hỏng hoặc giả mạo header `Content-Type`), hàm lặng lẽ trả thẳng raw bytes rác lên OpenAI đốt token và gây 502 thay vì chặn 422.
- **Thiết kế sửa đổi:**
  - Thứ tự xử lý bắt buộc trong `preprocess_image_bytes()`:
    1. `Image.open(io.BytesIO(image_bytes))` — nếu lỗi giải mã, ném `InvalidImageError` (hoặc truyền tham số `strict: bool = True` cho production path để `ExtractionService` chuyển thành `ExtractionValidationError` → HTTP `422`, chỉ giữ fallback raw bytes cho mock test nếu cần).
    2. `img = ImageOps.exif_transpose(img)` — **bắt buộc chạy TRƯỚC `convert("RGB")`** vì `convert()` tạo ảnh mới làm mất `img.info["exif"]`.
    3. Nếu ảnh có alpha (`img.mode in ("RGBA", "LA")` hoặc `"transparency" in img.info`), composite lên nền trắng trước khi `convert("RGB")`.
    4. Downscale giữ tỷ lệ bằng `Image.Resampling.LANCZOS` nếu `max(w, h) > max_dim`.
    5. Chỉ gọi `ImageOps.autocontrast(img)` khi `enhance_contrast=True`.
    6. Lưu `WEBP` (fallback `JPEG`) **không kèm EXIF** (tự động xóa GPS/camera metadata) và trả thêm `"mime_type"` (`"image/webp"` hoặc `"image/jpeg"`) + `"encoded_bytes"` trong `stats`.
  - Mở tham số tùy chọn `enhance_contrast: bool = True` trong `encode_image_to_base64()` (giữ tương thích ngược cho `OpenAIVisionOCR` và `OpenAIImageGuard`).
  - Cập nhật `OpenAIImageGuard`, `OpenAIIngredientPhotoRecognizer` (và `OpenAIVisionOCR`) dùng `f"data:{stats['mime_type']};base64,{encoded}"` thay vì hardcode `image/webp`.

### 5.2. Chuỗi Timeout & Tổng Deadline Budget (Sửa lệch FE 75s vs BE retry)
- **Vấn đề hiện tại:**
  - `setting.py:170` đặt mặc định `OPENAI_TIMEOUT_SECONDS = 30`, lệch với `.env.example:62` (`60`).
  - `OpenAIClient` có `max_retries = 2` (tổng 3 lần thử) + backoff, chạy tuần tự cho cả Guard lẫn Recognizer → worst-case backend vượt **120–360 giây**, trong khi `AppConstants.aiUploadReceiveTimeout = 75s`. Khi FE cắt kết nối ở giây 75, BE vẫn chạy tiếp và trả tiền cho request mồ côi.
- **Thiết kế sửa đổi:**
  - Thống nhất mặc định `OPENAI_TIMEOUT_SECONDS = 45` (hoặc `60` đồng bộ giữa `setting.py` và `.env.example`).
  - Đặt **tổng deadline budget cho `process_ingredients_photo` là 55–60 giây** (luôn nhỏ hơn 75s của FE ít nhất 15s để FE nhận được phản hồi `504` rõ ràng thay vì tự ngắt kết nối):
    - `OpenAIImageGuard`: timeout riêng ngắn (`OPENAI_GUARD_TIMEOUT_SECONDS`, mặc định `12s`, `max_retries=1`).
    - `OpenAIIngredientPhotoRecognizer`: nhận `timeout = min(self.timeout, remaining_budget)` (tối đa `40–45s`), `max_retries=1`, và **không retry `httpx.TimeoutException`** nếu thời gian còn lại trong budget < 15s (vì retry chắc chắn sẽ hết budget và đốt thêm tiền).

### 5.3. Ngân sách Token, Reasoning Effort & Parse JSON an toàn (`ingredient_photo_recognizer.py`)
- **Vấn đề hiện tại:**
  1. Model mặc định là reasoning model (`gpt-5.6-terra`) với `OPENAI_OCR_REASONING_EFFORT=medium`, nhưng `max_completion_tokens` đang đặt cứng `2048`. Với reasoning model, trần `max_completion_tokens` bao gồm **cả reasoning tokens lẫn output JSON**. Ảnh tủ lạnh đông (20–30 món tiếng Việt kèm `note`) dễ chạm trần → `finish_reason == "length"` → JSON bị cắt dở → HTTP 502.
  2. Recognizer gọi thẳng `json.loads(message["content"])` mà không gỡ markdown fence (` ```json ... ``` `) như `OpenAIClient.create_chat_completion_json()`.
  3. Recognizer không trả `usage`/`finish_reason` ra cho script eval, và constructor chưa nhận `reasoning_effort` hay `enhance_contrast` để A/B test.
- **Thiết kế sửa đổi:**
  - Tách biến môi trường `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT` trong `setting.py` và `.env.example` (mặc định kế thừa `OPENAI_OCR_REASONING_EFFORT`, cho phép thử `low`/`minimal` riêng cho nhánh ảnh nguyên liệu).
  - Nâng trần `max_completion_tokens` lên **`4096`** khi có `reasoning_effort` (hoặc cấu hình `INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS`, mặc định `4096`) để tránh cắt cụt JSON trên ảnh `crowded`.
  - Bổ sung tham số tùy chọn `reasoning_effort: str | None = None` và `enhance_contrast: bool = False` vào `OpenAIIngredientPhotoRecognizer.__init__()`.
  - Tái sử dụng logic strip markdown JSON fence trước `json.loads()`, và kiểm tra `finish_reason == "length"` để log cảnh báo rõ khi output bị cắt.
  - Thêm dataclass bất biến `RecognitionMetadata` và method `recognize_with_metadata()`:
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
    Giữ `recognize(image_bytes) -> RecognizedPhoto` là wrapper gọi `recognize_with_metadata()` để không phá vỡ caller hiện tại.

### 5.4. Đọc Upload có giới hạn, Tối ưu Enrichment & Truy vết `request_id`
- **Đọc upload có giới hạn (`extraction_service.py`):** Đổi `await file.read()` thành đọc giới hạn `await file.read(EXTRACTION_MAX_IMAGE_SIZE + 1)` trước khi gọi `_validate_image()` (tránh request độc hại gửi hàng trăm MB chiếm RAM/disk trước khi bị chặn), kết hợp giới hạn `client_max_body_size` ở tầng reverse proxy.
- **Tối ưu tra cứu catalog (`AI/extraction/service.py`):** Thay vì gọi `self.pantry_parser.enrich_item({"name": item.name})` (vốn quét thêm FreshCheck KB để lấy `shelf_hours`, `nutrition`, `freshness_guide` rồi bỏ đi), dùng trực tiếp `resolve_master_ingredient(item.name)` trên `PantryItemMatcher` (hoặc tách helper nhẹ chạy trong `asyncio.to_thread` nếu danh sách lớn) — vẫn giữ nguyên quy tắc fallback tên chuẩn hóa khi không khớp.
- **Truy vết log:** Khởi tạo `request_id = uuid4()` đầu hàm `extract_ingredients_photo()` và gắn `request_id` vào cả log của Recognizer lẫn log tổng kết của `ExtractionService` để dễ đối chiếu độ trễ/chi phí từng lượt ở giai đoạn đo E2E (1.7).

---

## 6. Thiết kế hệ thống đánh giá Prompt & Độ phân giải (`image-evals/`)

### 6.1. Đặc thù bộ dữ liệu `image-evals/` hiện có
- **Tổng quan:**
  - `image-evals/ingredient-photos/`: **33 ảnh** (12 `tidy`, 10 `crowded`, 11 `single`), cạnh dài `554px – 3600px` (trung vị `1200px`), dung lượng `23 KB – 2.44 MB`. Lưu ý: hiện cả 33 ảnh đều có `EXIF orientation = 1` (chưa có ảnh xoay), nên nhánh `exif_transpose` sẽ được kiểm chứng bằng unit test tổng hợp (GĐ 2) và ảnh chụp trực tiếp trên điện thoại thật ở GĐ 5 (1.7).
  - `image-evals/guard-negatives/`: **13 ảnh** (`label_*`: 3, `invoice_*`: 4, `other_*`: 6) — đã qua kiểm chứng 46/46 cùng `ingredient-photos/` bằng `scripts/check_image_guard.py`. Lưu ý: 3 ảnh `label_*` được phân loại là `food_label` và **được chấp nhận** bởi `/photo/ingredients` theo contract.
  - `image-evals/answers.yaml`: đã chia sẵn **10 ảnh `dev`** (3 `tidy`, 4 `crowded`, 3 `single`) và **23 ảnh `test`** (9 `tidy`, 6 `crowded`, 8 `single`).
- **Những ca thực tế quan sát được từ bộ ảnh cần đưa vào hướng dẫn prompt:**
  1. **Túi lưới / túi nilon trong suốt** (vd: `tidy_01.jpeg`, `single_01.jpeg`): vẫn nhìn thấy rõ bên trong → **phải nhận diện**, không coi là túi đục.
  2. **Hộp mở nắp vs hộp đậy kín / nồi có nắp** (vd: `tidy_01.jpeg` có hộp đậu phụ mở nắp, `crowded_01.jpg` có hộp kín ngăn dưới và nồi inox): hộp mở nắp phải nhận diện; hộp/nồi kín không đoán mò và bật `has_opaque_containers = true`.
  3. **Vật dụng ngoài thực phẩm lẫn trong khung hình** (vd: đồ chơi nhỏ trên kệ, bàn tay cầm túi, chai nước lọc/đồ uống): phải loại bỏ.
  4. **Nguyên liệu Việt Nam dễ nhầm:** rau muống vs rau lang, hành lá vs hẹ, đậu phụ trắng vs phô mai, cà chua bi vs dâu tây → xử lý phối hợp giữa prompt và từ điển alias của `smart_parser`.

### 6.2. Kiến trúc Script `src/backend/scripts/eval_ingredient_photo.py`

Xây mới theo mô hình **tách biệt `prefill` → `run` → `grade`** để chấm lại nhiều lần không tốn phí API, dùng trực tiếp `OpenAIIngredientPhotoRecognizer.recognize_with_metadata()` và `CatalogPantryParser` khởi tạo từ `load_snapshot_from_bundle()` (giống `AI/extraction/service.py:246–251`):

```text
1. prefill:  Đọc answers.yaml → tra CatalogPantryParser (đã nạp snapshot bundle) điền `code` còn trống
             (chuẩn hóa bằng normalize_catalog_code để bỏ hậu tố ".0"; KHÔNG ghi đè mã đã có).
             Bảo toàn các comment hướng dẫn/phân nhóm trong answers.yaml (cập nhật tại chỗ dòng `code: ""`
             hoặc tạo file .bak trước khi ghi; không dùng yaml.safe_dump phá hủy comment).
             → BẮT BUỘC người kiểm tra duyệt tay lại mã trước khi sang bước 2.

2. run:      Chạy từng ảnh (split dev/test/all) qua OpenAIIngredientPhotoRecognizer.recognize_with_metadata()
             với các cờ: --max-dim (720, 1280, tùy chọn 1600), --prompt-file, --reasoning-effort,
             --enhance-contrast / --no-enhance-contrast, --repeats N.
             Sau nhận diện: chạy enrich + áp dụng ĐÚNG quy tắc gộp trùng của production (dedup theo
             source_code chuẩn hóa / tên NFC casefold + cắt tối đa 30 món) để tập dự đoán khớp hành vi API thật.
             Lưu JSON kết quả thô + full RecognitionMetadata (bao gồm raw_usage, cached_tokens,
             reasoning_tokens, finish_reason, latency_ms) vào --out (không commit).
             In tiến độ và chi phí ước tính cộng dồn sau mỗi ảnh để dừng kịp nếu vượt ngân sách.

3. grade:    Đọc --answers và --out, chạy thuật toán ghép 1-1 TẤT ĐỊNH (deterministic):
             - Thứ tự ưu tiên tập đích: ghép vào `visible` TRƯỚC, phần dư mới ghép vào `hidden`.
             - Thứ tự ưu tiên tiêu chí ghép: (1) cùng `code` đã chuẩn hóa → (2) tên chuẩn hóa NFC/casefold
               → (3) khớp `aliases`. Mỗi mục đáp án chỉ ghép tối đa 1 mục dự đoán.
             - Phân loại: trúng `visible` → Đúng (TP); trúng `hidden` → Bỏ qua (không phạt); còn lại → Bịa (FP).
             - Chỉ số Khớp catalog: so `source_code` (trên giả định snapshot bundle đồng bộ PostgreSQL);
               chỉ tính vào mẫu số những món nhận đúng mà đáp án có `code` khác rỗng.
             - Tính chi phí tách riêng input, cached_input (nếu truyền giá), và output (đã bao gồm reasoning).
             In bảng Markdown theo đúng khung `docs/eval/ingredient-photo-resolution.md`
             (tổng thể + tách theo scene tidy/crowded/single + top lỗi bịa/bỏ sót/khớp sai).
```

> **Lưu ý tooling:** Kiểm tra `types-PyYAML` trong `dev` dependencies của `src/backend/pyproject.toml` nếu đưa `scripts/` vào phạm vi `mypy --strict`.

### 6.3. Quy trình chốt thông số (Anti-overfitting Protocol)
1. **Tối ưu trên `dev` (10 ảnh) ở mức `1280px`:** tối đa 3 vòng chỉnh sửa `INGREDIENT_PHOTO_PROMPT`, đồng thời A/B test `enhance_contrast=False` vs `True` và `reasoning_effort=low` vs `medium`. Không đụng vào tập `test`.
2. **Đo khách quan trên `test` (23 ảnh):** chạy đúng 1 bộ prompt và cờ đã chốt ở `720px` và `1280px` (chỉ chạy thêm `1600px` nếu cả hai đều Recall < 80%).
3. **Quy tắc chọn mức độ phân giải:**
   - Chọn **mức nhỏ nhất** đạt đồng thời: Recall ≥ 80%, Hallucination ≤ 0,5/ảnh, **Latency p50 của Recognizer ≤ 12s** (để tổng E2E gồm Guard + mạng giữ ở mức ≤ 15s).
   - Nếu `1280px` cao hơn `720px` **≥ 5 điểm phần trăm** trên nhóm `crowded`, ưu tiên `1280px` và ghi rõ chênh lệch chi phí/độ trễ vào `docs/eval/ingredient-photo-resolution.md`.
4. **Đưa vào code production:** cập nhật `INGREDIENT_PHOTO_PROMPT`, `INGREDIENT_PHOTO_MAX_DIM`, `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT` và mặc định `enhance_contrast`; giữ nguyên schema JSON đầu ra.

---

## 7. Thiết kế tích hợp Mobile Frontend (Flutter)

Tuân thủ nguyên tắc **tái sử dụng tối đa** kiến trúc `features/ingest` hiện có, đồng thời xử lý các điểm nghẽn UI/UX bộc lộ khi chuyển từ hóa đơn 3–5 món sang tủ lạnh 6–30 món (chi tiết key l10n & widget xem `docs/designs/ingredient-photo-frontend.md`).

### 7.1. Kiến trúc phân lớp & Danh sách file cập nhật

| Tầng | File cần cập nhật | Thay đổi chính |
| :--- | :--- | :--- |
| **Domain** | `scan_type.dart`, `pantry_item.dart`, `parsed_item_draft.dart`, `scan_job.dart`, `scan_repository.dart`, `core/error/failure.dart` | Thêm `ScanType.ingredientsPhoto`, `PantrySource.photoScan`, enum `AiConfidence { high, medium, low }`, `aiNote`, `ScanJob.warnings`, `ScanRepository.scanIngredientsPhoto()`, và `MissingQuantityFailure`. |
| **Data** | `api_paths.dart`, `scan_job_dto.dart`, `scan_repository_impl.dart`, `mock_api_client.dart`, `assets/mock/scan_ingredients_photo.json` | Thêm `ApiPaths.extractionPhotoIngredients = '/extractions/photo/ingredients'`. Sửa `ScanJobDto.fromJson` nhánh `line_items`: giữ `type` theo `fallbackType`; với `ingredientsPhoto` để `quantity = 0` khi backend trả `null` (giữ nguyên mặc định `1.0 g` cho `receipt` để không gây hồi quy). Đọc `confidence`, `note`, `warnings`. Thêm fixture mock 8 món. |
| **Presentation (Capture & Failed)** | `add_entry_chooser_sheet.dart`, `camera_capture_screen.dart`, `scan_controller.dart`, `viewfinder_overlay.dart`, `scan_failed_screen.dart`, `app_router.dart`, `app_vi.arb`, `app_en.arb` | Thêm thẻ "Chụp nguyên liệu" → `scanCamera?mode=ingredients`. Thêm `CameraScanMode.ingredients` (khung ngắm rộng, hỗ trợ **cả chụp trực tiếp lẫn chọn ảnh thư viện**). Mở `ReceiptReviewScreen` chỉ khi `job.hasItems`; ngược lại mở `ScanFailedScreen`. **Mở rộng `ScanFailedScreen` + `app_router.dart`** *(chủ đích nâng cấp so với bản cũ `ingredient-photo-frontend.md` §4.3)* nhận `ScanFailedArgs(type, failure)` để hiển thị lý do tiếng Việt từ Guard (sau khi bỏ tiền tố `"Image is not an ingredients photo: "`) hoặc thông điệp l10n cho 422/502/503/504. |
| **Presentation (Review & Save)** | `receipt_review_screen.dart`, `receipt_review_controller.dart`, `parsed_item_row.dart`, `build_context_x.dart` | Chuyển `ReceiptReviewScreen` sang `ConsumerStatefulWidget` (quản lý `_saving` + `ScrollController`). Phân nhánh theo `isIngredientsPhoto`: tiêu đề "Duyệt nguyên liệu", ẩn cửa hàng/ngày/giá, hiện banner hộp kín (`ITEMS_IN_OPAQUE_CONTAINERS`) kèm lối tắt nhập tay, badge **"AI chưa chắc"** khi `isLowConfidence`, dòng phụ `aiNote`, hiện "Chưa có số lượng" khi `quantity == 0`. Khi lưu: dùng `job.type.pantrySource`; nút Lưu **vẫn bấm được** khi thiếu số lượng để kích hoạt validation (`MissingQuantityFailure` → snackbar đếm số dòng thiếu + highlight + cuộn tới dòng đầu tiên thiếu). |

### 7.2. Các điểm gia cố UI/UX & Hiệu năng phía Mobile (Bắt buộc cho luồng 6–30 món)

1. **Chống bão request FreshCheck (`ListView.builder`):** `ReceiptReviewScreen` hiện dùng `ListView(children: [...])` (eager) khiến mỗi dòng gọi ngay `freshnessQuestionsProvider(id)`. Với ảnh tủ lạnh tối đa 30 món, cần chuyển sang **`ListView.builder`** để chỉ tải câu hỏi FreshCheck cho các dòng đang nằm trong viewport (và khi cuộn tới dòng đầu tiên thiếu số lượng ở xa viewport, dùng `ScrollController.animateTo` theo offset ước lượng thay vì phụ thuộc `GlobalKey` của item chưa mount).
2. **Chống double-tap & Xử lý lỗi lưu giữa chừng (Partial Save Failure):**
   - Lưu 8 món có thể tạo tới 16 request tuần tự (`POST /inventory/batches` + `POST /freshness/batches/{id}/assessment`). Nút Lưu phải disable kèm spinner + tiến trình (`"Đang lưu 3/8..."`) trong suốt `_saving = true` để tránh bấm 2 lần sinh batch trùng (vì mỗi lần gọi sinh `Idempotency-Key` mới).
   - Nếu lỗi ở món thứ `k`, bỏ chọn các món `1..k-1` đã lưu thành công trong state của `ReceiptReviewController` và thông báo rõ (`"Đã lưu X/Y món, lỗi khi lưu <tên món>..."`) để người dùng bấm lại chỉ lưu phần còn thiếu.
   - Mở rộng `BuildContextX.saveErrorMessage(error)` xử lý `MissingQuantityFailure`, `NetworkFailure`, `TimeoutFailure` bằng chuỗi l10n thay vì in raw `'$error'`.
3. **Đơn vị mặc định khi `quantity == null` (UX Trade-off):**
   - Trong `ScanJobDto`, nếu mặc định `unit = 'PIECE'` cho mọi dòng thiếu số lượng thì khi user gõ `"300"` cho `"Rau muống"` / `"Thịt ba chỉ"` mà quên đổi đơn vị sẽ lưu nhầm thành `"300 cái"`.
   - **Giải pháp:** Gợi ý đơn vị theo nhóm thực phẩm (nhóm rau/thịt/cá/hải sản → mặc định `'GRAM'`, còn lại → `'PIECE'`), đồng thời làm nổi bật bộ chọn đơn vị trong sheet sửa dòng khi `quantity == 0`.
4. **Dọn dẹp các lỗi tiềm ẩn trong `ReceiptReviewScreen` & `CameraCaptureScreen`:**
   - **Memory leak trong `_editItem`:** `nameController` và `qtyController` trong bottom sheet sửa món hiện không được `dispose()` — phải tách thành `StatefulWidget` con có `dispose()` đúng chuẩn (user sẽ mở sheet này 6–8 lần liên tiếp).
   - **Bàn phím số thập phân:** đổi `TextInputType.number` → `TextInputType.numberWithOptions(decimal: true)` và chuẩn hóa dấu phẩy `,` → `.` trước `double.tryParse`.
   - **Overflow `_ModeSwitcher`:** bọc thanh chọn 3 chế độ (`Tem nhãn` / `Hóa đơn` / `Nguyên liệu`) trong `SingleChildScrollView(scrollDirection: Axis.horizontal)` để không tràn ngang ở màn 360dp hoặc khi bật cỡ chữ lớn.
   - **Thông điệp màn chờ & Chống nháy preview:** thêm key l10n riêng `camReadingIngredients` (*"Đang phân tích nguyên liệu trong ảnh..."*) cho `_ProcessingOverlay`, `await context.push(...)` trước khi resume camera preview trong `finally`, và bọc nút chụp ảnh bằng `Semantics(button: true, label: ...)`.
5. **Kiểm soát dung lượng ≤ 5MB & Dọn file tạm:**
   - `ImageCaptureService` (chọn từ thư viện) đã đặt `maxWidth: 2400, imageQuality: 85` (đồng thời chuyển HEIC → JPEG trên iOS).
   - Với ảnh chụp trực tiếp từ `CameraController` (`ResolutionPreset.high`): kiểm tra `await File(path).length() > 5 * 1024 * 1024`; nếu vượt 5MB thì nén lại bằng `flutter_image_compress` (thêm vào `pubspec.yaml`, giữ cạnh dài ≥ 1600px, quality 85 — **không thu nhỏ xuống 720px** để tôn trọng tinh thần `api-contract.md:388`, đồng thời cập nhật làm rõ câu chữ này trong contract).
   - Dọn file ảnh tạm trong thư mục cache sau khi flow hoàn tất hoặc bị hủy.
6. **Giới hạn đã biết (Known Limitation):** `ReceiptReviewScreen` nhận `ScanJob` qua GoRouter `state.extra`; nếu Android OS hủy tiến trình app khi user chuyển sang ứng dụng khác rồi quay lại, `state.extra` có thể mất. Chấp nhận ở MVP và ghi nhận để lưu draft cục bộ ở phiên bản sau nếu cần.

---

## 8. Yêu cầu phi chức năng: Hiệu năng, Chi phí, Bảo mật & Vận hành

### 8.1. Độ trễ (Latency Budget)
Mục tiêu tổng thời gian phản hồi E2E trung vị **≤ 15 giây**, trần cứng backend **≤ 60 giây** (< 75 giây của FE):

| Bước | Mục tiêu p50 | Trần cứng (Budget) | Ghi chú tối ưu |
| :--- | :---: | :---: | :--- |
| Upload ảnh từ mobile + Validate & Decode | 0,3 – 1,0s | — | Đọc giới hạn 5MB+1B; nén phía client nếu > 5MB |
| Preprocess (EXIF + Alpha + Resize + WebP) | < 0,2s | — | Chạy trong `asyncio.to_thread`, không block event loop |
| `OpenAIImageGuard` (720px, `detail: low`) | 1,0 – 2,5s | ≤ 12s | Giữ `gpt-4o-mini`, `max_retries=1` |
| `OpenAIIngredientPhotoRecognizer` (`detail: high`) | 5,0 – 9,5s | ≤ 45s (phần dư của 60s) | Tinh chỉnh `max_dim` (720 vs 1280) và `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT` |
| `CatalogPantryParser` + 1 SQL query + merge | < 0,1s | — | `resolve_master_ingredient()` + 1 round-trip DB |

*Phương án dự phòng nếu p50 vượt 15s sau bước eval:* (1) Hạ `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT` xuống `low`/`minimal`; (2) Nếu vẫn cao, chạy vòng eval riêng so sánh model vision không reasoning nhanh hơn (giữ nguyên contract).

### 8.2. Kiểm soát chi phí (Cost Control)
- **Tầng 1 (Guard):** Ảnh rác/hóa đơn bị chặn ở `gpt-4o-mini` (`detail: low`), chi phí chỉ bằng một phần nhỏ model nhận diện chính.
- **Tầng 2 (Giới hạn đầu ra & Deadline):** `INGREDIENT_PHOTO_MAX_COMPLETION_TOKENS=4096` (đủ cho reasoning + 30 món mà không cắt cụt), `MAX_PHOTO_LINE_ITEMS=30`, không retry timeout mồ côi khi hết budget.
- **Tầng 3 (Đo đạc & Rate Limit):**
  - Log structured có `request_id`, `model`, `max_dim`, `prompt_tokens`, `completion_tokens`, `reasoning_tokens`, `cached_tokens`, `finish_reason`, `latency_ms`, `item_count`, `warnings`.
  - **Trước khi go-live production:** Áp dụng **rate limit theo user** bằng Redis sẵn có (`REDIS_URL` — tương tự OTP) và hạn mức lượt chụp/ngày giữa gói Free và Premium dựa trên chi phí thật đo ở việc 1.2 & 1.7.

### 8.3. Bảo mật & Quyền riêng tư (Security & Privacy)
- **Xác thực:** Bắt buộc JWT (`require_authentication`).
- **Xử lý file tạm & Không lưu trữ lâu dài:** Không lưu ảnh người dùng vào ổ đĩa ứng dụng hay cơ sở dữ liệu (lưu ý kỹ thuật: Starlette `UploadFile` dùng `SpooledTemporaryFile(max_size=1MB)` nên file 1–5MB có thể được spool tạm ra `/tmp` và tự xóa ngay khi đóng request).
- **Xóa siêu dữ liệu & Quyền riêng tư bên thứ ba:** Quá trình decode và re-encode bằng Pillow tự động loại bỏ toàn bộ siêu dữ liệu EXIF/GPS trước khi gửi ảnh sang OpenAI API. Cần thông báo minh bạch trong Chính sách quyền riêng tư của app rằng ảnh chụp được xử lý qua nhà cung cấp AI bên thứ ba (OpenAI) và không lưu trữ để huấn luyện (theo chính sách API của nhà cung cấp).
- **An toàn log:** Không log chuỗi base64, nội dung ảnh, API key hay tên món cá nhân của người dùng.
- **Dữ liệu eval (`image-evals/`):** Đã nằm trong `.gitignore`, tuyệt đối không commit ảnh thật, kết quả thô `--out`, hay đáp án lên Git.

---

## 9. Kế hoạch kiểm thử & Lộ trình triển khai

### 9.1. Chiến lược kiểm thử (Testing Strategy)
- **Backend Unit & API Test (`pytest`, không gọi mạng thật):**
  - `test_image_preprocessor`: ảnh có EXIF orientation (90°/180°/270°) sau preprocess về đúng chiều thẳng và bị xóa EXIF; PNG có alpha được composite nền trắng; `enhance_contrast=False` giữ nguyên màu; fallback JPEG trả đúng `mime_type="image/jpeg"`; file hỏng bị từ chối bằng lỗi giải mã (→ 422 ở service).
  - `test_ingredient_photo_recognizer`: cập nhật stub `encode` nhận thêm `enhance_contrast` (và trả `mime_type`); kiểm tra `recognize_with_metadata()` trả đúng `prompt_tokens`, `completion_tokens`, `reasoning_tokens`, `cached_tokens`, `finish_reason`, `processed_width/height`; strip markdown JSON fence; dùng `reasoning_effort` truyền qua constructor; các ca JSON lỗi, `confidence` lạ, `quantity/unit` không hợp lệ.
  - `test_extractions`: test đọc file vượt 5MB bị chặn sớm 422; test tổng deadline budget trả 504 không retry vượt trần; test toàn bộ hồi quy `test_photo_line_items.py` & `test_extractions.py`.
  - `test_eval_ingredient_photo` (chấm điểm thuần): ghép 1-1 tất định (`visible` trước `hidden`, `code` → tên → `aliases`), áp dụng dedup trước chấm, món `hidden` không bị phạt, tính đúng Recall/Hallucination/Catalog match/chi phí, báo lỗi YAML sai schema, `prefill` không ghi đè mã cũ và giữ nguyên comment.
  - Kiểm soát chất lượng: `uv run ruff check .`, `uv run ruff format --check .`, `uv run mypy --strict AI src` (và `scripts/eval_ingredient_photo.py`).
- **Frontend Unit & Widget Test (`flutter test`):**
  - `ScanJobDto.fromJson`: test cho `ingredientsPhoto` (gồm gợi ý đơn vị theo nhóm) và test hồi quy cho `receipt` (`1.0 g`).
  - `ReceiptReviewController`: lưu với `PantrySource.photoScan`, chặn `MissingQuantityFailure` không ghi dở dang, chống gọi song song khi đang lưu, bỏ chọn dòng đã lưu khi lỗi giữa chừng, lưu đủ 8 món.
  - Widget test: `add_entry_chooser_sheet`, `camera_capture_screen` (không overflow 3 mode ở 360dp, thông điệp chờ, lỗi truyền `ScanFailedArgs`), `scan_failed_screen` (strip tiền tố guard hiển thị lý do tiếng Việt), `receipt_review_screen` (lazy list, nhãn `"AI chưa chắc"`, banner hộp kín, ẩn cửa hàng/giá, nhập số thập phân bằng dấu phẩy).
- **Đánh giá thực tế (Real-image E2E):**
  - Chạy hồi quy Guard check trên 46 ảnh (`image-evals/`: 33 `ingredient-photos` + 13 `guard-negatives` gồm `invoice_*`, `label_*`, `other_*`) sau khi sửa `image_preprocessor.py`.
  - Eval 33 ảnh trên `dev` → `test` để chốt prompt, `max_dim`, `enhance_contrast`, `reasoning_effort`.
  - Chạy thực tế qua app Flutter trên thiết bị thật (việc 1.7) để kiểm chứng ảnh xoay EXIF, ảnh > 5MB, độ trễ và chi phí đầu-cuối.

### 9.2. Lộ trình thực hiện theo giai đoạn

| Giai đoạn | Công việc | Phụ thuộc | Tiêu chí hoàn thành (Definition of Done) |
| :--- | :--- | :--- | :--- |
| **GĐ 1: Chuẩn bị đáp án Eval** | Điền tay `visible`/`hidden` trong `image-evals/answers.yaml` cho bộ 33 ảnh (ưu tiên hoàn thành 10 ảnh `dev` trước). | Không | `answers.yaml` có đủ dữ liệu tay cho ít nhất 10 ảnh `dev` (và 23 ảnh `test` trước khi chốt mức). |
| **GĐ 2: Gia cố Backend & Xây công cụ Eval** | Thực hiện Mục 5.1–5.4 (EXIF + alpha + dynamic MIME + strict decode, deadline budget ≤ 60s, `max_completion_tokens=4096` + `reasoning_effort` riêng + `recognize_with_metadata()`, bounded upload read, `request_id` log); viết `scripts/eval_ingredient_photo.py` + unit test; chạy hồi quy `check_image_guard.py` trên 46 ảnh. | Không (làm song song GĐ 1) | `pytest`, `ruff`, `mypy --strict` đều qua; guard giữ vững 46/46. |
| **GĐ 3: Chạy Eval & Chốt thông số (1.2)** | Chạy `prefill` (giữ comment) → duyệt tay mã catalog → tune prompt + A/B `enhance_contrast`/`reasoning_effort` trên `dev` (≤ 3 vòng) → benchmark `720px` vs `1280px` trên `test` → điền `docs/eval/ingredient-photo-resolution.md` và cập nhật cấu hình vào code. | GĐ 1 + GĐ 2 | Bảng so sánh đủ số thật; chốt được `INGREDIENT_PHOTO_MAX_DIM`, `INGREDIENT_PHOTO_PROMPT`, `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`. |
| **GĐ 4: Tích hợp Flutter (1.5, 1.6)** | Triển khai theo Mục 7 (domain/data/mock/l10n, `CameraCaptureScreen`, `ScanFailedArgs`, tái sử dụng `ReceiptReviewScreen` với `ListView.builder`, chống double-tap, xử lý partial save, nén ảnh >5MB, dọn lỗi `_editItem`). | Không (làm song song GĐ 2–3 bằng mock API) | `flutter analyze` và `flutter test` sạch; lưu mượt 6–8 món qua mock & API thật. |
| **GĐ 5: Đo E2E trên App (1.7)** | Chạy bộ ảnh thật + ảnh chụp trực tiếp trên điện thoại thật qua app, ghi nhận độ trễ & chi phí thật; bật Redis rate-limit trước khi release production. | GĐ 3 + GĐ 4 | Bảng số liệu E2E hoàn chỉnh, xác nhận sẵn sàng demo/production. |

---

## 10. Rủi ro & Phương án giảm thiểu

| Rủi ro | Mức độ | Giảm thiểu |
| :--- | :---: | :--- |
| **Model bịa món** (nhất là tủ nhiều tầng) | Cao | Prompt chỉ liệt kê món nhìn rõ; đo nghiêm ngặt Hallucination ≤ 0,5/ảnh (có dedup); luôn qua màn duyệt với nhãn `"AI chưa chắc"` cho `LOW`. |
| **Cắt cụt JSON (HTTP 502) do reasoning model vượt `max_completion_tokens`** | Cao | Nâng trần `max_completion_tokens=4096`, tách `OPENAI_INGREDIENT_PHOTO_REASONING_EFFORT`, log `finish_reason` & `reasoning_tokens`, strip markdown fence. |
| **FE timeout ở giây 75 trong khi BE vẫn retry đốt token** | Cao | Thiết lập tổng deadline budget BE ≤ 60s (Guard ≤ 12s, Recognizer ≤ 45s), `max_retries=1`, không retry `TimeoutException` khi hết headroom. |
| **Ảnh chụp mobile xoay EXIF, PNG nền đen, hoặc > 5MB** | Trung bình | `exif_transpose` trước `convert("RGB")`, composite nền trắng cho alpha, trả `mime_type` động, nén ảnh > 5MB phía mobile và đọc giới hạn 5MB+1B phía BE. |
| **Bão request FreshCheck & trùng batch khi lưu 8–30 món trên FE** | Trung bình | Chuyển `ReceiptReviewScreen` sang `ListView.builder`, khóa nút Lưu khi `_saving=true`, bỏ chọn các dòng đã lưu thành công nếu lỗi giữa chừng. |
| **Đồ trong hộp kín / túi đục không thấy** | Trung bình | Báo warning `ITEMS_IN_OPAQUE_CONTAINERS` → hiển thị banner gợi ý trên màn duyệt kèm nút thêm tay nhanh. |
| **Nhầm nguyên liệu Việt Nam giống nhau** | Trung bình | Ghi nhận cặp hay nhầm ở bước eval `dev`, bổ sung alias vào `smart_parser` và hướng dẫn phân biệt trong prompt. |
| **Lạm dụng API gây tăng chi phí OpenAI** | Cao (prod) | Chặn sớm bằng `OpenAIImageGuard` (rẻ); giới hạn token & số món; áp dụng Redis rate-limit theo user & quota Free/Premium trước khi mở rộng người dùng. |
