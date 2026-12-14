# DoctorĐồng • Quản lý tài chính cá nhân

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-392D20?logo=firebase)
![Vercel](https://img.shields.io/badge/Vercel-151515?logo=vercel)
![Cloudflare Workers](https://img.shields.io/badge/Workers-993E00?logo=cloudflare&logoColor=white)

DoctorĐồng giúp bạn biết tiền đang ở ví nào, tháng này đã chi bao nhiêu và còn bao nhiêu để dành cho từng mục tiêu. Bạn có thể nhập khoản chi bằng giọng nói, đọc hóa đơn từ ảnh hoặc hỏi trợ lý AI về các khoản đã ghi.

**[Mở DoctorĐồng](https://expense-tracker-40788.web.app/)** · [Trang quản trị](https://expense-tracker-40788.web.app/admin/) (cần quyền) · [Hướng dẫn sử dụng](docs/USER_GUIDE.md) · [Chạy trên máy](docs/INSTALLATION.md)

## Giao diện

| Lịch thu chi | Mục tiêu tiết kiệm | Vay và cho vay |
| :---: | :---: | :---: |
| <img src="docs/screenshots/calendar.png" width="245" alt="Lịch tháng với khoản ăn uống 35.000 đồng"> | <img src="docs/screenshots/goal.png" width="245" alt="Biểu mẫu tạo mục tiêu tiết kiệm"> | <img src="docs/screenshots/loan.png" width="245" alt="Biểu mẫu theo dõi khoản vay"> |

Ảnh kết xuất từ các màn hình Flutter với dữ liệu mẫu. Trên lịch, màu đỏ càng đậm thì tổng chi trong ngày càng cao. Chấm xanh đánh dấu ngày có thu.

## Tính năng

| Khu vực | Thao tác chính |
| --- | --- |
| Ví và giao dịch | Quản lý nhiều ví, ghi thu chi, chuyển tiền giữa các ví, xem biến động và xuất CSV |
| Kế hoạch | Đặt ngân sách, lập mục tiêu tiết kiệm, theo dõi vay nợ và nhắc thanh toán |
| Phân tích | Xem biểu đồ theo kỳ, lịch thu chi, báo cáo tháng và cảnh báo ngân sách |
| Nhập liệu | Nói một khoản chi bằng tiếng Việt, quét hóa đơn bằng OCR hoặc trò chuyện với AI |
| Tài khoản | Đăng nhập Google hoặc mật khẩu, khôi phục qua OTP email, mở khóa phiên đã lưu trên thiết bị hỗ trợ |
| Cá nhân hóa | Đổi ảnh đại diện, ngôn ngữ và đơn vị hiển thị. Sổ giao dịch vẫn dùng VND |
| Quản trị | Xem tổng quan, quản lý tài khoản, danh mục chung, giao dịch, đánh giá và nhật ký |

[Chi tiết và giới hạn từng tính năng](FEATURES.md) · [Lịch sử cập nhật](CHANGELOG.md) · [Kế hoạch phát triển](ROADMAP.md)

## Chạy nhanh trên Chrome

Cần Flutter có Dart 3.10 trở lên thuộc dòng 3.x, Git và Chrome. Cấu hình mặc định kết nối Firebase **expense-tracker-40788**. Dùng tài khoản thử riêng để tránh thay đổi dữ liệu cá nhân.

```sh
git clone https://github.com/tulinh5002-spec/expense-tracker-app.git
cd expense-tracker-app
flutter pub get
flutter run -d chrome
```

Các bước trên khởi chạy giao diện. Để dùng OTP và kiểm tra các dịch vụ ngoài, xem [cấu hình môi trường](docs/INSTALLATION.md).

## Kiến trúc

```mermaid
flowchart LR
  App[Flutter] --> Auth[Firebase Authentication]
  Admin[Web Admin] --> Auth
  App --> DB[(Cloud Firestore)]
  Admin --> DB
  App --> OTP[Vercel • OTP]
  Admin --> API[Vercel • Quản lý tài khoản]
  API --> Auth
  OTP --> Auth
  OTP --> Mail[Gmail]
  App --> Worker[Cloudflare Workers]
  Worker --> Groq[Groq]
  Worker --> OCR[OCR.Space]
```

## Tìm mã nguồn và tài liệu

| Thư mục | Nội dung | Hướng dẫn |
| --- | --- | --- |
| [lib/](lib/) và [web/](web/) | Flutter, màn hình, dữ liệu và tích hợp trình duyệt | [Kiến trúc](docs/ARCHITECTURE.md) |
| [admin/](admin/) | Giao diện quản trị HTML, CSS, JavaScript | [Quản trị viên](docs/ADMIN_GUIDE.md) |
| [otp-server/](otp-server/) | Khôi phục mật khẩu và API quản lý người dùng | [API](docs/API.md) |
| [groq-worker/](groq-worker/) | Dịch vụ trung gian cho AI và OCR | [Triển khai](docs/DEPLOYMENT.md) |
| [firestore.rules](firestore.rules) | Quyền truy cập dữ liệu | [Cơ sở dữ liệu](docs/DATABASE.md) |
| [test/](test/) | Kiểm thử Flutter và JavaScript | [Đóng góp](CONTRIBUTING.md) |

## Nhóm phát triển

[Xem những người đã đóng góp trên GitHub](https://github.com/tulinh5002-spec/expense-tracker-app/graphs/contributors). Khi gửi lỗi liên quan đến tài khoản hoặc dữ liệu riêng tư, hãy đọc [hướng dẫn bảo mật](SECURITY.md) trước.
