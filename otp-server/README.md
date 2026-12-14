# OTP server: Quên mật khẩu bằng mã gửi qua email

Một server nhỏ chạy trên **Vercel (gói Hobby, miễn phí)**. App gọi tới server này để
gửi mã 6 số qua Gmail, sau đó server đặt lại mật khẩu Firebase bằng Admin SDK.
Server dùng Firestore trên gói Spark miễn phí. Không cần gói Blaze.

| Endpoint | Body | Việc làm |
|---|---|---|
| `POST /api/send-code` | `{ email }` | Tạo mã 6 số (hết hạn sau 10 phút) và gửi qua email |
| `POST /api/verify-code` | `{ email, code }` | Kiểm tra mã (chưa tiêu thụ mã) |
| `POST /api/reset-password` | `{ email, code, newPassword }` | Kiểm tra mã rồi đặt mật khẩu mới |

Giới hạn để chống lạm dụng:
- Gửi lại sau ít nhất 60 giây.
- Tối đa 5 mã cho mỗi email mỗi ngày.
- Nhập sai 5 lần thì mã bị huỷ.
- Mỗi mã chỉ dùng được 1 lần.
- Mã được lưu dạng HMAC trong collection `PasswordResets`. Collection này không được
  mở trong `firestore.rules`, nên app không đọc được.

## 1. Chuẩn bị 3 thứ bí mật

1. **File service account của Firebase**: vào Firebase Console, chọn project
   `expense-tracker-40788`, rồi ⚙️ Project settings → Service accounts → *Generate new private key*.
   Lưu file **bên ngoài** thư mục dự án, ví dụ `D:\secrets\firebase-adminsdk.json`.
   Tuyệt đối không commit file này.
2. **App Password của Gmail gửi mã**: vào https://myaccount.google.com/security,
   bật *Xác minh 2 bước*, rồi vào *Mật khẩu ứng dụng* tạo một mật khẩu 16 ký tự
   (khi dán thì bỏ hết khoảng trắng).
3. **OTP_SECRET**: một chuỗi ngẫu nhiên, tạo bằng lệnh:
   ```powershell
   node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"
   ```

## 2. Deploy lên Vercel

```powershell
cd otp-server
npm install
npx vercel login
npx vercel link
```
- `npx vercel login`: đăng nhập trên trình duyệt (dùng tài khoản GitHub).
- `npx vercel link`: tạo project mới, chấp nhận các lựa chọn mặc định.

Thêm biến môi trường. Mỗi lệnh dưới đây sẽ hỏi giá trị: dán giá trị vào, rồi chọn *Production*.
```powershell
npx vercel env add GMAIL_USER
npx vercel env add GMAIL_APP_PASSWORD
npx vercel env add OTP_SECRET
```
- `GMAIL_USER`: địa chỉ Gmail gửi mã, ví dụ tai-khoan@gmail.com.
- `GMAIL_APP_PASSWORD`: mật khẩu ứng dụng 16 ký tự, viết liền.
- `OTP_SECRET`: chuỗi ngẫu nhiên ở bước 1.

`FIREBASE_SERVICE_ACCOUNT` là nội dung file JSON dạng base64. Lệnh dưới đọc file,
chuyển sang base64 rồi gửi thẳng vào biến môi trường:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("D:\secrets\firebase-adminsdk.json")) | npx vercel env add FIREBASE_SERVICE_ACCOUNT production
```

Deploy:
```powershell
npx vercel --prod
```
Vercel in ra địa chỉ dạng `https://<tên-project>.vercel.app`.

## 3. Nối với app

Thêm địa chỉ đó vào `api_keys.json` ở thư mục gốc dự án:
```json
"OTP_SERVER_URL": "https://<tên-project>.vercel.app"
```
Chạy lại app bằng lệnh `flutter run ... --dart-define-from-file=api_keys.json`.
Nếu chưa có `OTP_SERVER_URL`, màn hình sẽ báo máy chủ OTP chưa được cấu hình.

## Kiểm tra nhanh

```powershell
curl.exe -X POST https://<tên-project>.vercel.app/api/send-code -H "Content-Type: application/json" -d "{\"email\":\"tai-khoan-da-dang-ky@gmail.com\"}"
```
Nếu thành công, server trả về `{"ok":true,...}` và hộp thư nhận được mã.
Nếu có lỗi, xem log tại Vercel Dashboard → project → *Logs*.

Test logic (không cần mạng): `npm test`
