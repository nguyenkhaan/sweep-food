# Chạy SweepFood local trên máy Windows đã cài stack

Dùng hướng dẫn này cho những phiên sau trên **cùng máy và tài khoản Windows**. Repo chứa hướng dẫn; cấu hình đang chạy nằm ở `%LOCALAPPDATA%\SweepFood\local-backend`. API là backend thật, còn PostgreSQL, Redis và các tài khoản tách khỏi production. Bản cài hiện tại dùng commit `f398eb6`; `git pull` hoặc bật lại container không tự cập nhật bản này.

Ngoại lệ local: Compose gắn `AI/scaling.py` và ba file `shopping_router.py`, `shopping_service.py`, `shopping_dto.py` từ checkout vào backend. Sau khi sửa các file này, khởi động lại API và worker. Các file backend khác vẫn dùng ảnh từ commit `f398eb6`.

**Chọn chế độ trước khi test:**

| Muốn kiểm tra | Chế độ | Bắt đầu ở đâu |
|---|---|---|
| Bố cục, điều hướng, hiển thị kho/món với dữ liệu mẫu | FE mock trên emulator, không cần Docker hay tài khoản | Bước 0 |
| Đăng ký/OTP, hai tài khoản riêng, kho lưu qua lần chạy, gợi ý theo dữ liệu DB | FE trên emulator + BE local | Bước 1 → 3 |

## 0. Chạy riêng FE mock trên Android Emulator

Mở PowerShell tại **gốc repo**. Nếu máy chưa nhận lệnh `flutter`, chạy `$env:Path = "C:\src\flutter\bin;$env:Path"` cho cửa sổ hiện tại.

```powershell
cd src/frontend
flutter devices
# Chỉ khi chưa thấy Android Emulator: bật AVD rồi đợi đến màn hình chính Android.
# flutter emulators --launch Medium_Phone_API_37.0
# flutter devices
```

Lấy **device ID** từ dòng Android của `flutter devices` (ví dụ `emulator-5572`; ID có thể đổi sau khi bật lại), rồi chạy trong cùng cửa sổ:

```powershell
$device = Read-Host 'Nhập device ID của Android Emulator'
flutter run -d $device --dart-define-from-file=config/dev.json --dart-define=MOCK_AUTO_LOGIN=true
```

`config/dev.json` chọn `BACKEND=mock`: app đọc fixture trong `assets/mock/`, không đọc tủ PostgreSQL dù file cấu hình có `API_BASE_URL`. Khi chưa có phiên đăng nhập lưu sẵn, `MOCK_AUTO_LOGIN=true` cho vào bằng user demo **Huy**; không nhập OTP hay mật khẩu `123456`. Nếu thấy một tài khoản cũ, đăng xuất rồi chạy lại lệnh mock.

**Chuyển sang test với kho thật của hai user local:** nhấn `q` ở cửa sổ `flutter run`, bật backend theo bước 1, rồi chạy lệnh ở bước 2. Chiều ngược lại dùng lệnh ở bước 0. Phải dừng và chạy lại vì `--dart-define` được đọc lúc biên dịch; hot reload không đổi backend. Không cần xóa dữ liệu emulator hay volume Docker để chuyển chế độ.

## 1. Bật backend

Mở Docker Desktop, rồi chạy trong PowerShell từ thư mục gốc repo:

```powershell
$local = "$env:LOCALAPPDATA\SweepFood\local-backend"
docker compose -f "$local\compose.yaml" up -d --wait
docker compose -f "$local\compose.yaml" ps
Invoke-RestMethod http://127.0.0.1:4000/api/health/ai
```

Khi sẵn sàng, `status` là `ready`. Mở Swagger tại <http://127.0.0.1:4000/docs>. Không cần tạo lại user, nạp lại catalog hay chạy migration mỗi lần bật. Nếu không tìm thấy `compose.yaml`, đây không phải bản cài local đã chuẩn bị; **không** dùng `src/backend/.env` thay thế vì có thể trỏ tới DB khác.

Để kiểm tra màn **Lịch sử biến động kho** với ảnh API cũ, chạy từ gốc repo sau bước trên. Lệnh chỉ khởi tạo lại API local và gắn hai file đọc lịch sử; không đổi DB hay tài khoản.

```powershell
$env:SWEEPFOOD_ROOT = (Get-Location).Path
docker compose -p sweepfood-local -f "$local\compose.yaml" -f local-test/compose.ledger.yaml up -d --no-deps --wait api
```

Để thử ảnh FreshCheck cục bộ, khởi động API với overlay ảnh (chỉ đọc, không thay đổi DB):

```powershell
$env:SWEEPFOOD_ROOT = (Get-Location).Path
docker compose -p sweepfood-local -f "$local\compose.yaml" -f local-test/compose.freshcheck-images.yaml up -d --no-deps --wait api
```

Thư mục `data_freshness/freshcheck_images` phải tồn tại trên máy. Ảnh là minh họa
đang chờ duyệt nguồn và nội dung, không phải căn cứ kết luận thực phẩm an toàn.

## 2. Chạy app trên Android Emulator với BE local

Từ thư mục gốc repo, bật emulator và chạy:

```powershell
cd src/frontend
flutter run --dart-define-from-file="$env:LOCALAPPDATA\SweepFood\local-backend\flutter-android.json"
```

File này chọn `BACKEND=live` nhưng gọi **API local** `http://10.0.2.2:4000/api`. `10.0.2.2` là địa chỉ máy chủ Windows nhìn từ Android Emulator. Không dùng `config/dev.json` (fixture nhúng) hoặc `config/live.json` (server thật) cho bài test này.

**Kiểm hồ sơ ăn uống và khẩu phần:** Từ Trang chủ, mở lời nhắc thiết lập. Hồ sơ ăn uống và thực đơn tuần dùng chung bộ câu hỏi; thoát trước khi lưu không được đánh dấu hoàn tất. Sau khi lưu, Trang chủ không nhắc nữa. Có thể xem lại ở **Cá nhân → Hồ sơ ăn uống**. Đổi **Khẩu phần (mặc định)** thành 2, mở món để nấu, đổi riêng lần này lên 3 rồi thoát. Mở lại để nấu mới phải trở về 2; mở từ một bữa đã lên lịch 4 phần phải giữ 4.

**Kiểm giỏ đầu tiên:** với tủ demo ban đầu, mở *Canh gà măng chua lá giang*, chọn 4 phần và bấm **Thêm 5 món thiếu vào giỏ → Xem giỏ**. Không cần lập thực đơn tuần. Giỏ phải có thịt gà 12 g, măng chua 200 g, lá giang 150 g, rau ngổ 15 g và mùi tàu 15 g; không có cà chua hoặc gia vị tùy chọn. Thêm vào giỏ không làm thay đổi tủ.
Mở lại món ở 4 phần: nút phải là **Xem giỏ**, không thêm dòng. Tăng khẩu phần: chỉ bổ sung phần vượt lượng trong giỏ; giảm lại không xóa bớt đồ đã chọn mua. Dòng đã đánh dấu mua không tính vào lượng đang chờ mua.
Trong **Mua sắm**, tick cả dòng để chuyển sang **Đã mua** (chưa nhập kho). Chọn **Chuyển … vào Kho**, sửa lượng thực mua nếu khác công thức, chọn nơi bảo quản và hạn dùng rồi xác nhận. Giỏ giữ lịch sử trong **Đã chuyển vào kho**; gửi lại cùng các dòng không tạo lô mới.

**Chụp tủ lạnh:** vào **Kho → Thêm nguyên liệu → Chụp tủ lạnh**. Chụp một ngăn có đủ sáng, hoặc chọn ảnh từ thư viện. Để thử đường truyền mà không dùng ảnh cá nhân, có thể dùng `data_freshness/reference_images/vegetable/4007-carrots-usda.jpg`. Kiểm tra từng dòng nhận diện, sửa số lượng/đơn vị nếu cần và bỏ chọn những món không muốn lưu. Kho chỉ thay đổi sau khi xác nhận. Thử thêm một lần với quyền camera bị từ chối: lựa chọn ảnh có sẵn vẫn phải dùng được.

Nhận diện thật dùng `POST /api/extractions/photo/ingredients`, cần phiên đăng nhập và khóa OpenAI của **backend thử nghiệm**. `/health/ai` báo `ready` không đảm bảo khóa này đã được cấu hình. Nếu dịch vụ không khả dụng, app phải cho thử lại hoặc nhập tay, không trả danh sách nguyên liệu giả. Không đưa khóa vào Flutter hay Git.

## 3. Tài khoản demo của BE local (không dùng cho FE mock)

| Dùng để thử | Số đăng nhập trên app | Số E.164 khi gọi API | Mật khẩu |
|---|---|---|---|
| Bếp có sẵn: ban đầu có 300 g gà, 500 g gạo tẻ, 400 g cà chua, 250 g cà rốt, 150 g nấm rơm; chưa khai dị ứng | `0900003101` | `+84900003101` | `123456` |
| Bếp mới: ban đầu tủ trống, chưa làm cá nhân hóa | `0900003102` | `+84900003102` | `123456` |

Đây là trạng thái **ban đầu**, không tự reset sau mỗi lần chạy. Nếu app đang đăng nhập tài khoản khác, đăng xuất trước khi đổi user. Mật khẩu 6 chữ số chỉ dành cho hai tài khoản demo này, **không phải OTP**. Tạo tài khoản khác qua app như bình thường: mật khẩu mới cần ít nhất 8 ký tự. SMS được chuyển tới [WireMock local](http://127.0.0.1:8000/__admin/requests); tìm request `/mock/sms` đúng số điện thoại và lấy `otp` trong **request body**. Email thử nằm ở [Mailpit](http://127.0.0.1:8025). Không dùng số thật hay mở các cổng này ra Internet.

## 4. Dừng mà không mất tủ

```powershell
docker compose -f "$env:LOCALAPPDATA\SweepFood\local-backend\compose.yaml" stop
```

Lần sau chạy lại bước 1. **Không dùng `down -v`**: tùy chọn `-v` xóa volume chứa tài khoản và kho. Nếu API không lên, xem `docker compose -f "$env:LOCALAPPDATA\SweepFood\local-backend\compose.yaml" logs --tail 50 api`. OCR/ASR không bật trong cấu hình local mặc định; không chép khóa production vào repo hoặc thư mục hướng dẫn.
