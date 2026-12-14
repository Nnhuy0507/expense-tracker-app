# Kiến trúc DoctorĐồng

[Trang chính](../README.md) · [Dữ liệu](DATABASE.md) · [API](API.md)

Firebase Hosting phục vụ ứng dụng Flutter Web và giao diện quản trị tĩnh. Hai giao diện dùng Firebase Authentication. Firestore áp dụng quyền truy cập cho yêu cầu từ client. Các API dùng Admin SDK kiểm tra quyền ở máy chủ.

## Từ màn hình đến dữ liệu

- [main.dart](../lib/main.dart) khởi tạo Firebase. [Main_bottom_nav.dart](../lib/core/widget/Main_bottom_nav.dart) điều phối các màn hình chính.
- [HomePage](../lib/features/page/HomePage/) đọc trạng thái ví và giao dịch qua BLoC. Mục nhắc nhở theo dõi luồng Firestore theo UID.
- [planning](../lib/features/page/planning/) xử lý lịch, tiết kiệm, vay nợ và nhập nhanh. [data/firebase](../lib/data/firebase/) chứa các lớp đọc ghi dữ liệu.
- [admin](../admin/) có điểm vào riêng. Tác vụ thay đổi tài khoản Auth đi qua [admin-users.js](../otp-server/api/admin-users.js).

## Khi người dùng xác nhận đã trả

```mermaid
sequenceDiagram
  actor U as Người dùng
  participant A as Flutter
  participant F as Firestore
  U->>A: Xác nhận đã trả
  A->>F: Đọc lại lời nhắc trong giao dịch
  alt Kỳ này đã trả
    F-->>A: Giữ nguyên dữ liệu
  else Chưa trả
    opt Có bật ghi chi
      A->>F: Đọc ví, kiểm tra chủ ví và số dư
      A->>F: Chuẩn bị trừ tiền và thêm khoản chi
    end
    A->>F: Cập nhật trạng thái và lưu cùng lúc
    F-->>A: Kết quả ghi
  end
```

[RecurringReminderStorage.pay](../lib/data/firebase/RecurringReminderStorage.dart) đọc lại trạng thái trước khi ghi. Nếu số dư không đủ, thao tác dừng trước khi hoàn tất. Lịch nhắc cục bộ trên điện thoại được xử lý riêng sau khi ghi thành công.

## Ranh giới dịch vụ

Cloudflare Worker nhận yêu cầu chat và ảnh JPEG từ web. Vercel xử lý OTP và quản lý tài khoản. Khi đổi dự án Firebase, kiểm tra cả cấu hình trong Flutter, Admin, Worker và tài khoản dịch vụ Vercel để tránh kết nối nhầm môi trường.
