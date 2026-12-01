# Thiết kế và kế hoạch: Prompt và độ phân giải cho chụp nguyên liệu (việc 1.2)

> Đây là file kế hoạch duy nhất của việc 1.2, dùng để giao cho agent thực hiện. Đọc hết trước khi bắt đầu.
> Tài liệu liên quan: `docs/task.md` (mục "Cách đo"), `docs/api-contract.md` mục 8, `docs/designs/ingredient-photo-backend.md` (việc 1.4).
> File kết quả phải điền: `docs/eval/ingredient-photo-resolution.md` (đã có sẵn khung).

## 1. Mục tiêu

Chốt hai thông số cho tính năng chụp nguyên liệu trước khi đo trên app (việc 1.7):

1. **Prompt** gửi cho model thị giác: chỉ liệt kê món nhìn rõ, hạn chế bịa món.
2. **Độ phân giải** gửi lên model: 720px (rẻ, nhanh) hay 1280–1600px (có thể chính xác hơn với tủ đầy món).

"Xong khi": có bảng so sánh hai mức trong `docs/eval/ingredient-photo-resolution.md`, chọn được một mức, và prompt cùng mức đó đã được đưa vào code của 1.4.

## 2. Điều kiện bắt đầu

| Điều kiện | Ai lo | Ghi chú |
| :-- | :-- | :-- |
| Việc 1.4 (backend) đã merge | Khả An | Cần `OpenAIIngredientPhotoRecognizer`, `INGREDIENT_PHOTO_MAX_DIM`, `INGREDIENT_PHOTO_PROMPT`. **Không cần chờ frontend (1.5, 1.6).** |
| Bộ 30–36 ảnh tủ lạnh và khay đồ thật | Khả An | Đặt trong `image-evals/ingredient-photos/` (mục 3.1). Nên chụp ngay từ bây giờ, song song với việc viết code. Đủ ba kiểu: tủ gọn, tủ đầy, ảnh chỉ một món. |
| Đáp án cho từng ảnh | Khả An | File `image-evals/answers.yaml`, định dạng ở mục 4. |
| `OPENAI_API_KEY` dùng được | Khả An | Đặt trong `src/backend/.env`. Agent không đọc, in ra hay commit giá trị key. |
| Giá token của model đang dùng | Khả An | Tra bảng giá của nhà cung cấp tại thời điểm đo, truyền vào script (mục 5.3). Không đoán giá. |

Thiếu điều kiện nào thì agent dừng lại và báo, không dùng ảnh mạng hay ảnh tự tạo để thay thế.

### 2.1. Thứ tự và phân công

Việc 1.2 phải chờ 1.3 và 1.4 xong, vì script dùng lại recognizer của 1.4. Phần chuẩn bị của Khả An làm song song với lúc agent viết code backend:

```text
Khả An: chụp ảnh + tự điền answers.yaml   ║   Agent: làm 1.3 → 1.4 (backend)
                                          ║
                       ↓ (cả hai xong)
             Agent: viết code 1.2 → chạy
```

**Ai điền phần nào trong `image-evals/answers.yaml`:**

| Trường | Ai điền | Khi nào |
| :-- | :-- | :-- |
| `file`, `scene`, `split` | Có sẵn trong khung file | Chỉ sửa nếu tên ảnh hoặc số ảnh khác |
| `visible` (`name`, `aliases`) | **Khả An**, nhìn từng ảnh và ghi tay | Trước khi chạy 1.2 |
| `hidden` | **Khả An** | Trước khi chạy 1.2 |
| `notes` | Khả An, tùy chọn | Bất kỳ lúc nào |
| `code` | **Lệnh `prefill` tự điền**, rồi Khả An kiểm tra lại | Sau khi đã ghi xong `visible` |

Danh sách món phải do người ghi, không để AI hay code tự sinh: đây là đáp án dùng để chấm AI, nếu để AI tự ghi thì con số đo được không còn ý nghĩa. Mã `code` phải được kiểm tra lại vì chính smart parser (thứ tra mã) đang được đo ở chỉ số "Khớp catalog".

**Việc 1.2 không phải chạy một lần là xong.** Các bước và phần việc của từng bên:

| Bước | Agent | Khả An |
| :-- | :-- | :-- |
| 1. Chạy `prefill` điền mã catalog | Chạy lệnh | **Kiểm tra và sửa mã sai** trước khi đi tiếp |
| 2. Sửa prompt trên 10 ảnh `dev` (tối đa 3 vòng) | Làm | — |
| 3. Chạy 26 ảnh `test` ở 720px và 1280px | Làm | — |
| 4. Điền `docs/eval/ingredient-photo-resolution.md`, đề xuất mức | Làm | **Duyệt kết quả và chốt mức** |
| 5. Đưa prompt và độ phân giải vào code (mục 8) | Làm | — |

**Việc của Khả An, tóm tắt:**

1. Ngay bây giờ: chụp ảnh vào `image-evals/ingredient-photos/`, ghi tay `visible` và `hidden` trong `image-evals/answers.yaml` (khoảng 1–2 giờ cho 30–36 ảnh), đặt `OPENAI_API_KEY` trong `src/backend/.env`.
2. Khi chạy 1.2: kiểm tra mã catalog sau bước `prefill`; đưa **giá token** của model (tra trên bảng giá của nhà cung cấp) và **tỷ giá USD/VND** để tính chi phí mỗi ảnh.
3. Cuối 1.2: duyệt bảng kết quả và chốt mức độ phân giải.

Agent dừng lại và báo ở bước 1 nếu mã catalog chưa được kiểm tra, và ở bước 4 cho đến khi Khả An chốt mức.

## 3. Ràng buộc

- **Giữ nguyên định dạng JSON đầu ra của prompt**, như đã định nghĩa ở mục 5.3 của `ingredient-photo-backend.md`: `items[].name/quantity/unit/confidence/note` và `has_opaque_containers`. Chỉ được sửa phần hướng dẫn cho model. Đổi định dạng thì phần parse và test của 1.4 phải sửa theo, nằm ngoài phạm vi việc này.
- Không đổi model trong lúc so sánh. Nếu muốn thử model khác, làm thành một vòng riêng, ghi rõ trong file kết quả.
- Không sửa `docs/api-contract.md`.
- Không commit ảnh hay đáp án: cả hai nằm trong `image-evals/` đã bị git bỏ qua. Nơi lưu kết quả từng ảnh **chưa chốt**; trong lúc chờ, script ghi ra thư mục do người chạy truyền vào và thư mục đó không được commit.

### 3.1. Nơi để ảnh và đáp án

```text
image-evals/                 # ở gốc repo, đã nằm trong .gitignore — không bao giờ commit
├── ingredient-photos/       # 30–36 ảnh tủ lạnh, khay đồ: tidy_01.jpg, crowded_01.jpg, single_01.jpg, ...
├── guard-negatives/         # ảnh để kiểm tra bộ lọc chặn đúng: label_01.jpg, invoice_01.jpg, other_01.jpg, ...
└── answers.yaml             # đáp án cho việc 1.2
```

- Ảnh dạng `.jpg`, `.png` hoặc `.webp` (ảnh HEIC đổi sang JPG trước).
- Script nhận đường dẫn qua tham số, không viết cứng `image-evals/` trong code. Các lệnh mẫu chạy trong `src/backend`, nên đường dẫn là `../../image-evals/...`.
- Thư mục bị git bỏ qua nên **không có trong git worktree**. Nếu agent làm việc trong worktree, dùng đường dẫn tuyệt đối tới `image-evals/` của bản checkout chính.
- Không chép ảnh vào `src/`, `docs/` hay thư mục test; unit test tự sinh ảnh trong code.

## 4. Đáp án (answer key)

Một file YAML cho cả bộ ảnh, đặt tại `image-evals/answers.yaml`. Đường dẫn truyền vào script qua tham số, không viết cứng.

```yaml
version: 1
images:
  - file: crowded_01.jpg         # tên file trong image-evals/ingredient-photos/
    scene: crowded               # tidy | crowded | single
    split: dev                   # dev | test (xem mục 6)
    visible:                     # món nhìn rõ: model phải nhận ra
      - name: rau muống
        code: "4041"             # mã catalog; điền bằng lệnh prefill rồi người kiểm tra lại
        aliases: [rau muong]     # tùy chọn: tên khác vẫn tính là đúng
      - name: trứng gà
        code: "6001"
    hidden:                      # món bị che hoặc trong hộp kín: model nhận ra thì không tính sai, bỏ sót cũng không tính sai
      - name: thịt heo
    notes: "hộp nhựa đục ở ngăn dưới"
```

Quy tắc ghi đáp án:

- Mỗi **loại** món ghi một lần (ba quả trứng là một mục `trứng gà`).
- "Nhìn rõ" nghĩa là một người nhìn ảnh nhận ra được món đó mà không cần đoán.
- Món đã nấu và đồ không phải thực phẩm không ghi.
- Ảnh không có món nhìn rõ nào vẫn giữ trong bộ, với `visible: []`.

Lệnh `prefill` (mục 5.2) tự điền `code` bằng smart parser để tiết kiệm công. **Người ghi đáp án phải kiểm tra lại từng mã**, vì chính smart parser là thứ đang được đo ở chỉ số "Khớp catalog".

## 5. Script

### 5.1. Vị trí và cách chạy

File mới: `src/backend/scripts/eval_ingredient_photo.py`. Chạy trong `src/backend`, dùng môi trường của repo (xem `pyproject.toml`). Script không chạy trong CI và không có test gọi mạng thật; phần chấm điểm thuần phải có unit test (mục 5.5).

Repo chưa có `ocr_so_sanh/ocr_grade.py` như `task.md` nhắc tới. Nếu Khả An cung cấp được file đó, đọc và dùng lại logic chấm cho thống nhất; nếu không, viết theo mục 5.4.

### 5.2. Các lệnh

```text
eval_ingredient_photo.py prefill --images <dir> --answers <answers.yaml>
    Điền `code` còn trống trong đáp án bằng smart parser. Không ghi đè mã đã có.

eval_ingredient_photo.py run --images <dir> --answers <answers.yaml> --out <dir>
        --max-dim 720 --max-dim 1280 [--split dev|test|all] [--repeats 1] [--prompt-file <path>]
    Gọi recognizer cho từng ảnh ở từng mức, lưu kết quả thô và số đo vào --out.

eval_ingredient_photo.py grade --answers <answers.yaml> --out <dir>
        --input-price-per-1m <USD> --output-price-per-1m <USD> --usd-vnd <tỷ giá>
    Chấm kết quả đã lưu, in bảng Markdown đúng khung của file kết quả.
```

Tách `run` và `grade` để chấm lại nhiều lần mà không tốn tiền gọi model.

Lệnh mẫu (chạy trong `src/backend`):

```bash
uv run python -m scripts.eval_ingredient_photo prefill \
  --images ../../image-evals/ingredient-photos --answers ../../image-evals/answers.yaml
uv run python -m scripts.eval_ingredient_photo run \
  --images ../../image-evals/ingredient-photos --answers ../../image-evals/answers.yaml \
  --out <thư mục kết quả, không commit> --max-dim 720 --max-dim 1280 --split test
```

### 5.3. Lệnh `run`

- Dùng `OpenAIIngredientPhotoRecognizer` của 1.4 với tham số `max_dim` truyền vào, không chép lại logic gọi model. Nếu recognizer chưa nhận được `max_dim` hoặc prompt qua tham số, thêm tham số tùy chọn vào constructor (mặc định vẫn lấy từ cấu hình), kèm unit test.
- `--prompt-file`: thử prompt mới mà chưa cần sửa code. Không truyền thì dùng `INGREDIENT_PHOTO_PROMPT` hiện tại.
- **Không gọi image guard.** Việc 1.2 chỉ so sánh bước nhận diện; chi phí guard (720px, `detail: low`) giống nhau ở mọi mức và sẽ được đo trong việc 1.7.
- Mỗi lượt gọi ghi lại: tên ảnh, `max_dim`, kích thước ảnh sau khi encode, danh sách món đã qua `enrich_item` (tên, mã, confidence), `has_opaque_containers`, `prompt_tokens`, `completion_tokens`, thời gian (ms), lỗi nếu có.
- Gọi tuần tự, có giới hạn số lần thử lại theo `OpenAIClient`. Lượt lỗi được ghi lại và tính riêng, không bị bỏ qua âm thầm.
- In tiến độ và số tiền ước tính sau mỗi ảnh để người chạy dừng được khi vượt ngân sách.

### 5.4. Cách chấm

Với mỗi ảnh và mỗi mức:

1. **Ghép món dự đoán với đáp án**, mỗi món đáp án ghép tối đa một món dự đoán. Hai món được coi là một nếu:
   - cùng mã catalog, hoặc
   - tên chuẩn hóa giống nhau (chữ thường, bỏ khoảng trắng thừa), hoặc trùng một `aliases`.
2. Phân loại món dự đoán:
   - ghép được với `visible` → **đúng**;
   - ghép được với `hidden` → **không tính**;
   - không ghép được → **bịa**.
3. Chỉ số:

| Chỉ số | Công thức | Mục tiêu |
| :-- | :-- | :-- |
| Nhận ra món nhìn rõ | tổng số món đúng / tổng số món `visible` (cộng dồn cả bộ, không lấy trung bình theo ảnh) | ≥ 80% |
| Món bịa | tổng số món bịa / số ảnh | ≤ 0,5 |
| Khớp catalog | số món đúng có mã trùng mã trong đáp án / số món đúng | ≥ 85% |
| Thời gian | trung vị và p90 số giây mỗi ảnh | ≤ 15 giây |
| Chi phí | trung bình số đồng mỗi ảnh, tính từ token và giá truyền vào | ghi số thật |
| Lỗi gọi model | số lượt lỗi / tổng số lượt | ghi số thật |

4. Ngoài bảng tổng, chia thêm theo `scene` (tidy, crowded, single). Tủ đầy món là nơi hai mức dễ khác nhau nhất.
5. Liệt kê các món bị bịa và bị bỏ sót nhiều lần nhất, để đưa vào phần "Lỗi điển hình" của file kết quả.

### 5.5. Test

Unit test cho phần chấm (không gọi mạng), đặt trong `src/backend/src/test/`:

- Ghép theo mã, theo tên chuẩn hóa, theo alias; một món đáp án không bị ghép hai lần.
- Món trùng `hidden` không bị tính là bịa.
- Công thức của từng chỉ số trên một bộ dữ liệu nhỏ tự tạo.
- Đọc đáp án sai định dạng (thiếu `file`, `scene` lạ) báo lỗi rõ ràng.
- `prefill` không ghi đè mã đã có.

## 6. Quy trình thực hiện

Chia bộ ảnh làm hai phần trong đáp án (`split`), giữ tỷ lệ các kiểu ảnh gần nhau:

- **dev**: khoảng 10 ảnh, dùng để sửa prompt.
- **test**: phần còn lại (20–26 ảnh), **chỉ chạy sau khi đã chốt prompt**, để con số cuối không bị "học thuộc" bộ ảnh.

Các bước:

1. Viết script và test (mục 5). Chạy lint, mypy, test như việc 1.4.
2. `prefill` đáp án; Khả An kiểm tra lại mã.
3. Vòng prompt trên **dev**, chỉ dùng mức 1280: chạy, chấm, đọc các món bịa và bỏ sót, sửa prompt. Tối đa 3 vòng. Ghi lại mỗi vòng đã sửa gì và chỉ số thay đổi thế nào.
4. Chốt prompt. Chạy **test** ở cả 720 và 1280. Nếu cả hai mức đều không đạt "Nhận ra món nhìn rõ", chạy thêm 1600.
5. Chọn mức theo quy tắc ở mục 7.
6. Điền `docs/eval/ingredient-photo-resolution.md`.
7. Đưa kết quả vào code (mục 8). Mở PR.

## 7. Quy tắc chọn mức

Xét các mức theo thứ tự từ nhỏ đến lớn, chọn **mức nhỏ nhất** thỏa cả ba:

1. Nhận ra món nhìn rõ ≥ 80%.
2. Món bịa ≤ 0,5 mỗi ảnh.
3. Thời gian trung vị ≤ 15 giây.

Thêm một điều kiện: nếu mức lớn hơn cho "Nhận ra món nhìn rõ" cao hơn **từ 5 điểm phần trăm trở lên** trên nhóm ảnh tủ đầy (`crowded`), cân nhắc chọn mức lớn hơn và ghi rõ lý do cùng chênh lệch chi phí.

Nếu không mức nào thỏa: chọn mức có "Nhận ra món nhìn rõ" cao nhất, ghi rõ là chưa đạt mục tiêu, và nêu đề xuất (đổi prompt, đổi model, hoặc hạ mục tiêu). Quyết định cuối cùng do Khả An duyệt.

## 8. Đưa kết quả vào code

- Đổi giá trị mặc định của `INGREDIENT_PHOTO_MAX_DIM` trong `src/core/setting.py` và `.env.example`.
- Thay `INGREDIENT_PHOTO_PROMPT` bằng prompt đã chốt. Định dạng JSON không đổi (mục 3).
- Chạy lại toàn bộ test của 1.4; không test nào phải sửa, vì định dạng không đổi. Nếu có test phải sửa, dừng lại và báo.

## 9. Checklist bàn giao

- [ ] `scripts/eval_ingredient_photo.py` có `prefill`, `run`, `grade`; unit test phần chấm qua; lint và mypy sạch.
- [ ] Đáp án có `code` đã được người kiểm tra; ảnh chia `dev`/`test`.
- [ ] Nhật ký các vòng sửa prompt trên dev.
- [ ] Bảng so sánh trên test ở ít nhất hai mức, có chia theo `scene`.
- [ ] `docs/eval/ingredient-photo-resolution.md` điền đủ, có kết luận và prompt cuối.
- [ ] `INGREDIENT_PHOTO_MAX_DIM` và `INGREDIENT_PHOTO_PROMPT` đã cập nhật; test 1.4 vẫn qua.
- [ ] Không commit ảnh riêng tư, kết quả thô hay API key.
