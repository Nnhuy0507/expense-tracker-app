# Triển khai DoctorĐồng

[Cài đặt](INSTALLATION.md) · [Quản trị viên](ADMIN_GUIDE.md)

Đây là các bước phát hành. Chỉ chạy lệnh triển khai sau khi xác nhận dự án đích và quyền truy cập. Firebase, Vercel và Cloudflare có quy trình riêng.

## 1. Máy chủ OTP và quản trị

Từ [otp-server](../otp-server/README.md), cấu hình `FIREBASE_SERVICE_ACCOUNT`, `OTP_SECRET`, `GMAIL_USER` và `GMAIL_APP_PASSWORD` trong Vercel. Kiểm tra project đã liên kết trước khi phát hành.

```sh
cd otp-server
npm ci
npm test
npx vercel --prod
cd ..
```

Đối chiếu URL trả về với `OTP_SERVER_URL` của Flutter và URL API trong [admin.js](../admin/admin.js).

## 2. Worker AI và OCR

Kiểm tra `WEB_ORIGIN`, `FIREBASE_PROJECT` và giới hạn yêu cầu trong [wrangler.toml](../groq-worker/wrangler.toml). Nếu tạo môi trường mới, đặt hai secret qua lời nhắc của Wrangler. Nếu đã cấu hình, chỉ cần cập nhật khi thay khóa.

```sh
cd groq-worker
npm ci
npx wrangler secret put GROQ_API_KEY
npx wrangler secret put OCR_SPACE_API_KEY
npx wrangler deploy
cd ..
```

## 3. Flutter Web, Admin và Firestore

Cần Firebase CLI đã đăng nhập. Chạy ở thư mục gốc. Xem kỹ thay đổi trong [firestore.rules](../firestore.rules) trước khi phát hành.

```sh
flutter pub get
flutter test test
flutter build web --release --dart-define=OTP_SERVER_URL=https://expense-tracker-otp-40788.vercel.app
firebase deploy --only "firestore:rules,hosting" --project expense-tracker-40788
```

[firebase.json](../firebase.json) gọi [copy-to-build.js](../admin/copy-to-build.js) trước khi phát hành Hosting. Script sao chép HTML, CSS, JavaScript và thư viện xuất bảng tính vào `build/web/admin/`. Nếu chỉ cập nhật giao diện, có thể dùng `--only hosting` sau khi biên dịch.

## 4. Xác nhận sau phát hành

- Mở [ứng dụng](https://expense-tracker-40788.web.app/) trong cửa sổ riêng tư. Đăng nhập tài khoản thử và kiểm tra danh sách ví.
- Mở [Admin](https://expense-tracker-40788.web.app/admin/). Kiểm tra tài khoản thường bị từ chối truy cập dữ liệu quản trị.
- Dùng tài khoản thử để kiểm tra OTP, nhắc thanh toán và ghi chi. Xác nhận số dư thay đổi đúng một lần.
- Nếu phải khôi phục, xác định thành phần gây lỗi. Khôi phục Hosting không tự hoàn tác Firestore rules, dữ liệu hay máy chủ bên ngoài.
