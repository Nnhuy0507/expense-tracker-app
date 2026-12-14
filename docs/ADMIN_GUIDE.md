# Hướng dẫn quản trị viên

[Trang quản trị](https://expense-tracker-40788.web.app/admin/) · [Cài đặt và cấp quyền](../admin/README.md) · [API](API.md)

Đăng ký tài khoản trong ứng dụng trước. Người phụ trách hệ thống cấp quyền cho đúng UID qua quy trình trong tài liệu Admin. Sau khi được cấp quyền, đăng nhập lại và mở trang quản trị.

| Mục | Công việc |
| --- | --- |
| Tổng quan | Xem số liệu tổng hợp trước khi đi vào từng danh sách |
| Người dùng | Đối chiếu email và UID, kiểm tra trạng thái tài khoản |
| Giao dịch | Tra cứu giao dịch cần đối soát và kiểm tra thời gian, số tiền |
| Danh mục | Quản lý danh mục chung, tránh tạo trùng tên hoặc sai loại thu chi |
| Đánh giá | Xem phản hồi của người dùng |
| Nhật ký | Đối chiếu thao tác quản trị sau thay đổi |

## Khi cần xử lý tài khoản

1. Xác minh yêu cầu, đối chiếu UID và email. Nếu chỉ cần tạm dừng quyền truy cập, chọn khóa.
2. Kiểm tra lại trạng thái và nhật ký. Dùng mở khóa khi đã xử lý xong.
3. Chỉ xóa khi có yêu cầu xóa rõ ràng. API xóa tài khoản và dữ liệu liên quan trong các collection được [liệt kê tại đây](../otp-server/api/admin-users.js). Thao tác này không có nút hoàn tác.

Nếu nhận 403, kiểm tra tài khoản đăng nhập, quyền `Admins/{uid}` và dự án mà Vercel đang kết nối. Khi kiểm thử, dùng dữ liệu mẫu và tránh đưa thông tin người dùng vào ảnh chụp công khai.
