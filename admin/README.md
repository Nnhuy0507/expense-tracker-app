# Web Admin DoctorĐồng (`admin/`)

Thư mục này tách riêng mã nguồn giao diện quản trị khỏi ứng dụng Flutter (`lib/`, `web/`).

- Trang web chính: https://expense-tracker-40788.web.app/
- Trang quản trị: https://expense-tracker-40788.web.app/admin/
- API quản lý tài khoản: `https://expense-tracker-otp-40788.vercel.app/api/admin-users`

## Cấu trúc phần quản trị
| Đường dẫn | Mục đích |
|---|---|
| `admin/` | Giao diện web admin (HTML, CSS, JS thuần, Firebase JS SDK qua CDN) |
| `firestore.rules` | Rules phân quyền `Admins`, `Categories` (chung `isGlobal` & riêng theo `userId`), `AppRatings`, `AdminLogs` |
| `firebase.json` | Cấu hình Hosting tự copy `admin/` vào `build/web/admin/` khi deploy và rewrite `/admin/**` |
| `otp-server/api/admin-users.js` | API danh sách / khoá / mở khoá / xoá tài khoản (chạy trên Vercel) |
| `otp-server/scripts/make-admin.js` | Script cấp hoặc gỡ quyền admin cho một email |

## Chạy thử cục bộ
Chỉ cần phục vụ thư mục `admin/` bằng static server bất kỳ:
```powershell
npx serve admin
```

## Deploy lên `expense-tracker-40788`
```powershell
# 1. Cập nhật Firestore rules
firebase deploy --only firestore:rules --project expense-tracker-40788

# 2. Build app Flutter và deploy Hosting (firebase.json tự copy admin/ vào build/web/admin/)
flutter build web --release --dart-define=OTP_SERVER_URL=https://expense-tracker-otp-40788.vercel.app
firebase deploy --only hosting --project expense-tracker-40788
```

Deploy `otp-server` lên Vercel (khi sửa `otp-server/`):
```powershell
cd otp-server
npm install
npx vercel --prod
```

## Cấp quyền admin
Tải file service account từ Firebase Console (`expense-tracker-40788` → Project settings → Service accounts → Generate new private key), lưu ngoài thư mục dự án, sau đó chạy:
```powershell
cd otp-server
npm install
$env:GOOGLE_APPLICATION_CREDENTIALS="D:\secrets\firebase-adminsdk.json"
node scripts/make-admin.js email@vidu.com            # cấp quyền
node scripts/make-admin.js email@vidu.com --remove   # gỡ quyền
```
Tài khoản cần được đăng ký trong app trước khi cấp quyền.
