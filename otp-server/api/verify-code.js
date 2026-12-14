const { getAdmin, normalizeEmail, isValidEmail, checkCode, handler } = require('../lib/common');

/**
 * POST /api/verify-code  { email, code }
 * Kiểm tra mã trước khi app chuyển sang bước nhập mật khẩu mới.
 * Mã KHÔNG bị tiêu thụ ở đây; /api/reset-password sẽ kiểm tra lại.
 */
module.exports = handler(async (body, res) => {
  const email = normalizeEmail(body.email);
  if (!isValidEmail(email)) return res.status(400).json({ error: 'Email không hợp lệ' });

  const result = await checkCode(getAdmin().firestore(), email, String(body.code || ''));
  if (!result.ok) return res.status(result.status).json({ error: result.error });
  return res.status(200).json({ ok: true });
});
