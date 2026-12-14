# Đóng góp cho DoctorĐồng

1. Làm theo [hướng dẫn cài đặt](docs/INSTALLATION.md). Đọc [tính năng hiện tại](FEATURES.md) và [lộ trình](ROADMAP.md) trước khi đề xuất thay đổi.
2. Tạo nhánh riêng từ `main`, ví dụ `git switch -c feature/calendar-filter`. Giữ thay đổi tập trung vào một vấn đề.
3. Bổ sung kiểm thử cho hành vi mới. Với thao tác ghi tiền, kiểm tra số dư trước và sau, trường hợp bấm hai lần và hủy thao tác.
4. Chạy các kiểm tra phù hợp bên dưới. Cập nhật tài liệu khi đổi cấu hình hoặc hành vi.
5. Tạo pull request mô tả mục tiêu, cách thử, kết quả và ảnh giao diện có dữ liệu mẫu. Nêu rõ nếu cần đổi Firestore rules hoặc biến môi trường.

```sh
flutter analyze
flutter test test
node --test test/device_unlock.test.cjs
node --check admin/admin.js
cd otp-server
npm ci
npm test
```

Trước khi commit, xem `git diff --cached --stat` và `git diff --cached`. Không thêm khóa riêng, bản xuất giao dịch, thư mục build hoặc cấu hình máy cá nhân. Xem [SECURITY.md](SECURITY.md) nếu phát hiện dữ liệu nhạy cảm.
