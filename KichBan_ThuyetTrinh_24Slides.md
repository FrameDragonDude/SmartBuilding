# Kịch bản Thuyết trình Đồ án .NET 10 — Smart Building Portal (24 Slides)

> **Thời lượng dự kiến:** 10 – 12 phút (khoảng 25–30 giây/slide)  
> **Gợi ý:** Toàn bộ lời thoại bên dưới đã được nhúng sẵn vào mục **Speaker Notes** của file `SmartBuilding_Presentation_24Slides_Updated.pptx` để bạn bật **Presenter View** khi trình chiếu.

---

## PHẦN 01: TỔNG QUAN & BÀI TOÁN (Slides 1 – 4)

### Slide 1 — Trang bìa: Smart Building Portal
> "Kính chào Thầy/Cô và các bạn. Em là **Ma Lý Hoàng Ân**, đại diện **Nhóm 03** (gồm Ma Lý Hoàng Ân 40%, Nguyễn Nhật Long 30% và Nguyễn Hào Phong 30%) trình bày đồ án chuyên ngành .NET 10: **Smart Building Portal** — Hệ thống quản trị vận hành tòa nhà và cư dân thông minh đa nền tảng gồm **Web Admin & Public (React 19)**, **Mobile App (Flutter)** và **Backend (.NET 10 + MySQL 29 bảng)**."

### Slide 2 — Mục lục trình bày
> "Bài trình bày của nhóm gồm 4 phần chính: Phần 1 nêu bài toán thực tế và giải pháp tổng thể; Phần 2 trình bày cấu trúc Monorepo, Clean Architecture 4 tầng và CSDL 29 bảng; Phần 3 demo các chức năng thực tế trên hệ thống đang chạy; Phần 4 đi sâu vào Mobile App hỗ trợ đa căn hộ, 5 thuật toán cốt lõi, kiểm thử và phân công Nhóm 03."

### Slide 3 — Bài toán thực tế (4 điểm nghẽn)
> "Trong vận hành chung cư cao tầng bằng sổ sách và Excel rời rạc thường gặp 4 điểm nghẽn:
> 1. Hồ sơ cư dân, hợp đồng mua/thuê chống đầu cơ, ảnh CCCD và xe cộ phân mảnh, dễ thất lạc khi có biến động nhân khẩu.
> 2. Chốt số điện nước thủ công dễ sai sót, kế toán mất nhiều thời gian đối soát biên lai chuyển khoản (UNC).
> 3. Xung đột đồng thời khi đặt tiện ích BBQ/Hồ bơi, tranh chấp ô đỗ xe tầng hầm, hoặc quản lý sửa đè cùng 1 căn hộ / vượt định mức tầng (4 căn / 480m²).
> 4. Thiếu minh bạch khi xử lý sự cố vì không có mã phiếu và ảnh nghiệm thu.
> Mục tiêu của nhóm là số hóa khép kín toàn bộ quy trình này."

### Slide 4 — Giải pháp tổng thể (3 nền tảng đồng bộ)
> "Nhóm xây dựng hệ sinh thái 3 nền tảng kết nối thời gian thực qua RESTful API (JSON + JWT):
> - **Web Portal (React 19 + TypeScript)** phục vụ 7 vai trò Ban Quản lý và Cổng Public cho khách đặt lịch xem nhà mẫu.
> - **Backend (.NET 10 Clean Architecture + MySQL 29 bảng chuẩn 3NF)** phản hồi dưới 150ms, tích hợp Gmail SMTP thật.
> - **Mobile App (Flutter)** dành cho cư dân với 8 màn hình nghiệp vụ, hỗ trợ chuyển đổi qua lại nhiều căn hộ và nhiều phương tiện."

---

## PHẦN 02: CẤU TRÚC PROJECT & CSDL (Slides 5 – 9)

### Slide 5 — Cấu trúc thư mục Project (Monorepo)
> "Mã nguồn được tổ chức theo mô hình Monorepo tại `SmartBuilding/` gồm 4 thư mục độc lập: `backend/` (.NET 10), `web/smartbuilding/` (React 19 với 12 feature modules gồm cả Public Landing Page), `mobile/` (Flutter Clean Architecture) và `database/smartbuildingdb.sql` chứa 29 bảng chuẩn 3NF cùng dữ liệu mẫu cho 8 tòa nhà và 49 tài khoản nhân sự BQL, kèm theo tài liệu Báo cáo và Bảng chức năng."

### Slide 6 — Kiến trúc Backend (.NET 10 Clean Architecture)
> "Backend áp dụng Clean Architecture 4 tầng tách biệt:
> - `SmartBuilding.API`: Minimal APIs gọn nhẹ, xác thực JWT và Dynamic RBAC Middleware.
> - `SmartBuilding.Application`: Interface của 9 Repository và hơn 25 DTOs.
> - `SmartBuilding.Domain`: Các Entity lõi và ràng buộc nghiệp vụ.
> - `SmartBuilding.Infrastructure`: Dùng `MySqlConnector` chạy bất đồng bộ `async/await` với Parameterized SQL chống SQL Injection, nạp seed từ `smartbuildingdb.sql` và dịch vụ Gmail SMTP gửi email xác nhận lịch hẹn, OTP quên mật khẩu."

### Slide 7 — Kiến trúc Client (Web & Mobile)
> "Ở phía Client, Web Admin & Public tách thành 12 module độc lập theo Feature-Sliced Design cùng `api.ts` chuẩn Strict TypeScript. Mobile App Flutter áp dụng Clean Architecture 3 tầng (`data`, `domain`, `presentation`) với 11 Entities, 15 UseCases và 8 màn hình, có Interceptor tự động gắn JWT và cho phép cư dân chuyển đổi đa căn hộ."

### Slide 8 — Thiết kế Cơ sở dữ liệu (29 bảng 3NF)
> "CSDL `smartbuildingdb` trên MySQL 8.0 gồm **29 bảng chuẩn 3NF**, chia thành 6 phân hệ:
> 1. Tòa nhà & Căn hộ (3 bảng)
> 2. Cư dân & Pháp lý (4 bảng)
> 3. Xe & Bãi đỗ RFID (3 bảng)
> 4. Điện nước & Tài chính (7 bảng)
> 5. Tiện ích, Đặt lịch, `ViewingRequests` (lịch hẹn xem nhà Public) & Sự cố (8 bảng)
> 6. Phân quyền & Audit Trail (4 bảng) quản lý **49 tài khoản BQL** (6 vị trí × 8 tòa + SuperAdmin) và 7 vai trò động."

### Slide 9 — Sơ đồ Thực thể Kết hợp (ERD)
> "Trên sơ đồ ERD 29 bảng, tính toàn vẹn được đảm bảo qua 3 lớp: Khóa ngoại chặt từ `Buildings → Floors → Apartments` xuống toàn bộ nghiệp vụ; Khóa lạc quan bằng cột `Version` trên `Apartments` và `EffectiveDate` trên `ServiceTariffs` để bảo toàn hóa đơn kỳ cũ; Lưu trữ URL ảnh chứng cứ thực tế và JSON `OldValues/NewValues` trong `AuditTrails`."

---

## PHẦN 03: DEMO 12 CHỨC NĂNG THỰC TẾ (Slides 10 – 21)

### Slide 10 — Demo 01: Đăng nhập BQL, Public Web & Quên mật khẩu SMTP
> "Bắt đầu Phần Demo thực tế: Cổng đăng nhập Web Admin băm mật khẩu bằng BCrypt và cấp JWT Token. Tài khoản Cư dân bị chặn truy cập Web Admin và điều hướng sang Mobile App. Hệ thống có 6 nút đăng nhập nhanh theo vai trò để kiểm thử, đồng thời tích hợp **Quên mật khẩu OTP qua Gmail SMTP thật** và liên kết từ **Public Landing Page**."

### Slide 11 — Demo 02: Bảng điều khiển Tổng quan 8 Tòa nhà
> "Sau khi đăng nhập, Dashboard tổng hợp KPI toàn khu 8 tòa nhà (`Ruby, Aqua, Emerald, Diamond...`): 104 căn hộ với tỷ lệ lấp đầy thực tế **49/104 căn (47,1%)**, tiến độ thu phí cập nhật real-time ngay khi Kế toán xác nhận đã thu, cảnh báo sự cố đang mở, hóa đơn quá hạn và lịch hẹn xem nhà mới từ trang Public."

### Slide 12 — Demo 03: Quản lý Tòa nhà, Căn hộ, Cư dân & Chống đầu cơ
> "Phân hệ Căn hộ & Cư dân hỗ trợ CRUD 8 tòa nhà và căn hộ theo quy chuẩn kỹ thuật: tối đa **4 căn/tầng**, tổng sàn **480m²/tầng**, định mức tối thiểu (`1 PK + 1 Bếp = 18m²`, `10m²/PN`, `4m²/WC`), tự động báo tầng **FULL** và có nút **Bảo trì** căn trống. Hệ thống cho phép 1 cư dân sở hữu nhiều căn hộ kèm phụ lục **chống đầu cơ (24/36/60 tháng + ảnh hợp đồng)**, duyệt ảnh CCCD 2 mặt, xác nhận lịch hẹn xem nhà qua **Gmail SMTP**, và kiểm tra công nợ trước khi cho phép **Trả căn**."

### Slide 13 — Demo 04: Hóa đơn, Thu phí & Đối soát UNC
> "Phân hệ Hóa đơn tự động cộng gộp 4 khoản: Phí quản lý theo m², Tiền điện 6 bậc EVN, Tiền nước theo m³ và Phí gửi xe RFID. Kế toán đối soát biên lai chuyển khoản (UNC/VNPay) từ Mobile để Duyệt hoặc Từ chối; hệ thống tự động tính lãi phạt **0,05%/ngày** cho hóa đơn quá hạn và cập nhật ngay lên KPI Thực thu."

### Slide 14 — Demo 05: Vận hành Kỹ thuật MEP & Chỉ số Điện/Nước
> "Kỹ thuật viên ghi chỉ số định kỳ trên phân hệ MEP: hệ thống tự nạp số cũ, tính sản lượng tiêu thụ, báo đỏ chặn lưu nếu chỉ số mới nhỏ hơn số cũ, cảnh báo tăng/giảm đột biến và bắt buộc đính kèm ảnh chụp mặt đồng hồ (`ProofImageUrl`) trước khi chốt kỳ cho Kế toán."

### Slide 15 — Demo 06: Quản lý Xe, Thẻ RFID & Bãi đỗ Tầng hầm
> "Phân hệ Bãi đỗ giám sát sức chứa theo từng tầng hầm B1–B2, tách biệt Ô tô và Xe máy. Một cư dân sở hữu nhiều căn hộ hoặc nhiều xe được gắn rõ từng ô đỗ và thẻ từ RFID tương ứng, đồng bộ lên Mobile App và tự động giải phóng ô đỗ khi thu hồi thẻ."

### Slide 16 — Demo 07: Tiện ích Nội khu & Đặt lịch Chống trùng
> "Quản lý 8 tiện ích nội khu (Hồ bơi, Rooftop BBQ, Sân Tennis, Phòng Yoga...). Thuật toán Transaction Lock kiểm tra giao khoảng thời gian để chặn tuyệt đối đặt trùng slot khi có nhiều người thao tác đồng thời, đồng thời hỗ trợ Lễ tân đặt lịch hộ cư dân lớn tuổi tại quầy."

### Slide 17 — Demo 08: Tiếp nhận Phản ánh Sự cố Hiện trường
> "Toàn bộ phiếu báo hỏng từ Mobile App được gom về theo 4 nhóm sự cố và vòng đời 3 trạng thái (`Chờ tiếp nhận → Đang xử lý → Đã nghiệm thu`), hiển thị trực tiếp ảnh hiện trường do cư dân chụp để BQL điều phối kỹ thuật viên."

### Slide 18 — Demo 09: Hồ sơ Xử lý Sự cố & Nghiệm thu Bằng Ảnh
> "Khi hoàn tất sửa chữa, kỹ thuật viên bắt buộc tải lên ảnh chụp nghiệm thu sạch sẽ (`ResolvedImageUrl`) và lưu nhật ký vào `ComplaintLogs`. Ảnh nghiệm thu này được đồng bộ ngược về Mobile App để cư dân đối chứng."

### Slide 19 — Demo 10: Cấu hình Biểu phí Động (Versioning)
> "Biểu phí được quản lý theo kỳ hiệu lực (`EffectiveDate`). BQL có thể cập nhật đơn giá điện 6 bậc EVN, nước sạch, phí quản lý 18.000đ/m², vé xe RFID hoặc lãi phạt cho quý mới mà không làm sai lệch số liệu các hóa đơn kỳ cũ."

### Slide 20 — Demo 11: Phân quyền Động 2 Chiều (Dynamic RBAC Matrix)
> "Ma trận phân quyền cho phép SuperAdmin bật/tắt chi tiết từng quyền Xem, Tạo, Sửa, Xóa, Duyệt cho **7 vai trò BQL × 9 phân hệ** (áp dụng cho 49 tài khoản ở 8 tòa). Nhờ In-memory Cache Invalidation, quyền mới có hiệu lực tức thì và Backend trả mã `403 Forbidden` nếu có truy cập trái phép."

### Slide 21 — Demo 12: Nhật ký Kiểm toán Hệ thống (Audit Trail)
> "Mọi thao tác nhạy cảm như sửa biểu phí, duyệt UNC, xác nhận lịch hẹn hay chỉnh sửa căn hộ đều tự động lưu `AccountId`, địa chỉ IP, mốc thời gian và dữ liệu JSON trước/sau thay đổi (`OldValues/NewValues`) để hậu kiểm minh bạch."

---

## PHẦN 04: MOBILE, THUẬT TOÁN & NHÓM 03 (Slides 22 – 24)

### Slide 22 — Ứng dụng Di động Cư dân (Flutter — 8 màn hình, Đa căn hộ)
> "Mobile App Flutter gồm 8 màn hình đồng bộ thời gian thực với Backend .NET 10. Điểm nổi bật là cư dân sở hữu nhiều căn hộ có thể **chuyển đổi qua lại giữa các căn hộ ngay trên AppBar** để xem riêng hóa đơn, mã VietQR/UNC, biểu đồ điện nước, đặt tiện ích, gửi báo hỏng kèm camera và xem danh sách nhiều xe/ô đỗ RFID đồng bộ trên **5/5 tab**."

### Slide 23 — 5 Thuật toán Cốt lõi & Kết quả Kiểm thử
> "Nhóm đã hiện thực và kiểm thử đạt **100% PASS** 5 cơ chế cốt lõi:
> 1. Chống trùng khung giờ đặt tiện ích bằng Transaction Lock.
> 2. Khóa lạc quan (`Version`) chống ghi đè căn hộ & kiểm soát định mức tầng **4 căn / 480m²**.
> 3. Tính tiền điện 6 bậc lũy tiến EVN chính xác theo từng bậc.
> 4. Dynamic RBAC + Audit JSON lưu vết `OldValues/NewValues`.
> 5. Chống đầu cơ đa căn hộ & chặn **Trả căn** nếu cư dân còn hóa đơn chưa thanh toán."

### Slide 24 — Đội ngũ Nhóm 03 & Định hướng Phát triển
> "Tổng kết phân công Nhóm 03:
> - **Ma Lý Hoàng Ân** (Nhóm trưởng — 40%): Public Web & Gmail SMTP, Tòa nhà/Căn hộ (4 căn/480m²), Biểu phí, Hóa đơn & RBAC.
> - **Nguyễn Nhật Long** (Thành viên — 30%): Kỹ thuật MEP & Điện/Nước, Sự cố & Nghiệm thu, Tiện ích & Đặt lịch.
> - **Nguyễn Hào Phong** (Thành viên — 30%): Mobile App Flutter (8 màn hình, chuyển đổi đa căn hộ & nhiều xe), Bảo mật JWT & Audit Log.
> - **Lê Khắc Quân** & **Nguyễn Như Huỳnh**: Không tham gia (0%).
>
> Hướng phát triển tiếp theo của nhóm là tích hợp AI/OCR đọc tự động chỉ số công tơ, Camera AI nhận diện biển số tầng hầm và Webhook ngân hàng gạch nợ tự động. Em xin cảm ơn Thầy/Cô và các bạn đã lắng nghe!"
