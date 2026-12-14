# Cài đặt môi trường phát triển

[Trang chính](../README.md) · [Triển khai](DEPLOYMENT.md)

## 1. Chuẩn bị

Cài Git, Chrome và Flutter có Dart tương thích với [pubspec.yaml](../pubspec.yaml). Dùng Node.js 22.x và npm khi chạy phần Admin, API hoặc kiểm thử JavaScript.

```sh
flutter doctor -v
flutter devices
git clone https://github.com/tulinh5002-spec/expense-tracker-app.git
cd expense-tracker-app
flutter pub get
flutter run -d chrome
```

Nếu đã tải mã, chạy hai lệnh cuối từ thư mục chứa `pubspec.yaml`. Khi Chrome mở trang đăng nhập, kiểm tra console nếu Firebase không khởi tạo được.

## 2. Kết nối dịch vụ

| Thành phần | Thiết lập |
| --- | --- |
| Firebase | Kiểm tra [firebase_options.dart](../lib/firebase_options.dart). Nếu dùng dự án riêng, cấu hình lại ứng dụng web, bật Email/Password và Google, thêm miền chạy thử vào danh sách cho phép và dùng Firestore rules tương ứng. |
| OTP | Truyền `OTP_SERVER_URL` là URL gốc Vercel, không kèm `/api`. [Hướng dẫn máy chủ](../otp-server/README.md) |
| AI | `GROQ_PROXY_URL` trỏ đến đường dẫn `/chat`. Worker kiểm tra Origin nên localhost cần Worker thử nghiệm có `WEB_ORIGIN` khớp cả cổng. |
| OCR | Kiểm tra URL `/receipt` trong [OCRService.dart](../lib/data/repositories/services/OCRService.dart) khi dùng Worker riêng. |

```sh
flutter run -d chrome --web-port 7357 --dart-define=OTP_SERVER_URL=https://expense-tracker-otp-40788.vercel.app
```

Chỉ truyền giá trị công khai vào bản web. Khóa của nhà cung cấp và thông tin tài khoản dịch vụ được giữ trên máy chủ.

## 3. Kiểm tra

```sh
flutter test test
node --test test/device_unlock.test.cjs
cd otp-server
npm ci
node --test test/common.test.js
```

Nếu không thấy Chrome, kiểm tra `flutter devices`. Nếu đăng nhập được nhưng không ghi được dữ liệu, đối chiếu UID, dự án Firebase và bộ quy tắc đang triển khai. Nếu micro không hoạt động, kiểm tra quyền trình duyệt hoặc nhập câu bằng bàn phím.
