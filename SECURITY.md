# Báo cáo vấn đề bảo mật

Nếu phát hiện người dùng có thể đọc dữ liệu tài khoản khác, quyền quản trị bất thường hoặc khóa bị lộ, hãy liên hệ riêng với chủ kho. Nếu GitHub hiển thị **Security → Report a vulnerability**, có thể dùng biểu mẫu riêng đó.

## Thông tin hữu ích

- Phiên bản hoặc mã commit, nền tảng và màn hình liên quan.
- Hành vi mong đợi, hành vi quan sát được và phạm vi ảnh hưởng đã biết.
- Cách tái hiện bằng tài khoản thử do bạn quản lý. Che email, UID, số dư và nội dung hóa đơn.

Không đăng OTP, mật khẩu, token, khóa dịch vụ hoặc dữ liệu người dùng trong issue, pull request hay ảnh công khai.

## Bảo vệ cấu hình

- Giữ `api_keys.json`, `.env*` và tài khoản dịch vụ ngoài Git. Chỉ đưa địa chỉ dịch vụ công khai vào Flutter Web.
- Đặt khóa AI và OCR ở Worker. Lưu thông tin Gmail, tài khoản dịch vụ và khóa OTP trong môi trường máy chủ.
- Khi nghi ngờ lộ khóa, thông báo người phụ trách, thu hồi hoặc thay khóa và rà soát lịch sử sử dụng. Xóa tệp trong commit mới vẫn để lại bản cũ trong lịch sử Git.

[Kiến trúc](docs/ARCHITECTURE.md) · [Triển khai](docs/DEPLOYMENT.md)
