const vm = require('vm'), fs = require('fs'), path = require('path');
const [dir, klasor] = process.argv.slice(2);
const p = n => String(n).padStart(2, '0');
const ctx = { console, JSON, Math, Date, String, Number, Object, Array, RegExp, Error, isNaN,
  Utilities: { formatDate: (d) => `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}` },
  PropertiesService: { getScriptProperties: () => ({ getProperties: () => ({}), getProperty: () => null }) },
  ScriptApp: {}, CacheService: {}, LockService: {}, MimeType: {}, DriveApp: {}, SpreadsheetApp: {}, Logger: { log() {} }, Session: {}, ContentService: {}, MailApp: {} };
ctx.globalThis = ctx; vm.createContext(ctx);
for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.gs')).sort()) vm.runInContext(fs.readFileSync(path.join(dir, f), 'utf8'), ctx, { filename: f });
const ham = JSON.parse(fs.readFileSync(path.join(klasor, 'dokum.json'), 'utf8'));
const kitaplar = {};
for (const [ad, sayfalar] of Object.entries(ham)) kitaplar[ad] = sayfalar.map(s => ({ ad: s.ad, rows: s.rows.map(r => r.map(c => c && c.$d ? new Date(+c.$d.slice(0, 4), +c.$d.slice(5, 7) - 1, +c.$d.slice(8, 10)) : c)) }));
const bugun = ctx.saBugun_();
const h = ctx.saHastalikUret_(kitaplar, bugun), u = ctx.saUremeUret_(kitaplar, bugun);
const py = { h: JSON.parse(fs.readFileSync(path.join(klasor, 'h.json'))), u: JSON.parse(fs.readFileSync(path.join(klasor, 'u.json'))) };
let hata = 0;
function es(a, b, yol) {
  if (typeof a === 'number' && typeof b === 'number') { if (Math.abs(a - b) > 1e-9) { console.log('FARK', yol, a, b); hata++; } return; }
  if (Array.isArray(a) && Array.isArray(b)) { if (a.length !== b.length) { console.log('UZUNLUK', yol, a.length, b.length); hata++; } for (let i = 0; i < Math.min(a.length, b.length) && hata < 15; i++) es(a[i], b[i], yol + '[' + i + ']'); return; }
  if (a && b && typeof a === 'object') { const k = new Set([...Object.keys(a), ...Object.keys(b)]); for (const x of k) es(a[x], b[x], yol + '.' + x); return; }
  if (a !== b) { console.log('FARK', yol, JSON.stringify(a), JSON.stringify(b)); hata++; }
}
delete h.kaynak; delete py.h.kaynak; es(h, py.h, 'hastalik'); es(u, py.u, 'ureme');
console.log(hata ? 'HATA: ' + hata : 'AYNI', '· vaka', h.kayit.reduce((t, r) => t + r[6], 0), '· satır', h.kayit.length, h.gunluk.length,
  '· doğum', u.dogum.length, 'toh', u.tohumlama.length, 'geb', u.gebelikMuayene.length, 'senk', u.senk.length, 'satış', u.satis.length, 'süt', u.sut.length, 'sürü', u.suru.length);
process.exitCode = hata ? 1 : 0;
