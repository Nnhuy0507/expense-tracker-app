import { initializeApp } from 'https://www.gstatic.com/firebasejs/11.0.2/firebase-app.js';
import {
  getAuth, onAuthStateChanged, signInWithEmailAndPassword, signOut,
} from 'https://www.gstatic.com/firebasejs/11.0.2/firebase-auth.js';
import {
  getFirestore, collection, getDocs, doc, getDoc, setDoc, deleteDoc, addDoc,
  runTransaction, writeBatch,
} from 'https://www.gstatic.com/firebasejs/11.0.2/firebase-firestore.js';
import { downloadXlsx } from './xlsx.js';

// Cùng project web với app (lib/firebase_options.dart → web)
const firebaseConfig = {
  apiKey: 'AIzaSyAi6p0uDAPvpqP3vQuKXNHNpA7fIOk8Fck',
  appId: '1:137451410300:web:8d9f4ba8285f85be754af9',
  messagingSenderId: '137451410300',
  projectId: 'expense-tracker-40788',
  authDomain: 'expense-tracker-40788.firebaseapp.com',
  storageBucket: 'expense-tracker-40788.firebasestorage.app',
};
const ADMIN_API = 'https://expense-tracker-otp-40788.vercel.app/api/admin-users';

// Danh mục mặc định của app (lib/features/page/add_transaction/models/sample_data.dart)
const DEFAULT_CATEGORIES = [
  ['1', 'Ăn uống', '🍔', '#E05555', 'expense'], ['2', 'Shopping', '🛍️', '#D4A843', 'expense'],
  ['3', 'Di chuyển', '🚗', '#5B8CFF', 'expense'], ['4', 'Sức khỏe', '💊', '#2ECC8A', 'expense'],
  ['5', 'Giải trí', '🎬', '#B05BFF', 'expense'], ['6', 'Nhà ở', '🏠', '#FF8C42', 'expense'],
  ['9', 'Hóa đơn', '📄', '#FF8C42', 'expense'], ['10', 'Giáo dục', '📚', '#5B8CFF', 'expense'],
  ['11', 'Du lịch', '✈️', '#B05BFF', 'expense'], ['12', 'Trả nợ', '💸', '#E05555', 'expense'],
  ['13', 'Đầu tư', '📈', '#2ECC8A', 'expense'], ['14', 'Bảo hiểm', '🛡️', '#D4A843', 'expense'],
  ['15', 'Thú cưng', '🐾', '#FF8C42', 'expense'], ['16', 'Quà tặng', '🎀', '#B05BFF', 'expense'],
  ['17', 'Từ thiện', '❤️', '#E05555', 'expense'], ['18', 'Làm đẹp', '💄', '#D4A843', 'expense'],
  ['19', 'Thể thao', '⚽', '#2ECC8A', 'expense'], ['20', 'Điện tử', '📱', '#5B8CFF', 'expense'],
  ['7', 'Lương', '💰', '#2ECC8A', 'income'], ['8', 'Thưởng', '🎁', '#D4A843', 'income'],
].map(([id, name, icon, colorHex, type]) => ({ id, name, icon, colorHex, type, isGlobal: true }));

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);

// ---------------------------------------------------------------- tiện ích
const $ = (sel) => document.querySelector(sel);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => (
  { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const vnd = (n) => `${new Intl.NumberFormat('vi-VN').format(Math.round(n || 0))} ₫`;
const toDate = (v) => {
  if (!v) return null;
  if (typeof v.toDate === 'function') return v.toDate();
  const d = new Date(v);
  return Number.isNaN(d.getTime()) ? null : d;
};
const fmtDate = (v, withTime = false) => {
  const d = toDate(v);
  if (!d) return '—';
  const opts = { day: '2-digit', month: '2-digit', year: 'numeric' };
  if (withTime) Object.assign(opts, { hour: '2-digit', minute: '2-digit' });
  return d.toLocaleString('vi-VN', opts);
};
const TYPE_LABEL = { income: 'Thu', expense: 'Chi', transfer: 'Chuyển' };

function toast(msg, isError = false) {
  const t = $('#toast');
  t.textContent = msg;
  t.className = `toast${isError ? ' err' : ''}`;
  clearTimeout(toast.timer);
  toast.timer = setTimeout(() => t.classList.add('hidden'), 3500);
}

function openModal(html, narrow = false) {
  $('#modal-card').className = `modal-card${narrow ? ' narrow' : ''}`;
  $('#modal-card').innerHTML = html;
  $('#modal').classList.remove('hidden');
}
function closeModal() { $('#modal').classList.add('hidden'); }
$('#modal').addEventListener('click', (e) => {
  if (e.target.id === 'modal' || e.target.closest('[data-close]')) closeModal();
});

function confirmBox(title, message, okLabel = 'Xác nhận') {
  return new Promise((resolve) => {
    openModal(`<h2>${esc(title)}</h2><p class="muted">${message}</p>
      <div class="modal-actions">
        <button class="btn ghost" id="cf-no">Huỷ</button>
        <button class="btn primary" id="cf-yes">${esc(okLabel)}</button>
      </div>`, true);
    $('#cf-no').onclick = () => { closeModal(); resolve(false); };
    $('#cf-yes').onclick = () => { closeModal(); resolve(true); };
  });
}

function downloadCsv(filename, rows) {
  const csv = rows.map((r) => r.map((c) => `"${String(c ?? '').replace(/"/g, '""')}"`).join(',')).join('\r\n');
  const blob = new Blob([`\uFEFF${csv}`], { type: 'text/csv;charset=utf-8' });
  const a = Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: filename });
  a.click();
  URL.revokeObjectURL(a.href);
}

async function adminApi(body) {
  const token = await auth.currentUser.getIdToken();
  const res = await fetch(ADMIN_API, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Lỗi máy chủ (${res.status})`);
  return data;
}

// ---------------------------------------------------------------- dữ liệu
const state = {
  users: [], authUsers: new Map(), admins: new Set(), transactions: [], wallets: [], budgets: [],
  categories: [], ratings: [], logs: [], authError: '',
};

async function readAll(name) {
  const snap = await getDocs(collection(db, name));
  return snap.docs.map((d) => ({ ...d.data(), id: d.id }));
}

async function loadData() {
  $('#loading').classList.remove('hidden');
  $('#content').innerHTML = '';
  try {
    const [users, admins, transactions, wallets, budgets, categories, ratings, logs] = await Promise.all([
      readAll('Users'),
      readAll('Admins').catch(() => []),
      readAll('Transactions'),
      readAll('Wallets'),
      readAll('Budgets'),
      readAll('Categories'),
      readAll('AppRatings'),
      readAll('AdminLogs'),
    ]);
    Object.assign(state, {
      users,
      admins: new Set(admins.map((a) => a.id)),
      transactions,
      wallets,
      budgets,
      categories,
      ratings,
      logs,
    });
    state.transactions.sort((a, b) => (toDate(b.date) ?? 0) - (toDate(a.date) ?? 0));
    state.logs.sort((a, b) => (toDate(b.createdAt) ?? 0) - (toDate(a.createdAt) ?? 0));
    try {
      const { users: list } = await adminApi({ action: 'list' });
      state.authUsers = new Map(list.map((u) => [u.uid, u]));
      state.authError = '';
    } catch (e) {
      state.authUsers = new Map();
      state.authError = e.message;
    }
  } catch (e) {
    toast(`Không tải được dữ liệu: ${e.message}`, true);
  } finally {
    $('#loading').classList.add('hidden');
  }
}

const isGlobalCategory = (c) => c && (c.isGlobal === true || !c.userId);
const globalCategories = () => state.categories.filter(isGlobalCategory);
const categoryList = () => {
  const globals = globalCategories();
  return globals.length ? globals : DEFAULT_CATEGORIES;
};
const categoryOf = (id) => {
  if (id === 'transfer' || id === 'TRANSFER_SYSTEM') {
    return { id, name: 'Chuyển khoản', icon: '🔁', colorHex: '#5B8CFF' };
  }
  return categoryList().find((c) => c.id === id)
    ?? state.categories.find((c) => c.id === id)
    ?? { id, name: `(${id || 'không rõ'})`, icon: '🏷️', colorHex: '#7A7A8C' };
};
const userOf = (uid) => state.users.find((u) => u.id === uid);
const userLabel = (uid) => {
  const u = userOf(uid);
  return u ? (u.name || u.email) : (state.authUsers.get(uid)?.email || uid);
};
const walletName = (id) => state.wallets.find((w) => w.id === id)?.name ?? '—';

// Danh sách người dùng = Users (Firestore) ∪ tài khoản Auth
function mergedUsers() {
  const map = new Map();
  state.users.forEach((u) => map.set(u.id, { uid: u.id, name: u.name, email: u.email, createdAt: u.createdAt }));
  state.authUsers.forEach((a) => {
    const cur = map.get(a.uid) ?? { uid: a.uid, name: '', email: a.email, createdAt: a.createdAt };
    map.set(a.uid, { ...cur, email: cur.email || a.email, disabled: a.disabled, lastSignInAt: a.lastSignInAt, inAuth: true });
  });
  return [...map.values()].map((u) => ({
    ...u,
    isAdmin: state.admins.has(u.uid),
    txCount: state.transactions.filter((t) => t.userId === u.uid).length,
    balance: state.wallets.filter((w) => w.userId === u.uid).reduce((s, w) => s + (Number(w.balance) || 0), 0),
  })).sort((a, b) => (toDate(b.createdAt) ?? 0) - (toDate(a.createdAt) ?? 0));
}

// ---------------------------------------------------------------- Tổng quan
function renderDashboard() {
  const now = new Date();
  const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
  const users = mergedUsers().filter((u) => !u.isAdmin);
  const active30 = [...state.authUsers.values()]
    .filter((u) => !state.admins.has(u.uid) && u.lastSignInAt && now - new Date(u.lastSignInAt) < 30 * 864e5).length;
  const newThisMonth = users.filter((u) => (toDate(u.createdAt) ?? 0) >= monthStart).length;
  const txs = state.transactions;
  const sum = (list, type) => list.filter((t) => t.type === type).reduce((s, t) => s + (Number(t.amount) || 0), 0);
  const monthTx = txs.filter((t) => (toDate(t.date) ?? 0) >= monthStart);

  // 6 tháng gần nhất
  const months = [];
  for (let i = 5; i >= 0; i -= 1) {
    const start = new Date(now.getFullYear(), now.getMonth() - i, 1);
    const end = new Date(now.getFullYear(), now.getMonth() - i + 1, 1);
    const list = txs.filter((t) => { const d = toDate(t.date); return d && d >= start && d < end; });
    months.push({ label: `T${start.getMonth() + 1}/${String(start.getFullYear()).slice(2)}`, income: sum(list, 'income'), expense: sum(list, 'expense') });
  }
  const max = Math.max(1, ...months.flatMap((m) => [m.income, m.expense]));

  // Top danh mục chi tháng này
  const byCat = new Map();
  monthTx.filter((t) => t.type === 'expense').forEach((t) => byCat.set(t.categoryId, (byCat.get(t.categoryId) || 0) + (Number(t.amount) || 0)));
  const top = [...byCat.entries()].sort((a, b) => b[1] - a[1]).slice(0, 6);
  const topMax = top[0]?.[1] || 1;

  const avgRating = state.ratings.length
    ? (state.ratings.reduce((s, r) => s + (Number(r.rating) || 0), 0) / state.ratings.length).toFixed(1) : '—';

  $('#content').innerHTML = `
    ${state.authError ? `<div class="card section red">Không lấy được danh sách tài khoản từ máy chủ: ${esc(state.authError)}</div>` : ''}
    <div class="grid stats">
      ${stat('Người dùng', users.length, `+${newThisMonth} trong tháng này`)}
      ${stat('Hoạt động 30 ngày', state.authUsers.size ? active30 : '—', 'đăng nhập gần đây')}
      ${stat('Giao dịch', txs.length, `${monthTx.length} trong tháng này`)}
      ${stat('Tổng thu tháng này', `<span class="green">${vnd(sum(monthTx, 'income'))}</span>`)}
      ${stat('Tổng chi tháng này', `<span class="red">${vnd(sum(monthTx, 'expense'))}</span>`)}
      ${stat('Đánh giá TB', avgRating === '—' ? '—' : `${avgRating} ★`, `${state.ratings.length} lượt đánh giá`)}
    </div>
    <div class="grid two section">
      <div class="card">
        <h3>Thu & chi toàn hệ thống · 6 tháng</h3>
        <div class="bars">
          ${months.map((m) => `
            <div class="bar-group" title="${esc(m.label)} · Thu ${vnd(m.income)} · Chi ${vnd(m.expense)}">
              <div class="bar-pair">
                <div class="bar income" style="height:${(m.income / max) * 100}%"></div>
                <div class="bar expense" style="height:${(m.expense / max) * 100}%"></div>
              </div>
              <div class="bar-label">${esc(m.label)}</div>
            </div>`).join('')}
        </div>
        <div class="legend"><span><i class="dot" style="background:var(--green)"></i>Thu</span><span><i class="dot" style="background:var(--red)"></i>Chi</span></div>
      </div>
      <div class="card">
        <h3>Top danh mục chi · tháng này</h3>
        <div class="rank">
          ${top.length ? top.map(([id, v]) => {
            const c = categoryOf(id);
            return `<div class="rank-row"><span>${esc(c.icon)} ${esc(c.name)}</span><span>${vnd(v)}</span>
              <div class="track"><div class="fill" style="width:${(v / topMax) * 100}%;background:${esc(c.colorHex)}"></div></div></div>`;
          }).join('') : '<div class="empty">Chưa có khoản chi nào trong tháng</div>'}
        </div>
      </div>
    </div>
    <div class="card section">
      <h3>Giao dịch mới nhất</h3>
      ${txTable(txs.slice(0, 8), false)}
    </div>`;
}

const stat = (label, value, hint = '') => `
  <div class="card stat"><div class="label">${esc(label)}</div><div class="value">${value}</div>
  ${hint ? `<div class="hint">${esc(hint)}</div>` : ''}</div>`;

// ---------------------------------------------------------------- Người dùng
const userFilter = { q: '', status: 'all' };

function renderUsers() {
  const q = userFilter.q.toLowerCase();
  const list = mergedUsers().filter((u) => (
    (!q || `${u.name} ${u.email}`.toLowerCase().includes(q))
    && (userFilter.status === 'all'
      || (userFilter.status === 'admin' && u.isAdmin)
      || (userFilter.status === 'active' && !u.isAdmin && !u.disabled)
      || (userFilter.status === 'disabled' && !!u.disabled))
  ));
  $('#content').innerHTML = `
    ${state.authError ? `<div class="card section red" style="margin-bottom:14px">Không lấy được trạng thái tài khoản: ${esc(state.authError)}. Chức năng khoá/xoá tạm thời không dùng được.</div>` : ''}
    <div class="card">
      <div class="toolbar">
        <input type="search" id="u-q" placeholder="Tìm theo tên hoặc email…" value="${esc(userFilter.q)}">
        <select id="u-status">
          <option value="all">Tất cả vai trò & trạng thái</option>
          <option value="active" ${userFilter.status === 'active' ? 'selected' : ''}>Người dùng hoạt động</option>
          <option value="disabled" ${userFilter.status === 'disabled' ? 'selected' : ''}>Đã khoá</option>
          <option value="admin" ${userFilter.status === 'admin' ? 'selected' : ''}>Admin</option>
        </select>
        <button class="btn" id="u-export">⬇ Xuất Excel</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr><th>Người dùng</th><th>Vai trò</th><th>Ngày đăng ký</th><th>Đăng nhập gần nhất</th>
          <th class="num">Giao dịch</th><th class="num">Tổng số dư</th><th>Trạng thái</th><th></th></tr></thead>
        <tbody>
          ${list.length ? list.map((u) => `
            <tr>
              <td><b>${esc(u.name || '(chưa đặt tên)')}</b><div class="muted small">${esc(u.email)}</div></td>
              <td>${u.isAdmin ? '<span class="badge transfer">Admin</span>' : '<span class="muted small">User</span>'}</td>
              <td>${fmtDate(u.createdAt)}</td>
              <td>${fmtDate(u.lastSignInAt, true)}</td>
              <td class="num">${u.txCount}</td>
              <td class="num">${vnd(u.balance)}</td>
              <td>${u.disabled ? '<span class="badge off">Đã khoá</span>' : '<span class="badge ok">Hoạt động</span>'}</td>
              <td><div class="actions">
                <button class="btn sm" data-view-user="${esc(u.uid)}">Xem</button>
                ${u.uid === auth.currentUser.uid ? '<span class="muted small">(bạn)</span>' : u.isAdmin ? '<span class="muted small">(admin)</span>' : `
                <button class="btn sm" data-toggle-user="${esc(u.uid)}" data-disabled="${u.disabled ? 1 : 0}" ${state.authError ? 'disabled' : ''}>${u.disabled ? 'Mở khoá' : 'Khoá'}</button>
                <button class="btn sm danger" data-delete-user="${esc(u.uid)}" ${state.authError ? 'disabled' : ''}>Xoá</button>`}
              </div></td>
            </tr>`).join('') : '<tr><td colspan="8" class="empty">Không có người dùng phù hợp</td></tr>'}
        </tbody>
      </table></div>
      <div class="pager"><span>${list.length} tài khoản</span></div>
    </div>`;

  $('#u-q').oninput = (e) => { userFilter.q = e.target.value; renderKeepFocus('#u-q', renderUsers); };
  $('#u-status').onchange = (e) => { userFilter.status = e.target.value; renderUsers(); };
  $('#u-export').onclick = () => downloadXlsx('nguoi-dung.xlsx', {
    sheetName: 'Nguoi dung',
    columns: [
      { header: 'UID', type: 'text', minWidth: 28 },
      { header: 'Tên', type: 'text', minWidth: 18 },
      { header: 'Email', type: 'text', minWidth: 24 },
      { header: 'Vai trò', type: 'badge', minWidth: 12 },
      { header: 'Ngày đăng ký', type: 'date', minWidth: 15 },
      { header: 'Đăng nhập gần nhất', type: 'datetime', minWidth: 20 },
      { header: 'Số giao dịch', type: 'number', minWidth: 15 },
      { header: 'Tổng số dư (VND)', type: 'number', minWidth: 18 },
      { header: 'Trạng thái', type: 'badge', minWidth: 14 },
    ],
    rows: list.map((u) => [
      u.uid, u.name || '', u.email || '', u.isAdmin ? 'Admin' : 'User',
      toDate(u.createdAt), toDate(u.lastSignInAt),
      u.txCount, Math.round(u.balance), u.disabled ? 'Đã khoá' : 'Hoạt động',
    ]),
  });
}

function showUser(uid) {
  const u = mergedUsers().find((x) => x.uid === uid);
  if (!u) return;
  const wallets = state.wallets.filter((w) => w.userId === uid);
  const budgets = state.budgets.filter((b) => b.userId === uid);
  const txs = state.transactions.filter((t) => t.userId === uid);
  openModal(`
    <h2>${esc(u.name || '(chưa đặt tên)')} <span class="muted small">${esc(u.email)}</span></h2>
    <div class="grid stats">
      ${stat('Số ví', wallets.length)}${stat('Tổng số dư', vnd(u.balance))}${stat('Giao dịch', txs.length)}
    </div>
    <div class="section"><h3>Ví</h3>
      <div class="table-wrap"><table><thead><tr><th>Tên ví</th><th>Loại</th><th class="num">Số dư</th></tr></thead><tbody>
      ${wallets.length ? wallets.map((w) => `<tr><td>${esc(w.icon || '')} ${esc(w.name)}</td><td>${esc(w.type)}</td><td class="num">${vnd(w.balance)}</td></tr>`).join('')
        : '<tr><td colspan="3" class="empty">Chưa có ví</td></tr>'}
      </tbody></table></div></div>
    <div class="section"><h3>Ngân sách</h3>
      <div class="table-wrap"><table><thead><tr><th>Danh mục</th><th class="num">Hạn mức</th><th class="num">Đã chi tháng này</th></tr></thead><tbody>
      ${budgets.length ? budgets.map((b) => { const c = categoryOf(b.categoryId); return `<tr><td>${esc(c.icon)} ${esc(c.name)}</td><td class="num">${vnd(b.limitAmount)}</td><td class="num">${vnd(spentThisMonth(uid, b.categoryId))}</td></tr>`; }).join('')
        : '<tr><td colspan="3" class="empty">Chưa có ngân sách</td></tr>'}
      </tbody></table></div></div>
    <div class="section"><h3>Giao dịch gần đây</h3>${txTable(txs.slice(0, 15), false, false)}</div>
    <div class="modal-actions"><button class="btn" data-close>Đóng</button></div>`);
}

// Giống BudgetScreen trong app: cộng các khoản chi của danh mục trong tháng hiện tại
function spentThisMonth(uid, categoryId) {
  const now = new Date();
  const start = new Date(now.getFullYear(), now.getMonth(), 1);
  return state.transactions
    .filter((t) => t.userId === uid && t.type === 'expense' && t.categoryId === categoryId && (toDate(t.date) ?? 0) >= start)
    .reduce((s, t) => s + (Number(t.amount) || 0), 0);
}

async function toggleUser(uid, disabled) {
  const label = userLabel(uid);
  const ok = await confirmBox(disabled ? 'Mở khoá tài khoản' : 'Khoá tài khoản',
    disabled ? `Cho phép <b>${esc(label)}</b> đăng nhập lại?`
      : `<b>${esc(label)}</b> sẽ bị đăng xuất và không đăng nhập được cho tới khi mở khoá.`,
    disabled ? 'Mở khoá' : 'Khoá');
  if (!ok) return;
  try {
    await adminApi({ action: disabled ? 'enable' : 'disable', uid });
    const a = state.authUsers.get(uid);
    if (a) a.disabled = !disabled;
    toast(disabled ? 'Đã mở khoá tài khoản' : 'Đã khoá tài khoản');
    await refreshLogs();
    renderUsers();
  } catch (e) { toast(e.message, true); }
}

async function deleteUser(uid) {
  const label = userLabel(uid);
  const ok = await confirmBox('Xoá tài khoản',
    `Xoá vĩnh viễn <b>${esc(label)}</b> cùng toàn bộ ví, giao dịch, ngân sách, mục tiêu, nhắc nhở và đánh giá. <b class="red">Không thể hoàn tác.</b>`, 'Xoá vĩnh viễn');
  if (!ok) return;
  try {
    await adminApi({ action: 'delete', uid });
    toast('Đã xoá tài khoản');
    await loadData();
    renderUsers();
  } catch (e) { toast(e.message, true); }
}

async function refreshLogs() {
  try {
    state.logs = (await readAll('AdminLogs')).sort((a, b) => (toDate(b.createdAt) ?? 0) - (toDate(a.createdAt) ?? 0));
  } catch { /* không quan trọng */ }
}

// ---------------------------------------------------------------- Giao dịch
const txFilter = { q: '', type: 'all', category: 'all', from: '', to: '', page: 0 };
const PAGE_SIZE = 50;

function filteredTx() {
  const q = txFilter.q.toLowerCase();
  const from = txFilter.from ? new Date(`${txFilter.from}T00:00:00`) : null;
  const to = txFilter.to ? new Date(`${txFilter.to}T23:59:59`) : null;
  return state.transactions.filter((t) => {
    const d = toDate(t.date);
    if (txFilter.type !== 'all' && t.type !== txFilter.type) return false;
    if (txFilter.category !== 'all') {
      if (txFilter.category === 'transfer') {
        if (t.type !== 'transfer' && t.categoryId !== 'transfer' && t.categoryId !== 'TRANSFER_SYSTEM') return false;
      } else if (t.categoryId !== txFilter.category) return false;
    }
    if (from && (!d || d < from)) return false;
    if (to && (!d || d > to)) return false;
    if (q && !`${t.note || ''} ${userLabel(t.userId)} ${categoryOf(t.categoryId).name}`.toLowerCase().includes(q)) return false;
    return true;
  });
}

function txTable(list, withActions = true, withUser = true) {
  if (!list.length) return '<div class="empty">Không có giao dịch</div>';
  return `<div class="table-wrap"><table>
    <thead><tr><th>Ngày</th>${withUser ? '<th>Người dùng</th>' : ''}<th>Loại</th><th>Danh mục</th><th>Ví</th><th>Ghi chú</th><th class="num">Số tiền</th>${withActions ? '<th></th>' : ''}</tr></thead>
    <tbody>${list.map((t) => {
      const c = categoryOf(t.categoryId);
      const sign = t.type === 'income' ? '+' : t.type === 'expense' ? '−' : '';
      const cls = t.type === 'income' ? 'green' : t.type === 'expense' ? 'red' : 'gold';
      const wallet = t.type === 'transfer' && t.toWalletId
        ? `${esc(walletName(t.walletId))} → ${esc(walletName(t.toWalletId))}`
        : esc(walletName(t.walletId));
      return `<tr>
        <td>${fmtDate(t.date)}</td>
        ${withUser ? `<td>${esc(userLabel(t.userId))}</td>` : ''}
        <td>${t.type === 'transfer' ? '<span class="badge transfer">Chuyển</span>' : esc(TYPE_LABEL[t.type] || t.type)}</td>
        <td>${esc(c.icon)} ${esc(c.name)}</td>
        <td>${wallet}</td>
        <td class="wrap">${esc(t.note || '')}</td>
        <td class="num ${cls}"><b>${sign}${vnd(t.amount)}</b></td>
        ${withActions ? `<td><div class="actions"><button class="btn sm danger" data-delete-tx="${esc(t.id)}">Xoá</button></div></td>` : ''}
      </tr>`;
    }).join('')}</tbody></table></div>`;
}

function renderTransactions() {
  const list = filteredTx();
  const pages = Math.max(1, Math.ceil(list.length / PAGE_SIZE));
  txFilter.page = Math.min(txFilter.page, pages - 1);
  const pageList = list.slice(txFilter.page * PAGE_SIZE, (txFilter.page + 1) * PAGE_SIZE);
  const total = (type) => list.filter((t) => t.type === type).reduce((s, t) => s + (Number(t.amount) || 0), 0);

  $('#content').innerHTML = `
    <div class="card">
      <div class="toolbar">
        <input type="search" id="t-q" placeholder="Tìm ghi chú, người dùng, danh mục…" value="${esc(txFilter.q)}">
        <select id="t-type">
          ${[['all', 'Tất cả loại'], ['income', 'Thu'], ['expense', 'Chi'], ['transfer', 'Chuyển khoản']]
            .map(([v, l]) => `<option value="${v}" ${txFilter.type === v ? 'selected' : ''}>${l}</option>`).join('')}
        </select>
        <select id="t-cat">
          <option value="all">Tất cả danh mục</option>
          ${categoryList().map((c) => `<option value="${esc(c.id)}" ${txFilter.category === c.id ? 'selected' : ''}>${esc(c.icon)} ${esc(c.name)}</option>`).join('')}
          <option value="transfer" ${txFilter.category === 'transfer' ? 'selected' : ''}>🔁 Chuyển khoản</option>
        </select>
        <input type="date" id="t-from" value="${esc(txFilter.from)}" title="Từ ngày">
        <input type="date" id="t-to" value="${esc(txFilter.to)}" title="Đến ngày">
        <button class="btn primary" id="t-export">⬇ Xuất báo cáo</button>
      </div>
      <div class="muted small" style="margin-bottom:10px">
        ${list.length} giao dịch · Thu <span class="green">${vnd(total('income'))}</span> · Chi <span class="red">${vnd(total('expense'))}</span>
      </div>
      ${txTable(pageList)}
      <div class="pager">
        <span>Trang ${txFilter.page + 1}/${pages}</span>
        <span><button class="btn sm" id="t-prev" ${txFilter.page === 0 ? 'disabled' : ''}>‹ Trước</button>
        <button class="btn sm" id="t-next" ${txFilter.page >= pages - 1 ? 'disabled' : ''}>Sau ›</button></span>
      </div>
    </div>`;

  const set = (key) => (e) => { txFilter[key] = e.target.value; txFilter.page = 0; renderTransactions(); };
  $('#t-q').oninput = (e) => { txFilter.q = e.target.value; txFilter.page = 0; renderKeepFocus('#t-q', renderTransactions); };
  $('#t-type').onchange = set('type');
  $('#t-cat').onchange = set('category');
  $('#t-from').onchange = set('from');
  $('#t-to').onchange = set('to');
  $('#t-prev').onclick = () => { txFilter.page -= 1; renderTransactions(); };
  $('#t-next').onclick = () => { txFilter.page += 1; renderTransactions(); };
  $('#t-export').onclick = () => openTxExportModal();
}

function localYmd(d = new Date()) {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function weekBounds(dateStr) {
  const base = dateStr ? new Date(`${dateStr}T00:00:00`) : new Date();
  const dayIdx = (base.getDay() + 6) % 7; // Thứ 2 = 0 .. Chủ nhật = 6
  const start = new Date(base.getFullYear(), base.getMonth(), base.getDate() - dayIdx);
  const end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 6, 23, 59, 59, 999);
  return { start, end };
}

function txByPeriod({ mode, day, weekDay, month, from, to, applyFilters }) {
  let start = null;
  let end = null;
  let suffix = 'tat-ca';

  if (mode === 'current') {
    start = txFilter.from ? new Date(`${txFilter.from}T00:00:00`) : null;
    end = txFilter.to ? new Date(`${txFilter.to}T23:59:59.999`) : null;
    suffix = 'bo-loc';
  } else if (mode === 'day' && day) {
    start = new Date(`${day}T00:00:00`);
    end = new Date(`${day}T23:59:59.999`);
    suffix = `ngay-${day}`;
  } else if (mode === 'week' && weekDay) {
    ({ start, end } = weekBounds(weekDay));
    suffix = `tuan-${localYmd(start)}`;
  } else if (mode === 'month' && month) {
    const [y, m] = month.split('-').map(Number);
    start = new Date(y, m - 1, 1);
    end = new Date(y, m, 0, 23, 59, 59, 999);
    suffix = `thang-${month}`;
  } else if (mode === 'range') {
    start = from ? new Date(`${from}T00:00:00`) : null;
    end = to ? new Date(`${to}T23:59:59.999`) : null;
    suffix = `${from || 'dau'}_den_${to || 'nay'}`;
  }

  const q = txFilter.q.toLowerCase();
  const rows = state.transactions.filter((t) => {
    const d = toDate(t.date);
    if (start && (!d || d < start)) return false;
    if (end && (!d || d > end)) return false;
    if (applyFilters) {
      if (txFilter.type !== 'all' && t.type !== txFilter.type) return false;
      if (txFilter.category !== 'all') {
        if (txFilter.category === 'transfer') {
          if (t.type !== 'transfer' && t.categoryId !== 'transfer' && t.categoryId !== 'TRANSFER_SYSTEM') return false;
        } else if (t.categoryId !== txFilter.category) return false;
      }
      if (q && !`${t.note || ''} ${userLabel(t.userId)} ${categoryOf(t.categoryId).name}`.toLowerCase().includes(q)) return false;
    }
    return true;
  });
  return { rows, start, end, suffix };
}

function openTxExportModal() {
  const today = localYmd();
  const curMonth = today.slice(0, 7);
  openModal(`
    <h2>Xuất báo cáo giao dịch</h2>
    <form class="form" id="tx-export-form">
      <label>Khoảng thời gian xuất
        <select id="ex-mode">
          <option value="day">Theo ngày</option>
          <option value="week">Theo tuần (Thứ 2 – Chủ nhật)</option>
          <option value="month" selected>Theo tháng</option>
          <option value="range">Khoảng ngày tuỳ chọn</option>
          <option value="current">Theo bộ lọc hiện tại trên bảng</option>
        </select>
      </label>

      <div id="ex-day-wrap" class="hidden">
        <label>Chọn ngày<input type="date" id="ex-day" value="${today}"></label>
      </div>
      <div id="ex-week-wrap" class="hidden">
        <label>Chọn một ngày bất kỳ trong tuần<input type="date" id="ex-week" value="${today}"></label>
        <div id="ex-week-hint" class="muted small" style="margin-top:4px"></div>
      </div>
      <div id="ex-month-wrap">
        <label>Chọn tháng<input type="month" id="ex-month" value="${curMonth}"></label>
      </div>
      <div id="ex-range-wrap" class="row hidden">
        <label>Từ ngày<input type="date" id="ex-from" value="${esc(txFilter.from || today)}"></label>
        <label>Đến ngày<input type="date" id="ex-to" value="${esc(txFilter.to || today)}"></label>
      </div>

      <label>Định dạng tệp
        <select id="ex-format">
          <option value="xlsx" selected>Excel (.xlsx) — Tiêu đề đậm màu, tự căn cột & có bộ lọc</option>
          <option value="csv">CSV (.csv) — Văn bản thuần</option>
        </select>
      </label>

      <label style="flex-direction:row;align-items:center;gap:8px;font-weight:400">
        <input type="checkbox" id="ex-apply-filter" checked style="width:auto">
        Áp dụng thêm bộ lọc loại / danh mục / từ khoá đang chọn
      </label>

      <div id="ex-summary" class="card" style="padding:12px;background:var(--panel)"></div>

      <div class="modal-actions">
        <button type="button" class="btn ghost" data-close>Huỷ</button>
        <button type="submit" class="btn primary" id="ex-submit">⬇ Tải xuống</button>
      </div>
    </form>`, true);

  const readOpts = () => ({
    mode: $('#ex-mode').value,
    day: $('#ex-day').value,
    weekDay: $('#ex-week').value,
    month: $('#ex-month').value,
    from: $('#ex-from').value,
    to: $('#ex-to').value,
    applyFilters: $('#ex-apply-filter').checked,
  });

  const syncUi = () => {
    const opts = readOpts();
    $('#ex-day-wrap').classList.toggle('hidden', opts.mode !== 'day');
    $('#ex-week-wrap').classList.toggle('hidden', opts.mode !== 'week');
    $('#ex-month-wrap').classList.toggle('hidden', opts.mode !== 'month');
    $('#ex-range-wrap').classList.toggle('hidden', opts.mode !== 'range');

    if (opts.mode === 'week') {
      const { start, end } = weekBounds(opts.weekDay);
      $('#ex-week-hint').textContent = `Tuần từ ${fmtDate(start)} đến ${fmtDate(end)}`;
    }

    const { rows } = txByPeriod(opts);
    const sumType = (type) => rows.filter((t) => t.type === type).reduce((s, t) => s + (Number(t.amount) || 0), 0);
    $('#ex-summary').innerHTML = `
      <b>${rows.length}</b> giao dịch sẽ được xuất ·
      Thu <span class="green">${vnd(sumType('income'))}</span> ·
      Chi <span class="red">${vnd(sumType('expense'))}</span>`;
    $('#ex-submit').disabled = rows.length === 0;
  };

  ['#ex-mode', '#ex-day', '#ex-week', '#ex-month', '#ex-from', '#ex-to', '#ex-apply-filter']
    .forEach((sel) => $(sel).addEventListener('change', syncUi));
  syncUi();

  $('#tx-export-form').onsubmit = (e) => {
    e.preventDefault();
    const opts = readOpts();
    const { rows, suffix } = txByPeriod(opts);
    if (!rows.length) {
      toast('Không có giao dịch nào trong kỳ đã chọn', true);
      return;
    }
    const format = $('#ex-format').value;
    if (format === 'xlsx') {
      downloadXlsx(`giao-dich-${suffix}.xlsx`, {
        sheetName: 'Giao dich',
        columns: [
          { header: 'Ngày', type: 'date', minWidth: 14 },
          { header: 'Người dùng', type: 'text', minWidth: 18 },
          { header: 'Email', type: 'text', minWidth: 24 },
          { header: 'Loại', type: 'badge', minWidth: 12 },
          { header: 'Danh mục', type: 'text', minWidth: 16 },
          { header: 'Ví', type: 'text', minWidth: 15 },
          { header: 'Ví nhận', type: 'text', minWidth: 15 },
          { header: 'Ghi chú', type: 'text', minWidth: 24 },
          { header: 'Số tiền (VND)', type: 'number', minWidth: 16 },
        ],
        rows: rows.map((t) => [
          toDate(t.date),
          userLabel(t.userId),
          userOf(t.userId)?.email || '',
          TYPE_LABEL[t.type] || t.type,
          categoryOf(t.categoryId).name,
          walletName(t.walletId),
          t.toWalletId ? walletName(t.toWalletId) : '',
          t.note || '',
          Number(t.amount) || 0,
        ]),
      });
    } else {
      downloadCsv(`giao-dich-${suffix}.csv`, [
        ['Ngày', 'Người dùng', 'Email', 'Loại', 'Danh mục', 'Ví', 'Ví nhận', 'Ghi chú', 'Số tiền'],
        ...rows.map((t) => [
          fmtDate(t.date), userLabel(t.userId), userOf(t.userId)?.email || '',
          TYPE_LABEL[t.type] || t.type, categoryOf(t.categoryId).name,
          walletName(t.walletId), t.toWalletId ? walletName(t.toWalletId) : '', t.note || '', t.amount,
        ]),
      ]);
    }
    closeModal();
    toast(`Đã xuất ${rows.length} giao dịch`);
  };
}

// Xoá giao dịch và hoàn lại số dư ví
async function deleteTransaction(id) {
  const t = state.transactions.find((x) => x.id === id);
  if (!t) return;
  const ok = await confirmBox('Xoá giao dịch',
    `Xoá giao dịch <b>${vnd(t.amount)}</b> (${esc(categoryOf(t.categoryId).name)}) của <b>${esc(userLabel(t.userId))}</b>? Số dư ví sẽ được hoàn lại.`, 'Xoá');
  if (!ok) return;
  const amount = Number(t.amount) || 0;
  const deltas = new Map();
  const add = (wid, v) => { if (wid) deltas.set(wid, (deltas.get(wid) || 0) + v); };
  if (t.type === 'income') add(t.walletId, -amount);
  else if (t.type === 'expense') add(t.walletId, amount);
  else if (t.type === 'transfer') { add(t.walletId, amount); add(t.toWalletId, -amount); }
  try {
    await runTransaction(db, async (tx) => {
      const refs = [...deltas.keys()].map((wid) => doc(db, 'Wallets', wid));
      const snaps = await Promise.all(refs.map((r) => tx.get(r)));
      snaps.forEach((s, i) => {
        if (s.exists()) tx.update(refs[i], { balance: (Number(s.data().balance) || 0) + deltas.get(refs[i].id) });
      });
      tx.delete(doc(db, 'Transactions', id));
    });
    deltas.forEach((v, wid) => { const w = state.wallets.find((x) => x.id === wid); if (w) w.balance = (Number(w.balance) || 0) + v; });
    state.transactions = state.transactions.filter((x) => x.id !== id);
    await log('delete_transaction', t.userId, `${vnd(amount)} · ${categoryOf(t.categoryId).name}`);
    toast('Đã xoá giao dịch');
    renderTransactions();
  } catch (e) { toast(`Không xoá được: ${e.message}`, true); }
}

async function log(action, targetUid, detail) {
  try {
    const entry = { adminUid: auth.currentUser.uid, adminEmail: auth.currentUser.email || '', action, targetUid: targetUid || '', detail, createdAt: new Date().toISOString() };
    await addDoc(collection(db, 'AdminLogs'), entry);
    state.logs.unshift(entry);
  } catch { /* nhật ký lỗi không chặn thao tác chính */ }
}

// ---------------------------------------------------------------- Danh mục
function renderCategories() {
  const globals = globalCategories();
  const usingDefaults = !globals.length;
  const usage = (id) => state.transactions.filter((t) => t.categoryId === id).length;
  const group = (type) => categoryList().filter((c) => c.type === type);
  const cards = (list) => list.map((c) => `
    <div class="cat">
      <div class="cat-icon" style="background:${esc(c.colorHex)}22">${esc(c.icon)}</div>
      <div class="cat-body"><div class="cat-name">${esc(c.name)}</div><div class="muted small">${usage(c.id)} giao dịch</div></div>
      ${usingDefaults ? '' : `<button class="btn sm" data-edit-cat="${esc(c.id)}">Sửa</button>
      <button class="btn sm danger" data-delete-cat="${esc(c.id)}">Xoá</button>`}
    </div>`).join('') || '<div class="empty">Chưa có</div>';

  $('#content').innerHTML = `
    ${usingDefaults ? `<div class="card" style="margin-bottom:16px">
      <b>App đang dùng danh mục mặc định viết sẵn trong code.</b>
      <p class="muted">Bấm nút bên dưới để đưa ${DEFAULT_CATEGORIES.length} danh mục này lên Firestore. Sau đó bạn thêm, sửa, xoá được, và app sẽ tự cập nhật ở lần mở tiếp theo.</p>
      <button class="btn primary" id="seed-cats">Nạp danh mục mặc định lên Firestore</button>
    </div>` : `<div class="toolbar"><button class="btn primary" id="add-cat">+ Thêm danh mục</button>
      <span class="muted small">Thay đổi có hiệu lực trên app ở lần mở app tiếp theo.</span></div>`}
    <div class="card"><h3>Chi tiêu (${group('expense').length})</h3><div class="cat-grid">${cards(group('expense'))}</div></div>
    <div class="card section"><h3>Thu nhập (${group('income').length})</h3><div class="cat-grid">${cards(group('income'))}</div></div>`;

  if (usingDefaults) $('#seed-cats').onclick = seedCategories;
  else $('#add-cat').onclick = () => editCategory(null);
}

async function seedCategories() {
  try {
    const batch = writeBatch(db);
    const seeded = DEFAULT_CATEGORIES.map((c) => ({ ...c, isGlobal: true }));
    seeded.forEach((c) => batch.set(doc(db, 'Categories', c.id), c));
    await batch.commit();
    state.categories = [...state.categories.filter((c) => !isGlobalCategory(c)), ...seeded];
    await log('seed_categories', '', `${seeded.length} danh mục`);
    toast('Đã nạp danh mục mặc định');
    renderCategories();
  } catch (e) { toast(`Không nạp được: ${e.message}`, true); }
}

function editCategory(id) {
  const globals = globalCategories();
  const c = id ? globals.find((x) => x.id === id) : { name: '', icon: '🏷️', colorHex: '#D4A843', type: 'expense' };
  if (!c) return;
  openModal(`
    <h2>${id ? 'Sửa danh mục' : 'Thêm danh mục'}</h2>
    <form class="form" id="cat-form">
      <label>Tên danh mục<input id="c-name" required maxlength="40" value="${esc(c.name)}"></label>
      <div class="row">
        <label>Biểu tượng (emoji)<input id="c-icon" required maxlength="8" value="${esc(c.icon)}"></label>
        <label>Màu<input id="c-color" type="color" value="${esc(/^#[0-9a-f]{6}$/i.test(c.colorHex) ? c.colorHex : '#D4A843')}"></label>
      </div>
      <label>Loại<select id="c-type" ${id ? 'disabled' : ''}>
        <option value="expense" ${c.type === 'expense' ? 'selected' : ''}>Chi tiêu</option>
        <option value="income" ${c.type === 'income' ? 'selected' : ''}>Thu nhập</option>
      </select></label>
      ${id ? '<p class="muted small">Không đổi loại của danh mục đã có, để không làm sai các giao dịch cũ.</p>' : ''}
      <div class="modal-actions"><button type="button" class="btn ghost" data-close>Huỷ</button><button class="btn primary" type="submit">Lưu</button></div>
    </form>`, true);

  $('#cat-form').onsubmit = async (e) => {
    e.preventDefault();
    const name = $('#c-name').value.trim();
    if (!name) return;
    const newId = id || String(Math.max(20, ...globals.map((x) => Number(x.id) || 0)) + 1);
    const data = { id: newId, name, icon: $('#c-icon').value.trim() || '🏷️', colorHex: $('#c-color').value.toUpperCase(), type: id ? c.type : $('#c-type').value, isGlobal: true };
    try {
      await setDoc(doc(db, 'Categories', newId), data);
      if (id) Object.assign(c, data); else state.categories.push(data);
      await log(id ? 'update_category' : 'create_category', '', `${data.icon} ${data.name}`);
      closeModal();
      toast('Đã lưu danh mục');
      renderCategories();
    } catch (err) { toast(`Không lưu được: ${err.message}`, true); }
  };
}

async function deleteCategory(id) {
  const c = globalCategories().find((x) => x.id === id);
  if (!c) return;
  const used = state.transactions.filter((t) => t.categoryId === id).length;
  const ok = await confirmBox('Xoá danh mục',
    `Xoá <b>${esc(c.icon)} ${esc(c.name)}</b>?${used ? ` <b class="red">${used} giao dịch</b> đang dùng danh mục này sẽ hiển thị là danh mục không rõ.` : ''}`, 'Xoá');
  if (!ok) return;
  try {
    await deleteDoc(doc(db, 'Categories', id));
    state.categories = state.categories.filter((x) => !(x.id === id && isGlobalCategory(x)));
    await log('delete_category', '', `${c.icon} ${c.name}`);
    toast('Đã xoá danh mục');
    renderCategories();
  } catch (e) { toast(`Không xoá được: ${e.message}`, true); }
}

// ---------------------------------------------------------------- Đánh giá
function renderRatings() {
  const list = [...state.ratings].sort((a, b) => (toDate(b.createdAt) ?? 0) - (toDate(a.createdAt) ?? 0));
  const avg = list.length ? list.reduce((s, r) => s + (Number(r.rating) || 0), 0) / list.length : 0;
  const dist = [5, 4, 3, 2, 1].map((n) => [n, list.filter((r) => Number(r.rating) === n).length]);
  $('#content').innerHTML = `
    <div class="grid two">
      <div class="card"><h3>Đánh giá từ người dùng</h3>
        ${list.length ? `<div class="table-wrap"><table><thead><tr><th>Ngày</th><th>Người dùng</th><th>Số sao</th><th>Góp ý</th></tr></thead><tbody>
          ${list.map((r) => `<tr><td>${fmtDate(r.createdAt)}</td><td>${esc(userLabel(r.userId) || r.email)}</td>
            <td class="stars">${'★'.repeat(Number(r.rating) || 0)}<span class="muted">${'★'.repeat(5 - (Number(r.rating) || 0))}</span></td>
            <td class="wrap">${esc(r.feedback || '')}</td></tr>`).join('')}
        </tbody></table></div>` : '<div class="empty">Chưa có đánh giá. Người dùng gửi từ Cài đặt → Đánh giá ứng dụng.</div>'}
      </div>
      <div class="card"><h3>Tổng hợp</h3>
        <div class="stat"><div class="value gold">${list.length ? avg.toFixed(1) : '—'} ★</div><div class="hint">${list.length} lượt đánh giá</div></div>
        <div class="rank section">${dist.map(([n, v]) => `<div class="rank-row"><span>${n} ★</span><span>${v}</span>
          <div class="track"><div class="fill" style="width:${list.length ? (v / list.length) * 100 : 0}%"></div></div></div>`).join('')}</div>
      </div>
    </div>`;
}

// ---------------------------------------------------------------- Nhật ký
const LOG_LABEL = {
  disable: 'Khoá tài khoản', enable: 'Mở khoá tài khoản', delete: 'Xoá tài khoản', delete_transaction: 'Xoá giao dịch',
  create_category: 'Thêm danh mục', update_category: 'Sửa danh mục', delete_category: 'Xoá danh mục', seed_categories: 'Nạp danh mục mặc định',
};
function renderLogs() {
  $('#content').innerHTML = `<div class="card">
    ${state.logs.length ? `<div class="table-wrap"><table><thead><tr><th>Thời gian</th><th>Admin</th><th>Hành động</th><th>Đối tượng</th><th>Chi tiết</th></tr></thead><tbody>
      ${state.logs.map((l) => `<tr><td>${fmtDate(l.createdAt, true)}</td><td>${esc(l.adminEmail)}</td>
        <td>${esc(LOG_LABEL[l.action] || l.action)}</td><td>${l.targetUid ? esc(userLabel(l.targetUid)) : '—'}</td>
        <td class="wrap">${esc(l.detail || '')}</td></tr>`).join('')}
    </tbody></table></div>` : '<div class="empty">Chưa có thao tác nào</div>'}
  </div>`;
}

// ---------------------------------------------------------------- điều hướng
const VIEWS = {
  dashboard: ['Tổng quan', renderDashboard], users: ['Người dùng', renderUsers], transactions: ['Giao dịch', renderTransactions],
  categories: ['Danh mục', renderCategories], ratings: ['Đánh giá ứng dụng', renderRatings], logs: ['Nhật ký quản trị', renderLogs],
};
function currentView() {
  const v = location.hash.slice(1);
  return VIEWS[v] ? v : 'dashboard';
}
function render() {
  const v = currentView();
  $('#view-title').textContent = VIEWS[v][0];
  document.querySelectorAll('#nav a').forEach((a) => a.classList.toggle('active', a.dataset.view === v));
  VIEWS[v][1]();
}
// Vẽ lại mà không mất con trỏ trong ô tìm kiếm
function renderKeepFocus(sel, fn) {
  const pos = $(sel)?.selectionStart;
  fn();
  const el = $(sel);
  if (el) { el.focus(); if (pos != null) el.setSelectionRange(pos, pos); }
}
window.addEventListener('hashchange', render);

$('#content').addEventListener('click', (e) => {
  const b = e.target.closest('button');
  if (!b) return;
  if (b.dataset.viewUser) showUser(b.dataset.viewUser);
  else if (b.dataset.toggleUser) toggleUser(b.dataset.toggleUser, b.dataset.disabled === '1');
  else if (b.dataset.deleteUser) deleteUser(b.dataset.deleteUser);
  else if (b.dataset.deleteTx) deleteTransaction(b.dataset.deleteTx);
  else if (b.dataset.editCat) editCategory(b.dataset.editCat);
  else if (b.dataset.deleteCat) deleteCategory(b.dataset.deleteCat);
});
$('#reload-btn').onclick = async () => { await loadData(); render(); };
$('#logout-btn').onclick = () => {
  history.replaceState(null, '', `${location.pathname}#dashboard`);
  return signOut(auth);
};

// ---------------------------------------------------------------- đăng nhập
let forceDashboardAfterLogin = false;
const LOGIN_ERRORS = {
  'auth/invalid-credential': 'Email hoặc mật khẩu không đúng',
  'auth/invalid-email': 'Email không hợp lệ',
  'auth/user-disabled': 'Tài khoản đã bị khoá',
  'auth/too-many-requests': 'Thử sai quá nhiều lần, vui lòng đợi rồi thử lại',
  'auth/network-request-failed': 'Không có kết nối mạng',
};
$('#login-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  $('#login-error').textContent = '';
  $('#login-btn').disabled = true;
  forceDashboardAfterLogin = true;
  try {
    await signInWithEmailAndPassword(auth, $('#login-email').value.trim(), $('#login-password').value);
  } catch (err) {
    forceDashboardAfterLogin = false;
    $('#login-error').textContent = LOGIN_ERRORS[err.code] || err.message;
  } finally {
    $('#login-btn').disabled = false;
  }
});

onAuthStateChanged(auth, async (user) => {
  if (!user) {
    $('#app-view').classList.add('hidden');
    $('#login-view').classList.remove('hidden');
    return;
  }
  let isAdmin = false;
  try { isAdmin = (await getDoc(doc(db, 'Admins', user.uid))).exists(); } catch { /* không có quyền đọc */ }
  if (!isAdmin) {
    forceDashboardAfterLogin = false;
    await signOut(auth);
    $('#login-error').textContent = 'Tài khoản này không có quyền quản trị';
    return;
  }
  if (forceDashboardAfterLogin || !VIEWS[location.hash.slice(1)]) {
    forceDashboardAfterLogin = false;
    history.replaceState(null, '', `${location.pathname}#dashboard`);
  }
  $('#admin-email').textContent = user.email;
  $('#login-view').classList.add('hidden');
  $('#app-view').classList.remove('hidden');
  await loadData();
  render();
});
