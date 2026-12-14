# Bắt đầu với DoctorĐồng

[Mở ứng dụng](https://expense-tracker-40788.web.app/) · [Danh sách tính năng](../FEATURES.md)

## Ghi khoản chi đầu tiên

1. Đăng nhập và tạo ví thử với số dư 500.000 đ.
2. Chọn **Thêm → Nhập nhanh bằng giọng nói**. Nói “Ăn sáng 35 nghìn” hoặc nhập câu bằng bàn phím.
3. Kiểm tra loại Chi, danh mục Ăn uống, ví và số tiền 35.000 đ trước khi lưu.
4. Mở **Trang chủ → Lịch thu chi**, chọn ngày vừa ghi. Nếu chỉ có giao dịch này, số dư ví còn 465.000 đ.

Khi dùng ảnh hóa đơn, kiểm tra lại số tiền và ngày. Nếu đã ghi khoản chi bằng giọng nói, tránh lưu thêm lần nữa qua OCR.

## Chọn công cụ phù hợp

| Bạn muốn | Mở | Ảnh hưởng đến ví |
| --- | --- | --- |
| Để dành tiền mua máy tính | Trang chủ → Tiết kiệm | Nạp từ ví làm giảm số dư. Rút về ví làm tăng số dư. Rút hết trước khi xóa mục tiêu. |
| Theo dõi khoản cho bạn mượn | Trang chủ → Vay nợ → Cho vay | Sổ nợ riêng. Ghi nhận thu từng phần không tự cộng vào ví. |
| Nhớ đóng tiền nhà | Cài đặt → Nhắc nhở định kỳ | Chỉ trừ tiền khi bật ghi chi, chọn ví và xác nhận đã trả. |
| Theo dõi hạn mức ăn uống | Cài đặt → Ngân sách | Hạn mức không làm thay đổi số dư. |

## Xem thông báo

Chuông trên Trang chủ hiển thị nhắc nhở, khoản đã trả, giao dịch và cảnh báo ngân sách. Mở **Cài đặt → Xem thông báo** để xem biến động ví. Trên web, lời nhắc hiển thị trong ứng dụng. Trạng thái đã đọc được lưu theo thiết bị.

## Tài khoản và dữ liệu

- Quên mật khẩu email → yêu cầu OTP, nhập mã rồi đặt mật khẩu mới.
- Với tài khoản mật khẩu, tùy thiết bị có thể bật mở khóa phiên đã lưu. Phương thức xác minh do thiết bị hỗ trợ.
- Dùng CSV để xem giao dịch theo khoảng ngày. Bản sao JSON phục vụ lưu trữ, ứng dụng chưa có luồng nhập lại tự động. Giữ các tệp này ở nơi riêng tư.
