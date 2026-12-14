# Expense Tracker — Kế hoạch phát triển V2

Ghi nhận ngày 14/12/2026. Mục tiêu là phát triển ứng dụng quản lý chi tiêu thành trợ lý tài chính cá nhân trên điện thoại và web. Các hạng mục V2 dưới đây là đề xuất ban đầu. Xem [kiểm kê tính năng](FEATURES.md) để biết phần nào đã được triển khai và các giới hạn hiện tại.

## Những quyết định đã thống nhất

- Phát triển trên mã nguồn Flutter ở thư mục gốc. Giữ dự án Firebase `expense-tracker-40788`, tài khoản và dữ liệu hiện có. Website chính là https://expense-tracker-40788.web.app/.
- Dùng bản `expense-tracker-app-9c3d8` trong thư mục con làm tham khảo giao diện và chức năng. Không chuyển người dùng hay dữ liệu sang dự án đó.
- Bản 40788 đã nhận các thay đổi về đăng nhập, ví, quản lý danh mục, thêm giao dịch, giao diện AI, cài đặt và CSV. Giữ dịch vụ AI và OCR của 40788 qua proxy trên web. Không đóng gói khóa bí mật vào bản web.
- Bản phát hành trước đã qua kiểm thử khởi tạo và đối chiếu tệp triển khai. Các luồng sau đăng nhập vẫn cần kiểm thử thực tế.

## V2.0 — Ưu tiên giao diện và bố cục thích ứng

Đề xuất bắt đầu bằng hệ thống màu, chữ, khoảng cách và trang tổng quan trên cả điện thoại lẫn máy tính. Sau khi thống nhất mẫu, áp dụng lần lượt cho các màn hình còn lại.

- [ ] Màn hình khởi động và hướng dẫn lần đầu.
- [ ] Đăng nhập, đăng ký và các trạng thái lỗi.
- [ ] Trang chủ có lời chào theo giờ, thông báo, ẩn số dư, thu chi, thao tác nhanh, nhận xét AI, tiến độ ngân sách, giao dịch gần đây và khoản sắp đến hạn. Cho phép tùy chỉnh các khối.
- [ ] Thẻ ví vuốt ngang, tùy chỉnh màu và ảnh nền, che số thẻ, lịch sử từng ví.
- [ ] Điều hướng có chuyển động nhẹ. Trên điện thoại dùng 5 mục Trang chủ, Thống kê, Thêm, AI, Cá nhân.
- [ ] Nút thêm mở các lựa chọn nhập tay, chụp hóa đơn, chọn ảnh, chuyển ví và sau này là giọng nói.
- [ ] Thống kê tương tác, chạm biểu đồ để xem giao dịch tương ứng.
- [ ] Chế độ sáng và tối. Năm chủ đề đề xuất gồm xanh ngọc, xanh biển, tím, hồng và đen.
- [ ] Dưới 600 px dùng thanh dưới, từ 600 đến 1023 px dùng thanh bên thu gọn, từ 1024 px dùng thanh bên đầy đủ và bố cục nhiều cột.
- [ ] Đồng bộ font Be Vietnam Pro, biểu tượng, góc bo 16–24 px, hiệu ứng tải và chuyển trang. Màu gợi ý gồm xanh ngọc #10B981, tím #8B5CF6, nền sáng #F5F7FA, nền tối #0F172A. Dùng nhãn và dấu cộng/trừ cùng màu xanh lá cho thu, đỏ san hô cho chi.

Trang Cá nhân nhóm theo tài khoản, quản lý tài chính, cá nhân hóa, bảo mật và dữ liệu. Trên máy tính có thể truy cập trực tiếp các tính năng chính từ thanh bên.

## Các giai đoạn tiếp theo

| Phiên bản | Phạm vi đề xuất |
| --- | --- |
| V2.1 | Lọc tuần, tháng, quý, năm và so sánh cùng kỳ. Biểu đồ vành khuyên theo danh mục, đường số dư, cột thu chi, vùng tích lũy, radar sức khỏe tài chính. Lịch tô màu theo mức chi, chi tiết từng ngày, báo cáo PDF. |
| V2.2 | Mục tiêu tiết kiệm có ảnh, hạn, tiến độ, mức cần tiết kiệm mỗi ngày và lịch sử nạp rút. Quản lý vay và cho vay, trả từng phần, lãi tùy chọn, nhắc hạn. Chuyển ví, nhiều tiền tệ. Bắt đầu với số dư quản lý thủ công. |
| V2.3 | Nhập nhiều giao dịch bằng văn bản hoặc giọng nói. AI phân tích, lập kế hoạch, dự báo và tùy chọn giọng điệu. Hiển thị biểu đồ, lịch sử chat, gợi ý và thẻ xác nhận trước khi lưu giao dịch. Tính số liệu từ dữ liệu thực, ghi rõ phần dự báo. |
| V2.4 | Chuỗi ngày ghi chép, huy hiệu, điểm kinh nghiệm, thử thách tuần, linh vật heo đất và hiệu ứng hoàn thành mục tiêu. Ngôn ngữ, mã PIN, sinh trắc học trên thiết bị hỗ trợ, quản lý thiết bị, nhập dữ liệu, xuất Excel và sao lưu. |

## Cách triển khai đề xuất

- Sao lưu trước khi sửa, kiểm tra các thay đổi đang có, chạy thử trên localhost trước khi phát hành. Kiểm tra đăng nhập, số dư, giao dịch, danh mục, AI và OCR trên nhiều kích thước màn hình.
- Trên máy hiện tại SDK nằm ở `E:\DevTools\flutter`. Nếu cấu hình sinh tự động vẫn trỏ tới ổ F, chạy lại `flutter pub get` bằng SDK đúng.
- Thư viện tham khảo gồm fl_chart, flutter_animate, lottie, shimmer, table_calendar, speech_to_text, local_auth, pdf, printing, confetti và google_fonts. Cân nhắc flutter_riverpod và go_router sau khi đánh giá kiến trúc hiện tại. Danh sách này chưa phải quyết định thêm phụ thuộc.
