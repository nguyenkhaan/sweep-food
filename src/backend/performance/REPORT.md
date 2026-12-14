# Báo cáo kết quả đo tải backend Sweep Food

## 1. Phạm vi triển khai

Báo cáo tổng hợp **30 file kết quả k6** , trên backend performance của Render.

Cấu hình tham chiếu là **0,5 CPU, 512 MB RAM, 1 worker uvicorn**, dùng Neon Postgres nhánh `performance`

- **p95:** 95% request có thời gian phản hồi không vượt quá giá trị này.
- **Đạt / Chưa đạt:** xét thời gian phản hồi, tỷ lệ lỗi và kết quả trả về. “Chưa đạt” có thể chỉ do chậm, không đồng nghĩa API trả sai.
- Ngưỡng p95 dự kiến:
  - Đọc **500 ms**, ghi **800 ms**,
  - Gợi ý/lập thực đơn **2.000 ms**
  - Xác thực **1.500 ms**, health **100 ms**.

## 2. Báo cáo kết quả tổng quan từ kịch bản

**✓ Đạt**

**✗ Chưa đạt**

 **- Không yêu cầu chạy theo trình tự kế hoạch**

| Kịch bản                               | Smoke | Load | Stress | Spike | Breakpoint |
| ---------------------------------------- | :---: | :--: | :----: | :---: | :--------: |
| S0 - Health                              |  ✗  |  -  |   -   |   -   |     ✗     |
| S1 - Đăng nhập, refresh, đăng xuất |  ✗  |  ✗  |   -   |  ✗  |     ✗     |
| S2 - Gợi ý món                        |  ✓  |  ✓  |   ✗   |   -   |     ✗     |
| S3 - Khám phá công thức              |  ✗  |  ✓  |   ✗   |   -   |     -     |
| S4 - Quản lý tủ bếp                  |  ✗  |  ✓  |   ✗   |   -   |     -     |
| S5 - Danh sách đi chợ                 |  ✓  |  ✓  |   -   |  ✗  |     -     |
| S6 - Lập thực đơn và nấu ăn       |  ✗  |  ✓  |   ✗   |   -   |     -     |
| S7 - Nhiều luồng đồng thời          |  ✗  |  ✗  |   ✗   |  ✗  |     ✗     |
| S8 - Mở app từ thông báo cùng lúc  |   -   |  -  |   -   |  ✗  |     -     |

Có **7/30 lần chạy đạt tất cả ngưỡng**.

## 3. Kết quả từng kịch bản

| Kịch bản                           | Kết quả chính                                                                                                             | Bài chưa đạt và biểu hiện                                                                                                                                                                                                                                                                                  |
| ------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **S0 - Health**                | Không ghi nhận lỗi HTTP, nhưng phản hồi chậm hơn mục tiêu.                                                         | **Smoke, breakpoint:** p95 lần lượt **1.096 ms**, **1.107 ms**, vượt ngưỡng 100 ms.                                                                                                                                                                                                      |
| **S1 - Xác thực**            | Smoke trả đúng kết quả nhưng nhóm login/refresh có p95 **1.740 ms**, vượt 1.500 ms.                          | **Smoke, load, breakpoint, spike.** Load: lỗi **86,53%**, p95 toàn luồng **3.183 ms**. Breakpoint: lỗi **93,44%**. Hai lần spike: lỗi **98,56% / 98,12%**, p95 **53,86 / 54,88 giây**; bỏ lỡ **279 / 272** lượt dự kiến.                                   |
| **S2 - Gợi ý món**          | **Smoke và load đạt.** Load có **1.201 request nghiệp vụ**, lỗi **0%**, p95 **1.063 ms**.     | **Stress:** p95 **28.456 ms**, bỏ lỡ **526** lượt. **Breakpoint:** p95 **2.164 ms**, vượt 2.000 ms, dù lỗi HTTP 0%.                                                                                                                                                         |
| **S3 - Công thức**           | **Load đạt:** p95 **443 ms**, lỗi **0%**.                                                               | **Smoke:** cả hai lần vượt ngưỡng đọc; p95 nhóm đọc **4.115 / 2.570 ms**. **Stress:** p95 nhóm đọc **701 ms**, p99 **1.317 ms**, vượt ngưỡng; không có lỗi HTTP.                                                                                               |
| **S4 - Tủ bếp**              | **Load đạt:** p95 **405 ms**, lỗi **0%**.                                                               | **Smoke:** đọc và ghi vượt ngưỡng. **Stress:** p95 đọc **1.475 ms**, ghi **1.706 ms**; có **1/26.992** request nghiệp vụ lỗi.                                                                                                                                          |
| **S5 - Đi chợ**              | **Smoke và load đạt.** Load: p95 **437 ms**, lỗi **0%**.                                               | **Spike:** p95 đọc **2.098 ms**, ghi **1.718 ms**; lỗi HTTP **0%** nhưng không đạt thời gian phản hồi.                                                                                                                                                                          |
| **S6 - Thực đơn, nấu ăn** | **Load đạt:** p95 toàn luồng **423 ms**, lỗi **0%**.                                                  | **Smoke:** cả ba nhóm đọc, ghi và xử lý nặng vượt p95. **Stress:** p95 đọc **1.009 ms**, ghi **1.658 ms**; nhóm xử lý nặng vẫn đạt. Không có lỗi HTTP ở hai bài này.                                                                                             |
| **S7 - Tổng hợp**            | Chưa có profile đạt toàn bộ ngưỡng. Load: p95 **1.990 ms**, lỗi **0,27%**.                              | **Smoke, load, stress, spike, breakpoint.** Smoke vượt ngưỡng đọc; breakpoint vượt đọc/ghi. Load, stress, spike vượt ngưỡng cả ba nhóm; p95 toàn luồng ở stress **1.869 ms**, spike **2.548 ms**. Số lượt bỏ lỡ tương ứng load/stress/spike: **37 / 73 / 94**. |
| **S8 - Thông báo**           | **100 người dùng mở app cùng lúc**, thực hiện **500 request nghiệp vụ**, có **6 request lỗi**. | **Spike:** lỗi **1,20%**, p95 **3.028 ms**; cả đọc và ghi đều vượt ngưỡng. Lỗi nằm ở lấy hồ sơ người dùng (4), tổng quan kho (1), danh sách kho (1).                                                                                                                      |

## 4. Khả năng phục vụ ghi nhận được

| Bài đo                        | Request/giây trung bình toàn lần chạy | p95 request nghiệp vụ | Kết luận  |
| ------------------------------- | -----------------------------------------: | ----------------------: | ----------- |
| S2 load - Gợi ý món          |                             **1,94** |      **1.063 ms** | Đạt       |
| S3 load - Công thức           |                             **7,28** |        **443 ms** | Đạt       |
| S4 load - Tủ bếp              |                            **16,37** |        **405 ms** | Đạt       |
| S5 load - Đi chợ              |                            **25,52** |        **437 ms** | Đạt       |
| S6 load - Thực đơn, nấu ăn |                             **3,88** |        **423 ms** | Đạt       |
| S7 load - Tổng hợp            |                             **8,74** |      **1.990 ms** | Chưa đạt |

Request/giây là trung bình toàn lần chạy, gồm chuẩn bị và đăng xuất; p95 và tỷ lệ lỗi chỉ xét request nghiệp vụ. Các số này thể hiện mức tải đã đo của từng luồng, không phải công suất tối đa chung.

## 5. Đề xuất

| Đề xuất                                                               | Căn cứ từ kết quả                                                                                                          | Cách thực hiện và lợi ích kỳ vọng                                                                                                                                                                                                                                                 |
| ------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **1. Khắc phục luồng xác thực trước khi tăng tải**        | S1 load lỗi **86,53%**; spike lỗi hơn **98%**, p95 gần **55 giây**.                                      | Đối chiếu mã lỗi login, refresh và logout với log server để sửa đúng nguyên nhân; đo thời gian băm mật khẩu và mức dùng RAM. Đây là bước cần thiết vì người dùng phải đăng nhập được trước khi sử dụng các chức năng khác.                |
| **2. Giảm chi phí truy vấn và xử lý lặp lại**              | S3–S6 đạt khi chạy riêng, nhưng S7 load có p95 **1.990 ms** và vượt ngưỡng cả đọc, ghi, xử lý nặng.     | Đo các truy vấn chậm, giảm số lần gọi DB trong một request, kiểm tra index theo truy vấn thực tế; tận dụng cache catalog/công thức có sẵn. Mục tiêu là giảm thời gian chờ khi nhiều luồng cùng dùng tài nguyên.                                            |
| **3. Kiểm soát lượng yêu cầu gợi ý món đồng thời**     | S2 p95 tăng từ **1.063 ms** ở load lên **28.456 ms** ở stress.                                                 | Giới hạn số tác vụ gợi ý xử lý cùng lúc theo năng lực đã đo; phía ứng dụng gộp yêu cầu trùng và hủy yêu cầu cũ khi người dùng đổi đầu vào. Cách này giảm xử lý thừa và tránh dồn tải vào tác vụ nặng.                                   |
| **4. Giãn tải khi gửi thông báo hàng loạt**                 | S8 có **100 người mở app cùng lúc**, p95 **3.028 ms**, lỗi **1,20%**.                                  | Gửi thông báo theo từng nhóm nhỏ, ưu tiên tải dữ liệu cần hiển thị trước và tránh tải lại dữ liệu còn dùng được. Mục tiêu là giảm đỉnh request đồng thời và giúp màn hình đầu mở nhanh hơn.                                                   |
| **5. Tăng tài nguyên rồi mở rộng số tiến trình/bản sao** | S5 spike vẫn trả thành công nhưng p95 đọc **2.098 ms**, ghi **1.718 ms**; tải tổng hợp cũng chưa đạt. | Thử nâng CPU/RAM, điều chỉnh worker theo tài nguyên và đo lại cùng kịch bản. Khi cần, thêm bản sao API dùng chung DB/Redis; kiểm soát tổng kết nối DB để tránh chuyển điểm nghẽn sang CSDL. Chỉ giữ cấu hình mới nếu p95 và tỷ lệ lỗi cải thiện. |

## 6. Slide phụ A - Khả năng mở rộng backend

*Chỉ mở khi được hỏi - Khả An phụ trách.*

### Nội dung trên slide

- **API không gọi dịch vụ AI bên ngoài:** xem kho đạt **16,37 request/giây, p95 405 ms**; gợi ý món đạt **1,94 request/giây, p95 1.063 ms** trong hai bài load riêng. Luồng đi chợ đạt **25,52 request/giây, p95 437 ms**.
- **Chụp tủ, giả lập OpenAI trả sau 6,5 giây:** chưa có số đo trong bộ log này.
- **Trong lúc chờ OpenAI:** backend gọi bất đồng bộ nên có thể tiếp tục xử lý request khác.
- **Các giới hạn cần tính đến:** hạn mức OpenAI, CPU/RAM cho xác thực và lập thực đơn, số kết nối CSDL.
- **Hướng mở rộng:** tăng CPU/RAM, điều chỉnh worker; sau đó thêm bản sao API dùng chung DB/Redis và kiểm soát tổng kết nối DB.
- **Kết luận:** Các luồng nghiệp vụ S2–S6 đạt yêu cầu ở mức tải thông thường khi chạy riêng. Khi tăng tải hoặc chạy nhiều luồng đồng thời, thời gian phản hồi vượt ngưỡng. Luồng đăng nhập S1 có tỷ lệ lỗi cao nhất.

### Lời trình bày gợi ý

> Nhóm em đã đo tải backend bằng k6. Khi chạy riêng từng luồng, xem kho đạt khoảng 16 request mỗi giây với p95 405 mili giây; gợi ý món đạt gần 2 request mỗi giây với p95 khoảng 1,06 giây. Tải tổng hợp còn vượt mục tiêu thời gian phản hồi, đặc biệt luồng đăng nhập có tỷ lệ lỗi cao. Phần chụp tủ với OpenAI giả lập chưa có số đo trong đợt này. Backend gọi OpenAI bất đồng bộ nên trong lúc chờ vẫn có thể xử lý request khác. Hướng cải thiện là khắc phục lỗi xác thực, giảm xử lý lặp lại, tăng tài nguyên và bổ sung bản sao API khi cần.
