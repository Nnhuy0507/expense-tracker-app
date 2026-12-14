const test = require('node:test');
const assert = require('node:assert');

process.env.OTP_SECRET = 'test-secret';
const { generateCode, hashCode, checkCode, docIdFor, MAX_ATTEMPTS } = require('../lib/common');

/** Firestore giả lập tối thiểu cho checkCode */
function fakeDb(initial) {
  const store = new Map(Object.entries(initial));
  return {
    store,
    collection: () => ({
      doc: (id) => ({
        get: async () => ({ exists: store.has(id), data: () => store.get(id) }),
        update: async (patch) => store.set(id, { ...store.get(id), ...patch }),
      }),
    }),
  };
}

const email = 'a@b.com';
const id = docIdFor(email);

test('generateCode luôn có 6 chữ số', () => {
  for (let i = 0; i < 1000; i++) assert.match(generateCode(), /^\d{6}$/);
});

test('mã đúng thì hợp lệ', async () => {
  const db = fakeDb({ [id]: { codeHash: hashCode(email, '123456'), expiresAt: Date.now() + 60000, attempts: 0 } });
  const r = await checkCode(db, email, '123456');
  assert.equal(r.ok, true);
});

test('mã sai thì tăng số lần thử, sai quá giới hạn thì huỷ mã', async () => {
  const db = fakeDb({ [id]: { codeHash: hashCode(email, '123456'), expiresAt: Date.now() + 60000, attempts: 0 } });
  for (let i = 1; i < MAX_ATTEMPTS; i++) {
    const r = await checkCode(db, email, '000000');
    assert.equal(r.ok, false);
    assert.equal(db.store.get(id).attempts, i);
  }
  const last = await checkCode(db, email, '000000');
  assert.match(last.error, /quá nhiều lần/);
  assert.equal(db.store.get(id).codeHash, null);
  // Sau khi bị huỷ, kể cả mã đúng cũng không dùng được
  assert.equal((await checkCode(db, email, '123456')).ok, false);
});

test('mã hết hạn thì bị từ chối', async () => {
  const db = fakeDb({ [id]: { codeHash: hashCode(email, '123456'), expiresAt: Date.now() - 1, attempts: 0 } });
  const r = await checkCode(db, email, '123456');
  assert.match(r.error, /hết hạn/);
});

test('mã sai định dạng bị từ chối mà không tính lần thử', async () => {
  const db = fakeDb({ [id]: { codeHash: hashCode(email, '123456'), expiresAt: Date.now() + 60000, attempts: 0 } });
  assert.equal((await checkCode(db, email, '12ab')).ok, false);
  assert.equal(db.store.get(id).attempts, 0);
});
