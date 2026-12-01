# Thiết kế frontend: Chụp nguyên liệu (việc 1.5 và 1.6)

> Tài liệu giao việc cho agent thực hiện. Đọc hết trước khi sửa code.
> Contract là nguồn sự thật: `docs/api-contract.md`, mục 8, phần `POST /extractions/photo/ingredients`. Nếu thấy contract và tài liệu này lệch nhau, làm theo contract và báo lại.
> Không cần chờ backend: làm và test với mock API trước (mục 5.6). Backend xem `docs/designs/ingredient-photo-backend.md`.

## 1. Mục tiêu

Thêm lựa chọn **"Chụp nguyên liệu"** vào bảng thêm thực phẩm. Người dùng chụp tủ lạnh hoặc khay đồ, app gọi `POST /extractions/photo/ingredients`, rồi mở **màn duyệt hóa đơn hiện có** để sửa và lưu 6–8 món vào kho trong một lần.

| Việc | Xong khi |
| :-- | :-- |
| 1.5 | Có lựa chọn "Chụp nguyên liệu", có `ScanType` mới, gọi endpoint; chụp xong mở được màn duyệt. |
| 1.6 | Dùng lại `receipt_review_screen`; món `confidence = LOW` hiện nhãn "AI chưa chắc"; cho phép để trống số lượng; không hiện giá; lưu được 6–8 món trong một lần. |

## 2. Phạm vi

**Trong phạm vi:** `features/ingest` (entity, DTO, data source, repository, controller, màn camera, màn duyệt, widget dòng món), `PantrySource`, `ApiPaths`, router, l10n, mock fixture, test.

**Ngoài phạm vi:**

- Đổi hành vi luồng quét tem và hóa đơn hiện có. Mọi thay đổi trong code dùng chung phải giữ nguyên kết quả cho `ScanType.label` và `ScanType.receipt`.
- Tạo màn duyệt mới. Bắt buộc dùng lại `ReceiptReviewScreen`.
- Backend.

## 2.5. Thứ tự thực hiện và liên hệ với việc 1.2

```text
Song song:  Khả An chụp bộ ảnh và ghi đáp án   ← bắt đầu ngay, không phụ thuộc code
            1.3 → 1.4 (backend)                 1.5 → 1.6 (frontend)
                       ↓
            1.2  chạy bộ ảnh ở 720px và 1280px → điền docs/eval/ingredient-photo-resolution.md
                       ↓
            cập nhật INGREDIENT_PHOTO_MAX_DIM và INGREDIENT_PHOTO_PROMPT trong code 1.4
                       ↓
            1.7  đo lại qua app bằng cùng bộ ảnh
```

- Frontend không phụ thuộc việc 1.2: kết quả của 1.2 chỉ đổi prompt và độ phân giải phía backend, còn định dạng response giữ nguyên theo contract. Không cần chờ 1.2 để làm hay merge 1.5 và 1.6.
- Bộ ảnh của 1.2 sẽ được dùng lại để đo trên app ở việc 1.7. Vì vậy luồng chụp nguyên liệu phải cho **chọn ảnh từ thư viện** (không chỉ chụp trực tiếp) như màn camera hiện có, để chạy lại đúng bộ ảnh đó.

## 3. Hiện trạng code (đã kiểm tra)

Mọi đường dẫn tính từ `src/frontend/lib/`.

| File | Hiện trạng |
| :-- | :-- |
| `features/ingest/domain/entities/scan_type.dart` | `enum ScanType { label, receipt, voice }` có `wire`, `endpoint`, `pantrySource`, `fromWire()`. |
| `features/pantry/domain/entities/pantry_item.dart` | `enum PantrySource { labelScan, receiptScan, voice, manual, cooked }` kèm nhãn l10n `pantrySource*`. Backend không lưu trường này (`source` của batch chỉ có `MANUAL`/`LEFTOVER`), nên đây là giá trị chỉ dùng phía app. |
| `core/network/api_paths.dart` | Có `extractionOcrLabel`, `extractionOcrInvoice`, `extractionAsr`, `extractionText`, `extractionBarcode`. |
| `features/ingest/data/datasources/scan_remote_data_source.dart` | `submit(type, mediaPath:)` gọi `postMultipart(type.endpoint, files: [field 'file'])` với `AppConstants.aiUploadReceiveTimeout`, rồi `ScanJobDto.fromJson(payload, fallbackType: type)`. |
| `features/ingest/data/models/scan_job_dto.dart` | Nhánh `fields.containsKey('line_items')`: **luôn gán `type = ScanType.receipt`**, thiếu `quantity` thì gán `1.0`, thiếu `unit` thì gán `'g'`. Không đọc `confidence`, `note`, và cũng không đọc `warnings` của envelope. |
| `features/ingest/data/models/scan_job_dto.dart` (`ParsedItemDraftDto`) và `domain/entities/parsed_item_draft.dart` | Model freezed. `quantity` mặc định `0`; `isValid` = tên không rỗng và `quantity > 0`; `isSupported` = có `ingredientId`. Có `isExpiryWarn` (cờ cho hạn dùng, **không** dùng cho độ tin cậy của tên món). |
| `features/ingest/domain/entities/scan_job.dart` | `ScanJob(id, type, items, rawText, storeName, ..., sourcePath)`. Không có `warnings`. |
| `features/ingest/domain/repositories/scan_repository.dart` + `data/repositories/scan_repository_impl.dart` | Có `scanLabel`, `scanReceipt`, `scanVoice`, `lookupBarcode`. |
| `features/ingest/presentation/controllers/scan_controller.dart` | Có `scanLabel(path)`, `scanReceipt(path)`. |
| `features/ingest/presentation/screens/add_entry_chooser_sheet.dart` | Một `_HeroScanCard` (quét tem/hóa đơn → `scanCamera?mode=label`) và một hàng hai `_BentoOptionCard` (giọng nói, nhập tay). |
| `features/ingest/presentation/screens/camera_capture_screen.dart` | `enum CameraScanMode { label, receipt }` có thanh chuyển chế độ. Sau khi chụp gọi `scanLabel` hoặc `scanReceipt`, chế độ receipt thì mở `scanReceiptReview`, còn lại mở `scanLabelReview`. Lỗi hoặc không có kết quả thì mở `scanFailed` với `mode.scanType`. |
| `app/router/app_router.dart` | Route `scanCamera` đọc query `mode` (`receipt` → receipt, còn lại → label). Route `scanReceiptReview` nhận `ScanJob` qua `extra`. |
| `features/ingest/presentation/screens/receipt_review_screen.dart` + `controllers/receipt_review_controller.dart` | Tiêu đề `reviewReceiptTitle`, có hiển thị `storeName` và `purchaseDate`. Ô số lượng hiện rỗng khi `quantity == 0`. `saveSelectedToPantry()` chặn khi chọn món không hỗ trợ, rồi lưu từng dòng với **`PantrySource.receiptScan` viết cứng**. Màn này hiện không có cột giá. |
| `features/ingest/presentation/widgets/parsed_item_row.dart` | Hiển thị tên, `'$qty ${unit.label}'`, viền đỏ khi `unsupported`, nhãn cảnh báo khi `isExpiryWarn`. |
| `features/ingest/presentation/screens/scan_failed_screen.dart` | `_title` dùng `switch (type)` có nhánh `_` mặc định. |
| `shared/domain/measurement_unit.dart` | `fromWire()` nhận cả token backend (`PIECE` → `piece`, `PACK` → `pack`). Chuỗi rỗng hoặc lạ → `gram`. |
| `core/network/mock_api_client.dart` | Map endpoint sang fixture `assets/mock/*.json` (`extractionOcrInvoice` → `scan_receipt`). |
| l10n | `lib/l10n/app_vi.arb` (template) và `app_en.arb`; class sinh ra là `AppL10n`. |

## 4. Việc 1.5: lựa chọn chụp nguyên liệu và gọi endpoint

### 4.1. Domain

1. `ScanType`: thêm `ingredientsPhoto('ingredients_photo')`.
   - `endpoint` → `ApiPaths.extractionPhotoIngredients`.
   - `pantrySource` → `PantrySource.photoScan`.
2. `PantrySource`: thêm `photoScan('photo_scan')` và nhãn l10n `pantrySourcePhotoScan` ("Chụp nguyên liệu" / "Ingredient photo").
3. `ApiPaths`: thêm `static const extractionPhotoIngredients = '/extractions/photo/ingredients';`.
4. Chạy `flutter analyze` và sửa **mọi** `switch` không còn phủ hết giá trị trên `ScanType` và `PantrySource`. Có khoảng 34 chỗ dùng `ScanType.`; không được bỏ sót nhánh nào chỉ vì có `_` mặc định. Rà tay từng `switch` có nhánh `_`: `scan_failed_screen.dart` dùng tiêu đề và lý do của ảnh (giống label) là chấp nhận được, nhưng nên có tiêu đề riêng `scanFailIngredientsTitle` ("Không nhận ra nguyên liệu").

### 4.2. Data

1. `ScanRepository`: thêm `Future<Result<ScanJob>> scanIngredientsPhoto(String imagePath);`.
2. `ScanRepositoryImpl.scanIngredientsPhoto` → `_submit(ScanType.ingredientsPhoto, mediaPath: imagePath)`.
3. `ScanRemoteDataSource.submit` không cần đổi: đã gửi trường `file`, đã dùng `type.endpoint` và `fallbackType: type`.
4. `ScanController`: thêm `scanIngredientsPhoto(String imagePath)`.
5. Cập nhật mọi fake hoặc mock của `ScanRepository` trong `test/` (ví dụ `test/helpers/ingest_fixtures.dart`, `test/unit/ingest/scan_repository_impl_test.dart`).

### 4.3. Camera

1. `CameraScanMode`: thêm `ingredients(ScanType.ingredientsPhoto)`, tiêu đề l10n `camModeIngredients` ("Nguyên liệu" / "Ingredients"). Thanh chuyển chế độ tự có thêm lựa chọn thứ ba; kiểm tra bố cục không tràn trên màn hẹp (360dp).
2. Trong luồng xử lý sau khi chụp:
   - `ingredients` → `notifier.scanIngredientsPhoto(path)`.
   - Điều kiện có kết quả dùng được: với `ingredients` thì **phải có món** (`job.hasItems`). `status FAILED` hoặc không có món → `scanFailed` với `ScanType.ingredientsPhoto`. Không áp dụng ngoại lệ "PARTIAL không có món vẫn mở review" của hóa đơn.
   - Có món → mở `Routes.scanReceiptReview` với `extra: job`.
   - Lỗi 422 (bộ lọc chặn), 502, 503, 504 đều rơi vào nhánh `catch` có sẵn → `scanFailed`. Giữ nguyên cách đó.
3. Khung ngắm (`viewfinder_overlay.dart`): với chế độ `ingredients`, dùng khung lớn gần toàn màn hình (tủ lạnh không vừa khung tem nhãn). Nếu overlay chưa hỗ trợ tham số kích thước, thêm một tham số; không tạo widget mới.
4. Router: route `scanCamera` đọc `mode=ingredients` → `CameraScanMode.ingredients`. Đổi phép so sánh hiện tại thành `switch` trên chuỗi, mặc định vẫn là `label`.

### 4.4. Bảng chọn (`add_entry_chooser_sheet.dart`)

- Thêm một thẻ **"Chụp nguyên liệu"**, mô tả phụ "Chụp tủ lạnh hoặc khay đồ, AI liệt kê giúp" (l10n `chooserIngredientsPhoto`, `chooserIngredientsPhotoSub`).
- Vị trí: một `_BentoOptionCard` rộng hết hàng, đặt ngay dưới `_HeroScanCard` và trên hàng giọng nói/nhập tay. Dùng lại widget có sẵn, không tạo widget mới. Chọn icon phù hợp trong `AppIcons` (camera hoặc ảnh); nếu chưa có icon nào hợp thì dùng icon camera hiện có.
- `onTap`: `context.pop()` rồi `context.push('${Routes.pantry}/${Routes.scanCamera}?mode=ingredients')`.
- Chuỗi tiếng Việt phải qua l10n, không viết cứng như dòng phụ đề hiện có của sheet.

## 5. Việc 1.6: dùng lại màn duyệt

### 5.1. Đọc response (`scan_job_dto.dart`)

Trong nhánh `line_items`:

1. `type` = `(fallbackType ?? ScanType.receipt).wire` (thay cho giá trị viết cứng `ScanType.receipt`).
2. Chỉ khi `fallbackType == ScanType.ingredientsPhoto`:
   - Thiếu `quantity` → `0` (màn duyệt hiện ô trống, `isValid` là false). **Không** gán `1.0`.
   - Thiếu `unit` → `'PIECE'` (đơn vị gợi ý khi người dùng nhập số; người dùng đổi được).
   - Đọc `confidence` (`HIGH|MEDIUM|LOW`) và `note`.
3. Với `receipt`, giữ nguyên hành vi cũ (`1.0`, `'g'`). Việc sửa mặc định của hóa đơn là việc riêng, không làm ở đây; ghi lại trong mô tả PR.
4. Đọc `warnings` từ envelope (list chuỗi) cho mọi loại, đưa vào `ScanJob.warnings`.

### 5.2. Model

- `ParsedItemDraftDto` và `ParsedItemDraft`: thêm
  - `AiConfidence? aiConfidence`. Enum mới `AiConfidence { high, medium, low }` có `fromWire` không phân biệt hoa thường; giá trị lạ → `null`. Đặt trong `features/ingest/domain/entities/`.
  - `String? aiNote`.
  - Getter `bool get isLowConfidence => aiConfidence == AiConfidence.low;`.
- `ScanJob`: thêm `@Default(<String>[]) List<String> warnings`.
- Sinh lại code: `dart run build_runner build --delete-conflicting-outputs`. Commit cả file `.freezed.dart` và `.g.dart` theo đúng quy ước repo.

### 5.3. Màn duyệt (`receipt_review_screen.dart`)

Màn dùng chung, phân nhánh theo `job.type == ScanType.ingredientsPhoto` (đặt một getter `isIngredientsPhoto` trong state hoặc screen, không rải điều kiện khắp nơi):

| Phần tử | Hóa đơn (giữ nguyên) | Chụp nguyên liệu |
| :-- | :-- | :-- |
| Tiêu đề | `reviewReceiptTitle` | `reviewIngredientsTitle` ("Duyệt nguyên liệu") |
| Tên cửa hàng, ngày mua | Hiện nếu có | Ẩn |
| Giá | Màn hiện không hiển thị giá. Nếu agent tìm thấy chỗ nào hiển thị `priceVnd` (kể cả trong sheet sửa dòng), ẩn cho chụp nguyên liệu | Không hiển thị giá ở bất kỳ đâu |
| Banner cảnh báo | — | `ITEMS_IN_OPAQUE_CONTAINERS` → "Có đồ trong hộp kín AI không nhận ra. Hãy thêm tay nếu cần." kèm nút mở nhập tay (dùng lại hành động `chooserManual` đang có) |
| Màn rỗng / partial của hóa đơn (`_EmptyReceiptResult`, `reviewReceiptPartial*`) | Giữ | Không xuất hiện (không có món thì camera đã chuyển sang `scanFailed`) |

### 5.4. Dòng món (`parsed_item_row.dart`)

- Thêm tham số `showLowConfidence` (hoặc đọc `item.isLowConfidence`). Khi true, hiện nhãn nhỏ **"AI chưa chắc"** (l10n `reviewAiUnsure`), cùng kiểu với nhãn `isExpiryWarn` hiện có, màu cảnh báo theo theme (không viết cứng mã màu). Nhãn không chặn việc lưu.
- `aiNote` khác `null` → một dòng phụ chữ nhỏ, màu `textSecondary`, tối đa 1 dòng có dấu `…`.
- `quantity == 0` → hiện "Chưa có số lượng" (l10n `reviewQuantityMissing`) thay vì `"0 cái"`.
- Viền đỏ "không hỗ trợ" (`unsupported`) giữ nguyên; món có `master_ingredient_id = null` đi theo luồng sẵn có.

### 5.5. Lưu kho (`receipt_review_controller.dart`)

1. Bỏ `PantrySource.receiptScan` viết cứng, dùng `job.type.pantrySource`. Lưu `job` hoặc `type` trong state nếu state chưa có.
2. Thêm `bool get hasSelectedMissingQuantity` (có dòng đang chọn với `quantity <= 0`).
3. Trong `saveSelectedToPantry()`, sau bước kiểm tra món không hỗ trợ: nếu `hasSelectedMissingQuantity` thì ném `MissingQuantityFailure` (failure mới, đặt cạnh `UnsupportedIngredientFailure`). **Không** lưu một phần danh sách.
4. Màn hình bắt failure này: hiện snackbar "Còn N món chưa nhập số lượng" (l10n `reviewMissingQuantityCount`), cuộn tới dòng đầu tiên còn thiếu, và đánh dấu các dòng thiếu (viền cảnh báo). Sửa xong số lượng thì đánh dấu mất đi.
5. Hành vi FreshCheck cho món thiếu `expiryDate` giữ như luồng hóa đơn hiện có.
6. Lưu tuần tự từng dòng như hiện tại. Đảm bảo lưu 8 món một lần chạy hết: nếu một dòng lỗi giữa chừng, báo lỗi rõ và **không** lưu lại các dòng đã lưu khi người dùng bấm lần nữa (bỏ chọn các dòng đã lưu thành công). Kiểm tra code hiện có; nếu đã xử lý thì giữ nguyên.

### 5.6. Mock và fixture

- `assets/mock/scan_ingredients_photo.json`: response đúng contract, 8 món, gồm ít nhất 1 món `LOW`, 1 món `master_ingredient_id = null`, 2 món có `quantity` (`PIECE`, `PACK`), số còn lại `quantity = null`, và `warnings: ["ITEMS_IN_OPAQUE_CONTAINERS", "LOW_CONFIDENCE_ITEMS", "UNMATCHED_ITEMS"]`, `status: "PARTIAL"`. Dùng tên nhóm có thật, ví dụ `"Rau, quả, củ dùng làm rau"`, `"Trứng và sản phẩm chế biến"`, `"Thịt và sản phẩm chế biến"`.
- `mock_api_client.dart`: thêm `ApiPaths.extractionPhotoIngredients: 'scan_ingredients_photo'`.
- Kiểm tra `pubspec.yaml` đã khai báo thư mục `assets/mock/`.

## 6. Chuỗi l10n mới

Thêm vào `app_vi.arb` (kèm `@key` mô tả) và `app_en.arb`:

| Key | vi | en |
| :-- | :-- | :-- |
| `chooserIngredientsPhoto` | Chụp nguyên liệu | Ingredient photo |
| `chooserIngredientsPhotoSub` | Chụp tủ lạnh hoặc khay đồ, AI liệt kê giúp | Snap your fridge or tray, AI lists the items |
| `camModeIngredients` | Nguyên liệu | Ingredients |
| `pantrySourcePhotoScan` | Chụp nguyên liệu | Ingredient photo |
| `scanFailIngredientsTitle` | Không nhận ra nguyên liệu | No ingredients recognized |
| `reviewIngredientsTitle` | Duyệt nguyên liệu | Review ingredients |
| `reviewAiUnsure` | AI chưa chắc | AI unsure |
| `reviewQuantityMissing` | Chưa có số lượng | No quantity yet |
| `reviewMissingQuantityCount` | Còn {count} món chưa nhập số lượng | {count} items still need a quantity |
| `reviewOpaqueContainersHint` | Có đồ trong hộp kín AI không nhận ra. Hãy thêm tay nếu cần. | Some items are in closed containers. Add them manually if needed. |

`reviewMissingQuantityCount` dùng placeholder `count` kiểu `int`. Sinh lại bằng `flutter gen-l10n` (hoặc để build tự sinh theo `l10n.yaml`).

## 7. Test

Đặt theo cấu trúc sẵn có trong `test/`:

**Unit** (`test/unit/ingest/`):

- `ScanJobDto.fromJson` với fixture chụp nguyên liệu và `fallbackType: ingredientsPhoto`:
  - `type` là `ingredients_photo`.
  - `quantity = null` → `0`, `unit` → `piece`; `PACK` → `pack`.
  - `confidence` và `note` được đọc; `warnings` có trong `ScanJob`.
- Với fixture hóa đơn: kết quả **giống hệt trước khi sửa** (test hồi quy cho `1.0` và `g`).
- `ScanType.ingredientsPhoto.endpoint` và `.pantrySource`; `ScanType.fromWire('ingredients_photo')`.
- `ReceiptReviewController`:
  - Lưu với `source = photoScan`.
  - Có dòng chọn thiếu số lượng → ném `MissingQuantityFailure` và không gọi `add` lần nào.
  - Lưu 8 dòng hợp lệ → gọi `add` 8 lần.
- `ScanRepositoryImpl.scanIngredientsPhoto` gọi đúng endpoint.

**Widget** (`test/widget/ingest/`):

- `add_entry_chooser_sheet_test`: có thẻ "Chụp nguyên liệu"; bấm vào thì điều hướng tới `scanCamera?mode=ingredients`.
- `camera_capture_screen_test`: chế độ ingredients có món → mở receipt review; `FAILED` hoặc rỗng → `scanFailed` với `ingredientsPhoto`; lỗi mạng → `scanFailed`.
- `receipt_review_screen_test`:
  - Tiêu đề "Duyệt nguyên liệu", không có tên cửa hàng, ngày mua hay giá.
  - Dòng `LOW` có nhãn "AI chưa chắc", dòng `HIGH` không có.
  - Dòng thiếu số lượng hiện "Chưa có số lượng"; bấm lưu → snackbar đếm đúng số dòng.
  - Banner hộp kín hiện khi có warning tương ứng.
  - Luồng hóa đơn hiện có vẫn qua toàn bộ test cũ.

## 8. Kiểm tra trước khi bàn giao

Chạy trong `src/frontend`:

```bash
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

Chạy thử thủ công bằng mock API (cấu hình mock theo `src/frontend/README.md`): chooser → chụp/chọn ảnh → màn duyệt hiện 8 món → nhập số lượng cho các dòng trống → bỏ dòng không hỗ trợ → lưu → kho có đủ món. Nếu backend 1.4 đã chạy, lặp lại với API thật bằng vài ảnh trong `image-evals/ingredient-photos/` (thư mục ở gốc repo, đã bị git bỏ qua; chép ảnh vào thư viện ảnh của máy ảo hoặc điện thoại, không chép vào `assets/`). Đính ảnh chụp màn hình hoặc GIF vào PR.

## 9. Checklist bàn giao

- [ ] `ScanType.ingredientsPhoto`, `PantrySource.photoScan`, `ApiPaths.extractionPhotoIngredients`; `flutter analyze` sạch.
- [ ] Repository, controller, camera mode, router `mode=ingredients`, thẻ trong chooser.
- [ ] `ScanJobDto`: `type` theo `fallbackType`; chụp nguyên liệu không tự điền `1.0 g`; đọc `confidence`, `note`, `warnings`. Luồng hóa đơn không đổi.
- [ ] Màn duyệt: tiêu đề riêng, ẩn cửa hàng/ngày/giá, nhãn "AI chưa chắc", ghi chú, banner hộp kín.
- [ ] Chặn lưu khi thiếu số lượng, báo rõ dòng nào; lưu đúng `PantrySource` theo loại quét.
- [ ] Fixture mock, chuỗi l10n vi và en, toàn bộ test trong mục 7 qua.
- [ ] Không sửa `docs/api-contract.md`. Nếu cần lệch contract, dừng lại và hỏi.
