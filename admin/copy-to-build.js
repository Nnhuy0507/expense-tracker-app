const fs = require('node:fs');
const path = require('node:path');

const webDir = path.resolve('build/web');
const adminSrc = path.resolve('admin');
const adminDest = path.join(webDir, 'admin');

if (!fs.existsSync(webDir)) {
  console.error('Chưa có thư mục build/web. Hãy chạy flutter build web trước.');
  process.exit(1);
}

fs.mkdirSync(adminDest, { recursive: true });
for (const file of ['index.html', 'admin.css', 'admin.js', 'xlsx.js']) {
  fs.copyFileSync(path.join(adminSrc, file), path.join(adminDest, file));
}
console.log('Đã copy admin/ -> build/web/admin/');
