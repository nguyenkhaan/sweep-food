# Đo tải backend Sweep Food bằng K6

Hướng dẫn chạy theo 3 giai đoạn. Phần lý do chọn kịch bản, SLO và kiểu tải nằm trong [`LOAD_TEST_PLAN.md`](LOAD_TEST_PLAN.md).

```
Giai đoạn 1: Seed dữ liệu   →   Giai đoạn 2: Chạy từng kịch bản   →   Giai đoạn 3: Viết báo cáo
seed/seed_loadtest.sql          run.sh → logs/<profile>_test/           dựa trên logs/
```

---

## 0. Chuẩn bị

1. **Môi trường test riêng.** Không chạy trên production có người dùng thật. Nên dùng:
   - Một Render service staging cùng gói với production (Starter), deploy đúng commit cần đo.
   - Một **Neon branch** tách từ production (đã có catalog, đã migrate tới head, gồm `b83f21d9c604` và `c28d4e7f9021`).
2. **Cài k6:** `yay -S k6-bin` (Arch), hoặc bỏ qua: `run.sh` sẽ tự dùng Docker image `grafana/k6` nếu chưa có k6.
3. **Máy chạy k6 có Internet:** `summary.js` tải thư viện `k6-summary` từ `jslib.k6.io`.

---

## 1. Giai đoạn 1 — Seed dữ liệu

```bash
psql "<DATABASE_URL của Neon branch test>" -v ON_ERROR_STOP=1 -f performance/seed/seed_loadtest.sql
```

Hoặc dán toàn bộ file vào **Neon SQL Editor**.

Kết quả cuối file phải là:

| item                     | total |
| ------------------------ | ----- |
| users                    | 200   |
| inventory_batches        | 6000  |
| inventory_ledger_entries | 6000  |
| notifications            | 2000  |
| shopping_lists           | 200   |

Tài khoản test: `+84900990001` … `+84900990200`, mật khẩu `LoadTest@2026`.

> File seed **xóa sạch dữ liệu cũ của tài khoản test rồi tạo lại**. Nên chạy lại seed:
>
> - trước mỗi đợt test mới,
> - trước mỗi lần chạy **S8** (để thông báo trở về UNREAD),
> - sau soak/stress dài (để tồn kho và bảng ledger trở về kích thước ban đầu).

---

## 2. Giai đoạn 2 — Chạy từng kịch bản

```bash
cd src/backend/performance
export BASE_URL=https://<staging>.onrender.com/api

./run.sh <kịch bản> <profile>
```

Kết quả được xếp theo kiểu tải:

```
logs/
  smoke_test/   load_test/   stress_test/   spike_test/   soak_test/   breakpoint_test/
```

Mỗi lần chạy sinh ra hai file trong thư mục của profile tương ứng:

- `<UTC>_<kịch bản>_<profile>[_<label>].json`: số liệu k6 (tự động).
- `<UTC>_<kịch bản>_<profile>[_<label>].notes.md`: **bạn tự điền** CPU/RAM trên Render Metrics, connection trên Neon Monitoring và log lỗi quan sát được trong lúc chạy. k6 không đo được các số này, nhưng báo cáo cần chúng để kết luận nút cổ chai.

### 2.1. Thứ tự chạy đề xuất

| #  | Lệnh                                                                                                                                                                                        | Thời gian           | Mục đích                                    |
| -- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- | ---------------------------------------------- |
| 1  | `./run.sh s0_health smoke`                                                                                                                                                                 | 30s                  | Kiểm tra kết nối                            |
| 2  | `./run.sh s1_auth smoke` · `s2_recommendation smoke` · `s3_recipes smoke` · `s4_inventory smoke` · `s5_shopping smoke` · `s6_meal_plan_cooking smoke` · `s7_mixed smoke` | ~1 phút/kịch bản  | Mọi check phải pass trước khi tăng tải   |
| 3  | `./run.sh s0_health breakpoint`                                                                                                                                                            | ≤10 phút           | Giới hạn của server rỗng (mốc so sánh)   |
| 4  | `./run.sh s1_auth load` → `s1_auth breakpoint`                                                                                                                                          | 5 + ≤10 phút       | Chi phí Argon2. **Theo dõi RAM**       |
| 5  | `./run.sh s2_recommendation load` → `stress` → `breakpoint`                                                                                                                          | 10 + 15 + ≤10 phút | Giới hạn LightGBM                            |
| 6  | `./run.sh s3_recipes load` · `s4_inventory load` · `s5_shopping load` · `s6_meal_plan_cooking load`                                                                              | ~13 phút/kịch bản | Từng luồng nghiệp vụ                       |
| 7  | `./run.sh s3_recipes stress` · `s4_inventory stress` · `s6_meal_plan_cooking stress`                                                                                                 | ~13 phút/kịch bản | Tìm tài nguyên cạn trước                 |
| 8  | `./run.sh s7_mixed breakpoint`                                                                                                                                                             | ≤20 phút           | **Xác định MAX_RATE** (xem 2.2)       |
| 9  | `./run.sh s7_mixed load` → `stress` → `spike`                                                                                                                                        | 18 + 26 + 10 phút   | Năng lực tổng thể                          |
| 10 | Chạy lại seed → `./run.sh s8_notification_spike spike` · `./run.sh s5_shopping spike` · `./run.sh s1_auth spike`                                                                  | vài phút           | Tải đột biến                               |
| 11 | Chạy lại seed → `NORMAL_RATE=<0.6×MAX_RATE> ./run.sh s7_mixed soak`                                                                                                                    | 2 giờ               | Rò rỉ RAM / connection. Nên chạy trên VPS |

Giữa hai bài nặng, nên **nghỉ 2–3 phút** để server về trạng thái bình thường, kiểm tra Render không bị restart, rồi mới chạy bài tiếp theo.

### 2.2. Đọc MAX_RATE từ S7 breakpoint

S7 breakpoint tăng tải tuyến tính từ ×0.5 lên ×20 `NORMAL_RATE` trong 20 phút, rồi tự dừng khi p95 vượt SLO hoặc lỗi > 5%.

```
MAX_RATE ≈ NORMAL_RATE × (0.5 + 19.5 × thời_điểm_dừng / 20 phút)
```

Ví dụ: `NORMAL_RATE=2`, test dừng ở phút 6 → MAX_RATE ≈ 2 × (0.5 + 19.5 × 6/20) ≈ 12.7 journey/s.

Thời điểm dừng nằm ở `meta.test_run_duration_ms` trong file JSON. Mình sẽ tính giúp ở Giai đoạn 3.

### 2.3. Tham số

| Biến             | Dùng cho   | Mặc định         | Ý nghĩa                                                                                              |
| ----------------- | ----------- | ------------------- | ------------------------------------------------------------------------------------------------------ |
| `BASE_URL`      | tất cả    | —                  | URL API, **có hậu tố `/api`**                                                               |
| `RUN_LABEL`     | tất cả    | —                  | Gắn nhãn vào tên file, ví dụ `before-pool` / `after-pool` khi so sánh trước–sau tối ưu |
| `USERS`         | S2–S8      | 20–200 tùy script | Số tài khoản đăng nhập trong `setup()`                                                         |
| `NORMAL_RATE`   | S7          | 2                   | Tải bình thường, journey/giây                                                                     |
| `SOAK_DURATION` | S2, S7 soak | 1h / 2h             | Thời lượng giữ tải                                                                                |
| `RATE`          | S1, S2 load | 1 / 2               | Vòng lặp/giây                                                                                       |
| `SPIKE_VUS`     | S8 spike    | 100                 | Số người mở app cùng lúc                                                                         |
| `RAW=1`         | tất cả    | tắt                | Ghi thêm số liệu theo thời gian (`.csv.gz`, có thể vài trăm MB) để vẽ biểu đồ          |
| `DEBUG=1`       | tất cả    | tắt                | In body của request lỗi                                                                              |
| `THINK`         | S2–S8      | 1                   | Hệ số think time; `0` để bỏ nghỉ (chỉ dùng khi debug)                                        |

Ví dụ:

```bash
RUN_LABEL=baseline ./run.sh s7_mixed load
NORMAL_RATE=3 ./run.sh s7_mixed stress
SPIKE_VUS=150 USERS=150 ./run.sh s8_notification_spike spike
```

### 2.4. Cách script vận hành

- **Thời gian chuẩn bị và dọn session:** S2–S6 cho phép tối đa 10 phút cho mỗi bước `setup()` / `teardown()`; S7–S8 là 15 phút. Các bước đăng nhập/đăng xuất chạy tuần tự, nên thời gian thực tế có thể dài hơn thời lượng tải ghi trong bảng.
- **Đăng nhập trong `setup()`:** request login ở bước này được gắn tag `phase:setup` và **không tính vào SLO**. Riêng S1 đo login trực tiếp.
- **Token tự refresh** khi còn dưới 2 phút (access token sống 15 phút), nên soak 2 giờ vẫn chạy được.
- **Dữ liệu test tự dọn:** lô nguyên liệu tạo mới được archive, món trong shopping list được xóa, favorite được bỏ một nửa. Riêng S6 tạo meal plan, cooking session và trừ kho thật; chạy lại seed để khôi phục.
- **S7 chia tài khoản theo nhóm:** inventory, browse, shopping… dùng các nhóm tài khoản riêng, để hai journey khác nhau không thao tác trên cùng một giỏ hàng hay meal plan.
- **Exit code:** `0` là mọi threshold đạt; `99` là có threshold không đạt. Với stress/breakpoint, mã `99` là bình thường vì mục đích là tìm điểm gãy.

---

## 3. Giai đoạn 3 — Báo cáo

Sau khi chạy xong, gửi lại toàn bộ thư mục `performance/logs/` (các thư mục `*_test/` gồm file `.json` và `.notes.md` đã điền).

> Các file có nhãn `_local` trong `logs/smoke_test/` là kết quả smoke chạy trên **backend local** để kiểm tra script, không dùng cho báo cáo. Báo cáo sẽ tổng hợp:

- Bảng SLO đạt/không đạt theo từng kịch bản.
- p95/p99 theo từng endpoint, xác định endpoint chậm nhất.
- MAX_RATE và số người dùng đồng thời tương ứng.
- Nút cổ chai (CPU, RAM, DB pool, Neon), kèm bằng chứng từ file ghi chú.
- Đề xuất tối ưu theo thứ tự ưu tiên.

---

## Sự cố thường gặp

| Hiện tượng                                         | Nguyên nhân                                                        | Cách xử lý                                                   |
| ----------------------------------------------------- | -------------------------------------------------------------------- | --------------------------------------------------------------- |
| `Không đăng nhập được tài khoản test nào` | Chưa seed, sai `BASE_URL` (thiếu `/api`), hoặc sai mật khẩu | Chạy seed, kiểm tra URL                                       |
| `setup() execution timed out`                       | Đăng nhập nhiều tài khoản quá chậm (Argon2 trên 0.5 CPU)    | Giảm `USERS`, ví dụ `USERS=100`                          |
| `dropped_iterations` > 0                            | **Máy chạy k6** không đủ VU hoặc server quá chậm       | Xem CPU máy k6; nếu CPU máy thấp thì server đã quá tải |
| Request đầu rất chậm                              | Neon cold start / Render vừa khởi động                           | Chạy `s0_health smoke` để warm-up trước                  |
| Nhiều lỗi 401 giữa chừng                          | Refresh token thất bại (session đã bị thu hồi)                 | Chạy lại seed rồi chạy lại bài test                       |
| Render restart giữa test (RAM)                       | Argon2 64 MB × nhiều login đồng thời, hoặc rò rỉ RAM         | Ghi vào `.notes.md`; đây là phát hiện cần báo cáo    |
