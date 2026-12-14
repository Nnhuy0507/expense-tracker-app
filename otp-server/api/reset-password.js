const {
  MIN_PASSWORD_LENGTH,
  getAdmin,
  normalizeEmail,
  isValidEmail,
  checkCode,
  handler,
} = require('../lib/common');

/** POST /api/reset-password  { email, code, newPassword } */
module.exports = handler(async (body, res) => {
  const email = normalizeEmail(body.email);
  const newPassword = typeof body.newPassword === 'string' ? body.newPassword : '';
  if (!isValidEmail(email)) return res.status(400).json({ error: 'Email không hợp lệ' });
  if (newPassword.length < MIN_PASSWORD_LENGTH) {
    return res.status(400).json({ error: `Mật khẩu mới phải có ít nhất ${MIN_PASSWORD_LENGTH} ký tự` });
  }

  const admin = getAdmin();
  const result = await checkCode(admin.firestore(), email, String(body.code || ''));
  if (!result.ok) return res.status(result.status).json({ error: result.error });

  const user = await admin.auth().getUserByEmail(email);
  await admin.auth().updateUser(user.uid, { password: newPassword });
  // Đăng xuất mọi thiết bị đang dùng mật khẩu cũ
  await admin.auth().revokeRefreshTokens(user.uid);
  // Mã chỉ dùng được một lần (giữ lại bộ đếm gửi trong ngày)
  await result.ref.update({ codeHash: null, attempts: 0 });

  return res.status(200).json({ ok: true });
});
