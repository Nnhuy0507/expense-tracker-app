# Dữ liệu Cloud Firestore

[Kiến trúc](ARCHITECTURE.md) · [Quy tắc truy cập](../firestore.rules)

UID là mã người dùng từ Firebase Authentication. Bảng dưới liệt kê trường liên kết chính. Firestore không tự tạo khóa ngoại hay xóa dây chuyền.

| Collection | Liên kết và vai trò |
| --- | --- |
| Users | ID tài liệu là UID, lưu hồ sơ |
| Wallets | `userId` sở hữu ví, `balance` là số dư |
| Transactions | `userId`, `walletId`, `categoryId`, `type`, `amount` và `date` mô tả giao dịch |
| Categories | Danh mục cá nhân theo `userId` và danh mục chung có `isGlobal` |
| Budgets | Hạn mức `limitAmount` theo danh mục, ngày bắt đầu và kết thúc |
| Plans | `kind` là `goal` hoặc `loan`. `amount` là mục tiêu hoặc tiền gốc, `paid` là phần đã tích lũy hoặc đã trả |
| PlanEntries | Lịch sử theo `planId` và `userId` |
| RecurringReminders | Loại kỳ, ngày hạn, số ngày nhắc trước, ví, tùy chọn ghi chi và thời điểm `paidAt` |
| AppRatings | Đánh giá theo UID |
| Admins | Tài liệu theo UID xác định quyền quản trị |
| AdminLogs | Nhật ký thao tác quản trị |
| PasswordResets | Máy chủ OTP quản lý mã đã băm và thời hạn. Client không truy cập trực tiếp |

```mermaid
erDiagram
  Users ||--o{ Wallets : owns
  Users ||--o{ Transactions : records
  Wallets ||--o{ Transactions : funds
  Users ||--o{ Plans : creates
  Plans ||--o{ PlanEntries : tracks
  Users ||--o{ RecurringReminders : schedules
  Users ||--o{ Budgets : sets
```

Sơ đồ biểu diễn quan hệ logic. Danh mục mặc định còn có trong [sample_data.dart](../lib/features/page/add_transaction/models/sample_data.dart). Khi xuất dữ liệu, chú ý giao dịch có trường ngày dạng chuỗi ISO, còn lời nhắc dùng Firestore Timestamp.

**Phân biệt số dư** — Nạp tiền vào mục tiêu làm giảm số dư ví và tăng phần tích lũy. Ghi khoản vay chỉ thay đổi sổ nợ. Đánh dấu nhắc nhở chỉ tạo giao dịch khi đã bật ghi chi.
