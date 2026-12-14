const nodemailer = require('nodemailer');
const {
  CODE_TTL_MS,
  RESEND_COOLDOWN_MS,
  MAX_SENDS_PER_DAY,
  COLLECTION,
  getAdmin,
  normalizeEmail,
  isValidEmail,
  docIdFor,
  generateCode,
  hashCode,
  handler,
} = require('../lib/common');

/** POST /api/send-code  { email }  -> gửi mã 6 số về email */
module.exports = handler(async (body, res) => {
  const email = normalizeEmail(body.email);
  if (!isValidEmail(email)) {
    return res.status(400).json({ error: 'Email không hợp lệ' });
  }

  const admin = getAdmin();
  try {
    await admin.auth().getUserByEmail(email);
  } catch (e) {
    if (e.code === 'auth/user-not-found') {
      return res.status(404).json({ error: 'Email này chưa được đăng ký tài khoản' });
    }
    throw e;
  }

  const db = admin.firestore();
  const ref = db.collection(COLLECTION).doc(docIdFor(email));
  const snap = await ref.get();
  const prev = snap.exists ? snap.data() : {};
  const now = Date.now();
  const today = new Date(now).toISOString().slice(0, 10);

  if (prev.lastSentAt && now - prev.lastSentAt < RESEND_COOLDOWN_MS) {
    const wait = Math.ceil((RESEND_COOLDOWN_MS - (now - prev.lastSentAt)) / 1000);
    return res.status(429).json({ error: `Vui lòng chờ ${wait} giây rồi gửi lại`, retryAfter: wait });
  }
  const sendsToday = prev.day === today ? prev.sendsToday || 0 : 0;
  if (sendsToday >= MAX_SENDS_PER_DAY) {
    return res.status(429).json({ error: 'Bạn đã yêu cầu quá nhiều mã hôm nay. Vui lòng thử lại vào ngày mai.' });
  }

  const code = generateCode();
  await ref.set({
    codeHash: hashCode(email, code),
    expiresAt: now + CODE_TTL_MS,
    attempts: 0,
    lastSentAt: now,
    day: today,
    sendsToday: sendsToday + 1,
  });

  const transporter = nodemailer.createTransport({
    service: 'gmail',
    auth: { user: process.env.GMAIL_USER, pass: process.env.GMAIL_APP_PASSWORD },
  });

  try {
    await transporter.sendMail({
      from: `"DoctorĐồng" <${process.env.GMAIL_USER}>`,
      to: email,
      subject: `${code} là mã đặt lại mật khẩu DoctorĐồng`,
      text:
        `Mã đặt lại mật khẩu của bạn là: ${code}\n\n` +
        `Mã có hiệu lực trong ${CODE_TTL_MS / 60000} phút. ` +
        'Nếu bạn không yêu cầu đặt lại mật khẩu, hãy bỏ qua email này.',
      html: emailHtml(code),
    });
  } catch (e) {
    // Gửi thất bại -> huỷ mã và cho phép gửi lại ngay
    await ref.set({ ...prev, codeHash: null, lastSentAt: prev.lastSentAt || null }, { merge: false });
    console.error('Gửi email thất bại:', e);
    return res.status(502).json({ error: 'Không gửi được email, vui lòng thử lại sau' });
  }

  return res.status(200).json({
    ok: true,
    expiresInSeconds: CODE_TTL_MS / 1000,
    resendAfterSeconds: RESEND_COOLDOWN_MS / 1000,
  });
});

function emailHtml(code) {
  return `
  <div style="font-family:Arial,sans-serif;background:#0A0A0F;padding:32px 16px">
    <div style="max-width:420px;margin:auto;background:#1C1C26;border:1px solid #2A2A38;border-radius:16px;padding:28px;color:#F2F0E8">
      <h2 style="margin:0 0 8px;color:#D4A843">DoctorĐồng</h2>
      <p style="margin:0 0 20px;color:#B8B8C6">Bạn vừa yêu cầu đặt lại mật khẩu. Nhập mã dưới đây vào ứng dụng:</p>
      <div style="font-size:34px;font-weight:bold;letter-spacing:10px;text-align:center;background:#13131A;border:1px solid #D4A843;border-radius:12px;padding:16px;color:#D4A843">${code}</div>
      <p style="margin:20px 0 0;font-size:13px;color:#7A7A8C">Mã có hiệu lực trong ${CODE_TTL_MS / 60000} phút.
      Nếu bạn không yêu cầu, hãy bỏ qua email này — mật khẩu của bạn vẫn an toàn.</p>
    </div>
  </div>`;
}
