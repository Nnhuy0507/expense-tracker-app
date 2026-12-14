# DoctorĐồng · Hướng dẫn bản web 40788 ngày 14/12/2026

[Mở ứng dụng](https://expense-tracker-40788.web.app/)

## Dùng thử bốn chức năng mới

Ba công cụ đầu nằm dưới cụm ví ở Trang chủ. Chấm báo hiệu có mục tiêu hoặc khoản nợ đến hạn. Các công cụ này dùng VND.

| Chức năng | Cách dùng | Kết quả cần kiểm tra |
| --- | --- | --- |
| Lịch thu chi | Chọn tháng rồi chạm vào ngày có giao dịch. | Chấm xanh báo có thu. Màu đỏ càng đậm thì tổng chi càng cao so với các ngày trong tháng. Chuyển ví không tính vào thu chi. |
| Tiết kiệm | Tạo mục tiêu 1.000.000 đ, chọn hạn, nạp 100.000 đ từ ví thử rồi rút 20.000 đ về cùng ví. | Mục tiêu còn 80.000 đ, ví giảm 80.000 đ. Xem lịch sử nạp rút và số cần dành mỗi ngày. Rút hết trước khi xóa mục tiêu. |
| Vay nợ | Chọn Đi vay hoặc Cho vay, nhập tên, số tiền và ngày hẹn. Với khoản 500.000 đ, ghi nhận trả hoặc thu 100.000 đ. | Còn 400.000 đ. Sổ theo dõi riêng, không tính lãi và không tự cập nhật ví. |
| Nhập nhanh bằng giọng nói | Vào Thêm → Nhập nhanh bằng giọng nói, cho phép micro và nói “Ăn sáng 35 nghìn”. | Kiểm tra số tiền 35.000 đ, danh mục và ví trước khi lưu. Nếu trình duyệt không hỗ trợ micro, nhập câu bằng bàn phím. |

Đã gỡ Giao dịch định kỳ. Lịch cũ không hiện trong danh sách đến hạn. Dữ liệu cũ, giao dịch đã ghi và báo cáo tháng vẫn được giữ lại.

## Chạy từ mã nguồn

Gói ZIP chứa mã Flutter Web hiện tại, các kiểm thử, cấu hình Firebase, quy tắc Firestore và mã Worker hỗ trợ AI. Không kèm bản tham khảo 9c3d8, dự án native, dữ liệu người dùng, khóa API riêng hoặc thư mục build.

1. Giải nén vào thư mục mới. Mở terminal tại nơi chứa pubspec.yaml.
2. Cài Flutter có Dart 3.10 trở lên trong dòng 3.x, Chrome và Node.js để chạy kiểm thử JavaScript.
3. Chạy lần lượt các lệnh sau.

~~~sh
flutter pub get
flutter test test
node --test test/device_unlock.test.cjs
flutter run -d chrome
~~~

**Lưu ý về dữ liệu** — Cấu hình web trỏ tới Firebase expense-tracker-40788 đang hoạt động. Dùng tài khoản thử riêng khi thao tác với ví. Đăng nhập Google cần tên miền được Firebase cho phép. Thử mở khóa thiết bị trên HTTPS bằng tài khoản email và mật khẩu đã bật tính năng trên chính thiết bị đó.

Nếu tự triển khai Worker AI, xem groq-worker/wrangler.toml, đặt WEB_ORIGIN theo địa chỉ web và cấu hình GROQ_API_KEY bằng Wrangler secret. Không đặt khóa riêng trong mã web.

## Quên mật khẩu bằng mã OTP

Màn đăng nhập có nút **Quên mật khẩu?** để nhập email, nhận mã 6 số, xác nhận và đặt mật khẩu mới. Mã server nằm trong `otp-server/`, dùng Firebase Admin của project `expense-tracker-40788` và Gmail App Password.

1. Xem `otp-server/README.md` để tạo service account, Gmail App Password và các biến môi trường Vercel.
2. Sau khi deploy, thêm URL server vào `api_keys.json`:

~~~json
"OTP_SERVER_URL": "https://ten-project.vercel.app"
~~~

3. Chạy hoặc biên dịch app bằng `--dart-define-from-file=api_keys.json`. Không commit `api_keys.json` hoặc file service account.

## Biên dịch và cập nhật web

Chỉ chạy bước triển khai khi muốn thay thế bản đang phục vụ và đã kiểm tra firestore.rules. Cần Firebase CLI đăng nhập bằng tài khoản có quyền triển khai.

~~~sh
flutter build web --release --dart-define-from-file=api_keys.json
firebase deploy --only "firestore:rules,hosting" --project expense-tracker-40788
~~~

## Tra cứu mã

- lib/features/page/planning/ chứa lịch, mục tiêu, vay nợ và xử lý câu nói.
- lib/features/page/HomePage/HomePage.dart và lib/features/page/add_transaction/AddPage.dart là các điểm mở chức năng.
- web/voice_entry.js kết nối trình duyệt với micro. test/planning_test.dart kiểm tra các luồng mới.
- FEATURES.md liệt kê chức năng đang có. ROADMAP.md ghi định hướng phát triển.
- THAY-DOI.txt liệt kê tệp mã nguồn trong gói có thay đổi so với Git 605eb82 ngày 12/12/2026. M là đã sửa, ?? là tệp mới chưa được Git theo dõi. Danh sách có thể gồm thay đổi trước tối 14/12.
