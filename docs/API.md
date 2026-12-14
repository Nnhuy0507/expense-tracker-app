# API của DoctorĐồng

[Kiến trúc](ARCHITECTURE.md) · [Cấu hình máy chủ](DEPLOYMENT.md)

## Vercel

URL gốc của dự án là `https://expense-tracker-otp-40788.vercel.app`. Các yêu cầu dùng POST với `Content-Type: application/json`. [Mã xử lý](../otp-server/api/)

| Đường dẫn | Trường JSON | Kết quả |
| --- | --- | --- |
| `/api/send-code` | `email` | Gửi mã 6 chữ số qua email |
| `/api/verify-code` | `email`, `code` | Xác minh, giữ mã cho bước đặt lại |
| `/api/reset-password` | `email`, `code`, `newPassword` | Đặt mật khẩu và tiêu thụ mã |
| `/api/admin-users` | `action` và `uid` nếu tác động đến một tài khoản | `list` trả danh sách, `disable` và `enable` trả trạng thái, `delete` trả số bản ghi đã xóa |

Mã OTP có hiệu lực 10 phút. Khi gặp HTTP 429, giao diện cần chờ theo `retryAfter` nếu phản hồi có trường này. Xem [giới hạn OTP](../otp-server/README.md).

API quản trị yêu cầu `Authorization: Bearer <Firebase ID token>` của tài khoản có quyền. Thiếu quyền trả 403. Hệ thống từ chối khóa hoặc xóa chính người gọi và tài khoản quản trị khác.

## Cloudflare Worker

[Worker](../groq-worker/src/index.js) nhận POST từ `WEB_ORIGIN` đã cấu hình và yêu cầu Firebase ID token trong header Bearer. Địa chỉ mặc định là `https://expense-tracker-groq.expense-tracker-40788.workers.dev`.

### Chat

Gửi JSON đến `/chat`. Trường `message` tối đa 1.500 ký tự, `context` tối đa 20.000 ký tự.

```json
{
  "message": "Ăn trưa 45 nghìn",
  "context": "Đơn vị tiền tệ VND"
}
```

Phản hồi có `reply` và `extracted_data`. Giá trị trích xuất có thể là `null`. Kiểm tra số tiền và danh mục trước khi ghi vào sổ.

### Nhận dạng hóa đơn

Gửi trực tiếp byte ảnh JPEG đến `/receipt` với `Content-Type: image/jpeg`, giới hạn 900.000 byte. Kết quả có trường `text`. Mã 413 báo ảnh quá lớn, 415 báo sai định dạng, 422 báo không đọc được chữ. Với lỗi 401, kiểm tra phiên đăng nhập. Với lỗi 403 của Worker, kiểm tra Origin.
