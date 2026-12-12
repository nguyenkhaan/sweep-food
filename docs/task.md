# Công việc cần làm

## Việc cần làm

Thứ tự phụ thuộc: chốt contract → BE và AI làm song song → FE nối vào → đo.

| #   | Việc                                                                                                                                                 | Người | Hạn  | Xong khi                                                                           |
| :-- | :---------------------------------------------------------------------------------------------------------------------------------------------------- | :------ | :---- | :--------------------------------------------------------------------------------- |
| 1.1 | Chốt contract endpoint (xem mục Contract bên dưới)                                                                                               | Khả An | 24/11 | Ghi vào `docs/api-contract.md` ✅                                               |
| 1.2 | Viết prompt nhận diện nhiều món, thử trên bộ ảnh tủ lạnh ở 720px và 1280–1600px                                                         | Khả An | 26/11 | Có bảng so sánh hai mức, chọn được một                                    |
| 1.3 | Thêm loại `ingredients_photo` vào `image_guard.py` (ảnh thực phẩm, tủ lạnh, khay đồ)                                                    | Khả An | 25/11 | Ảnh tủ lạnh qua được bộ lọc, ảnh người hoặc cảnh vẫn bị chặn`✅` |
| 1.4 | Endpoint `POST /extractions/photo/ingredients`: gọi client thị giác với prompt 1.2, đưa từng tên qua smart parser, trả về `line_items`  | Khả An | 26/11 | Gọi bằng Postman ra JSON đúng contract, có unit test                          |
| 1.5 | FE: thêm lựa chọn "Chụp nguyên liệu" trong `add_entry_chooser_sheet`, thêm `ScanType` mới, gọi endpoint                                  | Khả An | 27/11 | Chụp xong mở được màn duyệt                                                 |
| 1.6 | FE: dùng lại `receipt_review_screen`; món có độ tin cậy thấp hiện nhãn "AI chưa chắc"; cho phép để trống số lượng; ẩn cột giá | Khả An | 28/11 | Lưu được 6–8 món vào kho trong một lần                                    |
| 1.7 | Chấm bộ ảnh tủ lạnh qua app, đo chi phí và thời gian                                                                                         | Khả An | 02/12 | Bảng số ở mục "Cách đo" đã điền                                          |

---

## Contract (đã chốt)

Bản chính thức nằm ở `docs/api-contract.md`, mục 8, phần `POST /extractions/photo/ingredients`. Những điểm đã đổi so với bản nháp:

- Trường upload là `file` (giống mọi endpoint upload khác), không phải `image`.
- Giữ envelope chung (`request_id`, `status`, `provider`, `raw_text`, `fields`, `confidence`, `warnings`, `persisted`); danh sách món nằm ở `fields.line_items`.
- Thêm `category` để app tự điền nhóm thực phẩm như luồng hóa đơn.
- Bỏ `unit_price`/`total_price` thay vì luôn trả `null`; FE đọc trường thiếu thành `null` nên vẫn dùng lại được màn duyệt.
- `confidence` của từng món là `HIGH|MEDIUM|LOW` (viết hoa như các enum khác); nhãn "AI chưa chắc" hiện khi là `LOW`.
- `quantity` chỉ có khi đếm được số đơn vị (`PIECE`/`PACK`); không ước lượng khối lượng từ ảnh.
- Chốt bộ mã warning (`NO_ITEMS_EXTRACTED`, `ITEMS_IN_OPAQUE_CONTAINERS`, `LOW_CONFIDENCE_ITEMS`, `UNMATCHED_ITEMS`, `ITEMS_TRUNCATED`), quy tắc `status`, gộp dòng trùng, tối đa 30 dòng, và các mã lỗi `401/422/502/503/504`.
- Bộ lọc ảnh: endpoint này nhận `ingredients_photo` và `food_label`; `ocr/label` và `ocr/invoice` vẫn nhận `food_label` và `invoice` như hiện tại, nhưng không nhận `ingredients_photo`.

---

## Nợ

- 1.3: `GuardVerdict.accepted` hiện cho qua mọi loại khác `other`; phải đổi thành danh sách loại được nhận theo từng endpoint, nếu không ảnh tủ lạnh sẽ lọt vào `ocr/*`.
- 1.6: `ScanJobDto.fromJson` đang tự điền `quantity = 1.0` và `unit = 'g'` khi thiếu, và luôn gán `type = receipt` khi có `line_items`; cả hai phải sửa. `POST /inventory/batches` bắt buộc `quantity > 0`, nên dòng trống số lượng phải được nhập trước khi lưu.

---

## Thiết kế chi tiết

- Backend (1.3, 1.4): `docs/designs/ingredient-photo-backend.md`
- Frontend (1.5, 1.6): `docs/designs/ingredient-photo-frontend.md`
- Prompt và độ phân giải (1.2, làm sau 1.4): `docs/designs/ingredient-photo-prompt-eval.md`; kết quả điền vào `docs/eval/ingredient-photo-resolution.md`

Kế hoạch triển khai (giao agent):

- Backend (1.3, 1.4): `docs/plans/2026-12-01-ingredient-photo-backend.md`
- Frontend (1.5, 1.6): `docs/plans/2026-12-01-ingredient-photo-frontend.md`

---

## Cách đo

Bộ ảnh: 30–36 ảnh tủ lạnh và khay đồ thật, do Khả An chụp. Khả An ghi đáp án cho từng ảnh: danh sách món nhìn rõ, và các món bị che hoặc nằm trong hộp (những món này không tính là lỗi). Nên có đủ ba kiểu: tủ gọn, tủ đầy, và ảnh chỉ có một món. Cách chấm dùng lại `ocr_so_sanh/ocr_grade.py`.

| Chỉ số                | Cách tính                                                 | Mục tiêu (chưa đo)              |
| :---------------------- | :---------------------------------------------------------- | :---------------------------------- |
| Nhận ra món nhìn rõ | Số món nhận đúng / số món nhìn rõ trong đáp án  | ≥ 80%                              |
| Món bịa               | Số món không có trong ảnh, tính trung bình mỗi ảnh | ≤ 0,5                              |
| Khớp catalog           | % món nhận đúng có `master_ingredient_id` đúng     | ≥ 85%                              |
| Thời gian              | Số giây mỗi ảnh, đo qua endpoint của app              | ≤ 15 giây                         |
| Chi phí                | Số đồng mỗi ảnh, lấy từ usage của API               | Ghi số thật vào slide kinh doanh |

Các mục tiêu trên là đề xuất để có ngưỡng đánh giá, không phải kết quả. Khi đo xong, chỉ đưa số thật lên slide.

---

## Rủi ro và giới hạn phải nói

| Rủi ro                                                                                | Xử lý                                                                                             |
| :------------------------------------------------------------------------------------- | :-------------------------------------------------------------------------------------------------- |
| Ảnh 720px quá nhỏ với tủ lạnh nhiều món                                        | Endpoint này có độ phân giải riêng, chọn theo kết quả việc 1.2                           |
| Đồ trong hộp kín hoặc túi đục không nhận ra                                  | Nói rõ đây là giới hạn; người dùng thêm tay trên màn duyệt                            |
| Model bịa món không có trong ảnh                                                  | Prompt chỉ cho liệt kê món nhìn rõ; đo số món bịa; luôn có màn duyệt trước khi lưu |
| Nhầm các món Việt giống nhau (rau muống với rau lang, chả lụa với giò lụa) | Ghi nhận trong bảng đo; thêm tên gọi khác vào từ điển smart parser                       |
| Chậm (OCR một tem mất trung bình 9 giây)                                          | Màn chờ có thông báo; khi demo, quá 20 giây thì chuyển sang video                          |
| Chi phí mỗi lượt cao hơn mức 25₫ của OCR tem                                   | Đo thật; đề xuất chụp cả tủ là tính năng Premium                                         |
