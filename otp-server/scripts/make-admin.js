/**
 * Cấp hoặc gỡ quyền admin cho một tài khoản đã đăng ký.
 *   node scripts/make-admin.js <email> [--remove]
 * Cần biến môi trường GOOGLE_APPLICATION_CREDENTIALS trỏ tới file service account,
 * ví dụ: $env:GOOGLE_APPLICATION_CREDENTIALS="D:\secrets\firebase-adminsdk.json"
 */
const admin = require('firebase-admin');

(async () => {
  const email = (process.argv[2] || '').trim().toLowerCase();
  const remove = process.argv.includes('--remove');
  if (!email) { console.error('Cách dùng: node scripts/make-admin.js <email> [--remove]'); process.exit(1); }
  admin.initializeApp({ credential: admin.credential.applicationDefault() });
  const user = await admin.auth().getUserByEmail(email);
  const ref = admin.firestore().collection('Admins').doc(user.uid);
  if (remove) {
    await ref.delete();
    console.log(`Đã gỡ quyền admin của ${email}`);
  } else {
    await ref.set({ email, createdAt: new Date().toISOString() });
    console.log(`Đã cấp quyền admin cho ${email} (uid ${user.uid})`);
  }
  process.exit(0);
})().catch((e) => { console.error('Lỗi:', e.message); process.exit(1); });
