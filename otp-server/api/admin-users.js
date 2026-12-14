const { getAdmin, handler } = require('../lib/common');

/**
 * POST /api/admin-users   (Header: Authorization: Bearer <Firebase ID token của admin>)
 *   { action: 'list' }                       → danh sách tài khoản Auth
 *   { action: 'disable' | 'enable', uid }    → khoá / mở khoá
 *   { action: 'delete', uid }                → xoá tài khoản + toàn bộ dữ liệu
 * Chỉ tài khoản có document Admins/{uid} mới gọi được.
 */
const DATA_COLLECTIONS = [
  'Transactions',
  'Wallets',
  'Budgets',
  'Categories',
  'Plans',
  'PlanEntries',
  'RecurringReminders',
  'AppRatings',
];

async function requireAdmin(admin, req) {
  const m = /^Bearer (.+)$/.exec(req.headers.authorization || '');
  if (!m) return null;
  try {
    const decoded = await admin.auth().verifyIdToken(m[1]);
    const snap = await admin.firestore().collection('Admins').doc(decoded.uid).get();
    return snap.exists ? decoded : null;
  } catch {
    return null;
  }
}

async function deleteWhere(db, collection, uid) {
  const snap = await db.collection(collection).where('userId', '==', uid).get();
  for (let i = 0; i < snap.docs.length; i += 450) {
    const batch = db.batch();
    snap.docs.slice(i, i + 450).forEach((d) => batch.delete(d.ref));
    await batch.commit();
  }
  return snap.size;
}

module.exports = handler(async (body, res, req) => {
  const admin = getAdmin();
  const caller = await requireAdmin(admin, req);
  if (!caller) return res.status(403).json({ error: 'Bạn không có quyền quản trị' });

  const db = admin.firestore();
  const auth = admin.auth();
  const { action } = body;
  const uid = typeof body.uid === 'string' ? body.uid : '';

  if (action === 'list') {
    const users = [];
    let pageToken;
    do {
      const page = await auth.listUsers(1000, pageToken);
      page.users.forEach((u) => users.push({
        uid: u.uid,
        email: u.email || '',
        disabled: u.disabled,
        createdAt: u.metadata.creationTime,
        lastSignInAt: u.metadata.lastSignInTime || null,
      }));
      pageToken = page.pageToken;
    } while (pageToken && users.length < 5000);
    return res.status(200).json({ ok: true, users });
  }

  if (!uid) return res.status(400).json({ error: 'Thiếu uid' });
  if (uid === caller.uid) return res.status(400).json({ error: 'Không thể thao tác trên chính tài khoản admin đang dùng' });
  const targetAdmin = await db.collection('Admins').doc(uid).get();
  if (targetAdmin.exists) return res.status(400).json({ error: 'Không thể khoá hoặc xoá tài khoản có quyền quản trị' });

  const log = (detail) => db.collection('AdminLogs').add({
    adminUid: caller.uid,
    adminEmail: caller.email || '',
    action,
    targetUid: uid,
    detail,
    createdAt: new Date().toISOString(),
  });

  if (action === 'disable' || action === 'enable') {
    const user = await auth.updateUser(uid, { disabled: action === 'disable' });
    if (action === 'disable') await auth.revokeRefreshTokens(uid);
    await log(user.email || '');
    return res.status(200).json({ ok: true, disabled: user.disabled });
  }

  if (action === 'delete') {
    let email = '';
    try { email = (await auth.getUser(uid)).email || ''; } catch { /* đã xoá khỏi Auth */ }
    const counts = {};
    for (const c of DATA_COLLECTIONS) counts[c] = await deleteWhere(db, c, uid);
    await db.collection('AppRatings').doc(uid).delete();
    await db.collection('Users').doc(uid).delete();
    try { await auth.deleteUser(uid); } catch (e) { if (e.code !== 'auth/user-not-found') throw e; }
    await log(`${email} · ${JSON.stringify(counts)}`);
    return res.status(200).json({ ok: true, deleted: counts });
  }

  return res.status(400).json({ error: 'Hành động không hợp lệ' });
});
