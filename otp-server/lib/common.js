const crypto = require('node:crypto');
const admin = require('firebase-admin');

// ── Cấu hình ──────────────────────────────────────────────────────
const CODE_TTL_MS = 10 * 60 * 1000;   // mã hết hạn sau 10 phút
const RESEND_COOLDOWN_MS = 60 * 1000; // chờ 60 giây mới được gửi lại
const MAX_SENDS_PER_DAY = 5;          // tối đa 5 lần gửi / email / ngày
const MAX_ATTEMPTS = 5;               // nhập sai 5 lần thì mã bị huỷ
const MIN_PASSWORD_LENGTH = 8;        // khớp với app (Đổi mật khẩu)
const COLLECTION = 'PasswordResets';  // không mở trong firestore.rules -> app không đọc được

// ── Firebase Admin ────────────────────────────────────────────────
function getAdmin() {
  if (!admin.apps.length) {
    const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
    if (!raw) throw new Error('Thiếu biến môi trường FIREBASE_SERVICE_ACCOUNT');
    // Chấp nhận cả JSON thô lẫn chuỗi base64 của file service account
    const json = raw.trim().startsWith('{')
      ? raw
      : Buffer.from(raw, 'base64').toString('utf8');
    admin.initializeApp({ credential: admin.credential.cert(JSON.parse(json)) });
  }
  return admin;
}

// ── Tiện ích ──────────────────────────────────────────────────────
function normalizeEmail(email) {
  return typeof email === 'string' ? email.trim().toLowerCase() : '';
}

function isValidEmail(email) {
  return /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email);
}

/** Id tài liệu = hash của email, để không lộ email trong đường dẫn. */
function docIdFor(email) {
  return crypto.createHash('sha256').update(email).digest('hex');
}

function generateCode() {
  return crypto.randomInt(0, 1_000_000).toString().padStart(6, '0');
}

/** Chỉ lưu HMAC của mã (không lưu mã gốc). */
function hashCode(email, code) {
  const secret = process.env.OTP_SECRET;
  if (!secret) throw new Error('Thiếu biến môi trường OTP_SECRET');
  return crypto.createHmac('sha256', secret).update(`${email}:${code}`).digest('hex');
}

function safeEqual(a, b) {
  const ba = Buffer.from(a, 'hex');
  const bb = Buffer.from(b, 'hex');
  return ba.length === bb.length && crypto.timingSafeEqual(ba, bb);
}

/**
 * Kiểm tra mã. Trả về { ok, status, error, ref, data }.
 * Mỗi lần sai sẽ tăng số lần thử; sai quá MAX_ATTEMPTS thì xoá mã.
 */
async function checkCode(db, email, code) {
  if (!/^\d{6}$/.test(code || '')) {
    return { ok: false, status: 400, error: 'Mã xác nhận gồm 6 chữ số' };
  }
  const ref = db.collection(COLLECTION).doc(docIdFor(email));
  const snap = await ref.get();
  const data = snap.exists ? snap.data() : null;

  if (!data || !data.codeHash) {
    return { ok: false, status: 400, error: 'Mã không đúng hoặc đã hết hạn. Vui lòng gửi lại mã.' };
  }
  if (Date.now() > data.expiresAt) {
    await ref.update({ codeHash: null });
    return { ok: false, status: 400, error: 'Mã đã hết hạn. Vui lòng gửi lại mã.' };
  }
  if (!safeEqual(hashCode(email, code), data.codeHash)) {
    const attempts = (data.attempts || 0) + 1;
    if (attempts >= MAX_ATTEMPTS) {
      await ref.update({ codeHash: null, attempts });
      return { ok: false, status: 400, error: 'Nhập sai quá nhiều lần. Vui lòng gửi lại mã mới.' };
    }
    await ref.update({ attempts });
    return {
      ok: false,
      status: 400,
      error: `Mã không đúng. Bạn còn ${MAX_ATTEMPTS - attempts} lần thử.`,
    };
  }
  return { ok: true, ref, data };
}

// ── HTTP ──────────────────────────────────────────────────────────
function setCors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
}

/** Bọc handler: CORS, chỉ nhận POST, đọc body JSON, bắt lỗi chung. */
function handler(fn) {
  return async (req, res) => {
    setCors(res);
    if (req.method === 'OPTIONS') return res.status(204).end();
    if (req.method !== 'POST') return res.status(405).json({ error: 'Chỉ hỗ trợ POST' });
    try {
      let body = req.body;
      if (typeof body === 'string') body = JSON.parse(body || '{}');
      await fn(body || {}, res, req);
    } catch (e) {
      console.error(e);
      res.status(500).json({ error: 'Lỗi máy chủ, vui lòng thử lại sau' });
    }
  };
}

module.exports = {
  CODE_TTL_MS,
  RESEND_COOLDOWN_MS,
  MAX_SENDS_PER_DAY,
  MAX_ATTEMPTS,
  MIN_PASSWORD_LENGTH,
  COLLECTION,
  getAdmin,
  normalizeEmail,
  isValidEmail,
  docIdFor,
  generateCode,
  hashCode,
  safeEqual,
  checkCode,
  handler,
};
