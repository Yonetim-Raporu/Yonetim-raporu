/**
 * Rasyon ve yem tüketimi dosyaları menüsü (şablonlar ve her ay kopyalanan dosyalar; çiftlik başına aynı kod).
 * - Rapor hazırla: aylık (bu dosya) ya da yıllık (çiftlik klasöründeki o çiftliğin o yıla ait aylık dosyaları) raporu açılır pencerede.
 * - Yeni ay dosyasını oluştur: şablon (ya da bu ayın dosyası) kopyalanır, doğru adla çiftlik klasöründeki ay klasörüne ("01 OCAK" …) konur.
 * Klasör düzeni: çiftlik klasöründe şablonlar, ay klasörlerinde aylık dosyalar; dosyalar tek klasörde duruyorsa o klasör kullanılır.
 * Dosyalar yalnızca okunur; kopya dışında hiçbir dosyaya yazılmaz, dışarıya veri gönderilmez.
 * GRUPLAR VE KÜPELER sayfası (küpe numaraları) okunmaz.
 */
var RM_AY_ = ['OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN', 'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK'];
var RM_YARDIMCI_ = ['Açıklama', 'HAMMADDE LİSTESİ', 'GRUP ÖZETİ', 'Listeler'];

function onOpen() {
  var b = rmBilgi_(SpreadsheetApp.getActiveSpreadsheet().getName());
  if (!b) return;
  var m = SpreadsheetApp.getUi().createMenu(b.tur === 'RASYON' ? 'Rasyon İşlemleri' : 'Yem Tüketimi İşlemleri');
  if (b.tur === 'RASYON') m.addItem('Rasyon gir', 'rmFormRasyonAc').addItem('Hammadde bilgisi gir', 'rmFormHammaddeAc').addItem('Vardiya düzeni', 'rmFormVardiyaAc');
  else m.addItem('Tüketim gir', 'rmFormTuketimAc').addItem('Sayım gir', 'rmFormSayimAc');
  m.addSeparator().addItem('Rapor hazırla', 'rmRaporAc').addItem('Yeni ay dosyasını oluştur', 'rmYeniAyAc').addToUi();
}

/** Dosya adından çiftlik, tür, ay (0–11, şablonda -1) ve yıl. */
function rmBilgi_(ad) {
  var a = String(ad).toLocaleUpperCase('tr-TR').replace(/\s+/g, ' ').trim();
  var tur = /YEM TÜKETİM/.test(a) ? 'YEM TÜKETİMİ' : /RASYON/.test(a) ? 'RASYON' : '';
  if (!tur) return null;
  var y = (a.match(/(20\d\d)/) || [])[1], m = new RegExp('^(.+?) (' + RM_AY_.join('|') + ') AYI ').exec(a), s = /^(.+?) (RASYON|YEM TÜKETİMİ) ŞABLONU/.exec(a);
  return { tur: tur, yil: y ? +y : new Date().getFullYear(), ay: m ? RM_AY_.indexOf(m[2]) : -1, cf: (m ? m[1] : s ? s[1] : a.split(' ')[0]).trim(), sablon: !m };
}

/** Çiftlik klasörü: dosya bir ay klasöründeyse ("01 OCAK" …) onun üstü, değilse bulunduğu klasör. */
function rmKlasor_() {
  var it = DriveApp.getFileById(SpreadsheetApp.getActiveSpreadsheet().getId()).getParents();
  if (!it.hasNext()) throw new Error('Dosyanın klasörü bulunamadı.');
  var k = it.next();
  if (rmAyKlasoruMu_(k.getName())) { var u = k.getParents(); if (u.hasNext()) return u.next(); }
  return k;
}
function rmAyKlasorAdi_(ay) { return ('0' + (ay + 1)).slice(-2) + ' ' + RM_AY_[ay]; }
function rmAyKlasoruMu_(ad) {
  var m = /^(\d\d) (.+)$/.exec(String(ad).toLocaleUpperCase('tr-TR').replace(/\s+/g, ' ').trim());
  return !!m && RM_AY_.indexOf(m[2]) === +m[1] - 1;
}
/** Çiftlik klasöründeki ve ay klasörlerindeki dosyalar. */
function rmDosyalar_(kl) {
  var L = [], it = kl.getFiles(), kt = kl.getFolders();
  while (it.hasNext()) L.push(it.next());
  while (kt.hasNext()) {
    var k = kt.next(); if (!rmAyKlasoruMu_(k.getName())) continue;
    var fi = k.getFiles(); while (fi.hasNext()) L.push(fi.next());
  }
  return L;
}
/** Ayın klasörü; yoksa açılır. */
function rmAyKlasoru_(kl, ay) {
  var it = kl.getFoldersByName(rmAyKlasorAdi_(ay));
  return it.hasNext() ? it.next() : kl.createFolder(rmAyKlasorAdi_(ay));
}

/** Klasördeki aynı çiftlik + türün aylık dosyaları: [{ay, dosya}] (ay sırasıyla). */
function rmAylikDosyalar_(b, yil) {
  var L = [];
  rmDosyalar_(rmKlasor_()).forEach(function (f) {
    var x = rmBilgi_(f.getName());
    if (!x || x.sablon || x.tur !== b.tur || x.cf !== b.cf || x.yil !== yil || f.isTrashed()) return;
    if (f.getMimeType() !== MimeType.GOOGLE_SHEETS) return;
    L.push({ ay: x.ay, f: f });
  });
  return L.sort(function (a, c) { return a.ay - c.ay; });
}

/* ---------- Yeni ay dosyası ---------- */
function rmYeniAyAc() {
  var b = rmBilgi_(SpreadsheetApp.getActiveSpreadsheet().getName());
  var sonraki = b.ay < 0 ? new Date().getMonth() : b.ay + 1, yil = b.yil;
  if (sonraki > 11) { sonraki = 0; yil++; }
  var veri = JSON.stringify({ ay: RM_AY_, s: sonraki, y: yil, kaynak: !b.sablon });
  var html = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold;font-size:12px}select,input{width:100%;padding:5px;box-sizing:border-box}' +
    'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}.n{color:#555;font-size:12px;margin-top:6px}</style>' +
    '<label>Ay</label><select id="ay"></select><label>Yıl</label><input id="yil" type="number">' +
    '<label style="font-weight:normal" id="kk"><input type="checkbox" id="kaynak" style="width:auto"> Bu ayın dosyasından kopyala (miktarlar, fiyatlar ve hayvan sayıları dahil)</label>' +
    '<div class="n">İşaretlenmezse boş şablon kopyalanır. Dosya çiftlik klasöründeki ay klasörüne (ör. 01 OCAK) "' + b.cf + ' &lt;AY&gt; AYI ' + b.tur + ' &lt;YIL&gt;" adıyla konur; ay klasörü yoksa açılır.</div>' +
    '<button id="btn" onclick="olustur()">Oluştur</button><div id="sonuc" class="n"></div>' +
    '<script>var V=' + veri + ';var s=document.getElementById("ay");V.ay.forEach(function(a,i){var o=document.createElement("option");o.value=i;o.textContent=a;s.appendChild(o);});' +
    's.value=V.s;document.getElementById("yil").value=V.y;if(!V.kaynak)document.getElementById("kk").style.display="none";' +
    'function olustur(){var b=document.getElementById("btn"),r=document.getElementById("sonuc");b.disabled=true;r.textContent="Oluşturuluyor…";' +
    'google.script.run.withSuccessHandler(function(m){r.innerHTML=m;}).withFailureHandler(function(e){b.disabled=false;r.style.color="#b00020";r.textContent=e.message;})' +
    '.rmYeniAy(+s.value,+document.getElementById("yil").value,document.getElementById("kaynak").checked);}</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(460).setHeight(330), 'Yeni ay dosyasını oluştur');
}

function rmYeniAy(ay, yil, buDosyadan) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), b = rmBilgi_(ss.getName()), kl = rmKlasor_(), D = rmDosyalar_(kl);
  var ad = b.cf + ' ' + RM_AY_[ay] + ' AYI ' + b.tur + ' ' + yil;
  if (D.some(function (f) { return f.getName() === ad && !f.isTrashed(); })) throw new Error('"' + ad + '" çiftlik klasöründe zaten var.');
  var kaynak;
  if (buDosyadan && !b.sablon) kaynak = DriveApp.getFileById(ss.getId());
  else {
    D.some(function (f) { var x = rmBilgi_(f.getName()); if (x && x.sablon && x.tur === b.tur && x.cf === b.cf && x.yil === yil && !f.isTrashed()) { kaynak = f; return true; } return false; });
    if (!kaynak) throw new Error(b.cf + ' ' + b.tur + ' ŞABLONU ' + yil + ' çiftlik klasöründe bulunamadı.');
  }
  var hedef = rmAyKlasoru_(kl, ay), yeni = kaynak.makeCopy(ad, hedef), ys = SpreadsheetApp.openById(yeni.getId());
  [RM_GECMIS_, RM_FGECMIS_].forEach(function (n) { var gs = ys.getSheetByName(n); if (gs) ys.deleteSheet(gs); });
  var rt = ys.getSheetByName('RASYON TÜKETİM');
  if (rt) rt.getRange('B1').setValue(new Date(yil, ay, 1));
  return 'Oluşturuldu (' + rmAyKlasorAdi_(ay) + ' klasörü): <a href="' + ys.getUrl() + '" target="_blank">' + ad + '</a>';
}

/* ---------- Rapor ---------- */
function rmRaporAc() {
  var b = rmBilgi_(SpreadsheetApp.getActiveSpreadsheet().getName());
  var veri = JSON.stringify({ y: b.yil, ay: b.ay, sablon: b.sablon, ad: RM_AY_ });
  var html = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold;font-size:12px}select,input{width:100%;padding:5px;box-sizing:border-box}' +
    'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}.n{color:#555;font-size:12px;margin-top:6px}</style>' +
    '<label>Rapor türü</label><select id="tur"><option value="ay">Aylık (bu dosya)</option><option value="yil">Yıllık (çiftlik klasöründeki aylık dosyalar)</option></select>' +
    '<label>Yıl</label><input id="yil" type="number">' +
    '<div class="n">Yıllık raporda çiftlik klasöründeki (ay klasörleri dahil) aynı çiftliğin seçilen yıla ait aylık dosyaları ay ay okunur. Rapor ayrı pencerede açılır; dosyada sekme oluşturmaz.</div>' +
    '<button id="btn" onclick="h()">Hazırla</button><div id="sonuc" class="n"></div>' +
    '<script>var V=' + veri + ';document.getElementById("yil").value=V.y;if(V.sablon)document.getElementById("tur").value="yil";' +
    'function h(){var b=document.getElementById("btn"),r=document.getElementById("sonuc");b.disabled=true;r.textContent="Rapor hazırlanıyor…";' +
    'google.script.run.withSuccessHandler(function(m){r.textContent=m;}).withFailureHandler(function(e){b.disabled=false;r.style.color="#b00020";r.textContent=e.message;})' +
    '.rmRapor(document.getElementById("tur").value,+document.getElementById("yil").value);}</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(460).setHeight(300), 'Rapor hazırla');
}

function rmRapor(tur, yil) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), b = rmBilgi_(ss.getName()), R = rmYazici_();
  if (tur === 'ay') {
    if (b.sablon) throw new Error('Şablonda aylık rapor alınmaz; aylık dosyada çalıştırın ya da Yıllık seçin.');
    var gun = new Date(b.yil, b.ay + 1, 0).getDate();
    R.baslik(b.cf + ' – ' + RM_AY_[b.ay] + ' ' + b.yil + ' ' + b.tur + ' RAPORU');
    R.not('Gün sayısı: ' + gun + ' · Hazırlanma: ' + Utilities.formatDate(new Date(), ss.getSpreadsheetTimeZone(), 'dd.MM.yyyy HH:mm'));
    if (b.tur === 'RASYON') rmRasyonAylik_(R, rmRasyonHesap_(ss, b.yil, b.ay)); else rmYemAylik_(R, rmYemOku_(ss));
  } else {
    var L = rmAylikDosyalar_(b, yil);
    R.baslik(b.cf + ' – ' + yil + ' ' + b.tur + ' YILLIK RAPORU');
    R.not('Okunan aylık dosyalar: ' + (L.length ? L.map(function (x) { return RM_AY_[x.ay]; }).join(', ') : 'yok') + ' · Hazırlanma: ' + Utilities.formatDate(new Date(), ss.getSpreadsheetTimeZone(), 'dd.MM.yyyy HH:mm'));
    if (!L.length) R.not('Bu klasörde ' + yil + ' yılına ait aylık dosya bulunamadı.');
    else if (b.tur === 'RASYON') rmRasyonYillik_(R, L, yil); else rmYemYillik_(R, L);
  }
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(R.html()).setWidth(1100).setHeight(720), b.tur === 'RASYON' ? 'Rasyon raporu' : 'Yem tüketimi raporu');
  return 'Rapor hazırlandı.';
}

function rmSayi_(x) { if (typeof x === 'number') return x; var n = Number(String(x).replace(/\./g, '').replace(',', '.')); return isNaN(n) ? 0 : n; }
function rmMetin_(x) { return String(x === null || x === undefined ? '' : x).trim(); }
function rmYuv_(x, h) { var k = Math.pow(10, h || 0); return Math.round(x * k) / k; }

/* --- Rasyon dosyası okuma: grup sayfaları başlık adlarıyla bulunur --- */
var RM_GECMIS_ = 'RASYON GEÇMİŞİ', RM_TUKETIM_ = 'TÜKETİM VE İHTİYAÇ', RM_VARDIYA_ = ['1. VARDİYA YÜKLEME', '2. VARDİYA YÜKLEME'];
function rmGunNo_(d) { return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate(); }
function rmTarihYaz_(d) { return ('0' + d.getDate()).slice(-2) + '.' + ('0' + (d.getMonth() + 1)).slice(-2) + '.' + d.getFullYear(); }

/** Bir grup sayfasının yapısı: başlık, toplam ve ahır satırları; güncel rasyon. */
function rmGrupOku_(sh) {
  if (RM_YARDIMCI_.indexOf(sh.getName()) >= 0 || sh.getName() === RM_GECMIS_ || sh.getName() === RM_FGECMIS_ || sh.getLastRow() < 5) return null;
  var v = sh.getRange(1, 1, sh.getLastRow(), Math.max(sh.getLastColumn(), 13)).getValues(), i, h = -1, t = -1, hs = -1;
  for (i = 0; i < Math.min(v.length, 6); i++) if (rmMetin_(v[i][0]) === 'Hammaddeler') { h = i; break; }
  if (h < 0) return null;
  for (i = h + 1; i < v.length; i++) if (rmMetin_(v[i][0]) === 'Toplam') { t = i; break; }
  if (t < 0) return null;
  for (i = t + 1; i < v.length; i++) if (rmMetin_(v[i][0]) === 'TOPLAM') { hs = i; break; }
  var bas = v[h].map(rmMetin_), cM = bas.indexOf('Miktar'), cKM = bas.indexOf('KM'), cHP = bas.indexOf('CP');
  var g = { sayfa: sh.getName(), ad: rmMetin_(v[0][0]) || sh.getName(), ogun: rmSayi_(v[0][5]), hayvan: hs >= 0 ? rmSayi_(v[hs][1]) : 0,
    yem: hs >= 0 ? rmSayi_(v[hs][2]) : 0, kgBas: rmSayi_(v[t][cM]), km: cKM >= 0 ? rmSayi_(v[t][cKM]) : 0, hp: cHP >= 0 ? rmSayi_(v[t][cHP]) : 0, kalem: {}, v: v, h: h, t: t };
  for (i = h + 1; i < t; i++) { var ad = rmMetin_(v[i][0]), m = rmSayi_(v[i][cM]); if (ad && m) g.kalem[ad] = m; }
  return g;
}

/** Geçmiş sayfası satırları: [sayfa, grup, başlangıç, hammadde, kg/baş, öğün, yemlenen, kayıt zamanı]. */
function rmGecmisOku_(ss) {
  var sh = ss.getSheetByName(RM_GECMIS_), G = {};
  if (!sh || sh.getLastRow() < 2) return G;
  sh.getRange(2, 1, sh.getLastRow() - 1, 7).getValues().forEach(function (r) {
    if (!(r[2] instanceof Date)) return;
    var s = rmMetin_(r[0]), k = rmGunNo_(r[2]), g = G[s] = G[s] || {}, d = g[k] = g[k] || { bas: r[2], kalem: {}, ogun: rmSayi_(r[5]), yem: rmSayi_(r[6]) };
    if (rmMetin_(r[3]) && rmSayi_(r[4])) d.kalem[rmMetin_(r[3])] = rmSayi_(r[4]);
  });
  return G;
}

var RM_FGECMIS_ = 'FİYAT GEÇMİŞİ';
/** Fiyat geçmişi: {hammadde: [{bas, f}] (tarih sırasıyla)}. */
function rmFiyatGecmisOku_(ss) {
  var sh = ss.getSheetByName(RM_FGECMIS_), F = {};
  if (!sh || sh.getLastRow() < 2) return F;
  sh.getRange(2, 1, sh.getLastRow() - 1, 3).getValues().forEach(function (r) {
    if (!(r[1] instanceof Date) || !rmMetin_(r[0])) return;
    (F[rmMetin_(r[0])] = F[rmMetin_(r[0])] || []).push({ bas: r[1], f: rmSayi_(r[2]) });
  });
  Object.keys(F).forEach(function (a) { F[a].sort(function (x, y) { return x.bas - y.bas; }); });
  return F;
}
function rmTarihEk_(ss, fn) {
  var b = rmBilgi_(ss.getName()), ek = { fn: fn };
  if (b && b.ay >= 0) {
    var bugun = new Date(), ilk = new Date(b.yil, b.ay, 1), son = new Date(b.yil, b.ay + 1, 0);
    var v0 = bugun < ilk ? ilk : bugun > son ? son : bugun, f = function (d) { return Utilities.formatDate(d, ss.getSpreadsheetTimeZone(), 'yyyy-MM-dd'); };
    ek.tarih = { min: f(ilk), max: f(son), v: f(v0) };
  }
  return ek;
}
function rmTarihOku_(b, tarih) {
  var p = String(tarih).split('-'), D = new Date(+p[0], +p[1] - 1, +p[2]);
  if (D.getFullYear() !== b.yil || D.getMonth() !== b.ay) throw new Error('Geçerlilik tarihi ' + RM_AY_[b.ay] + ' ' + b.yil + ' içinde olmalı.');
  return D;
}

/** Ayın rasyon hesabı: dönemlere bölünmüş aylık kg ve ₺; yil/ay yoksa (şablon) tek dönem, gun = 1. */
function rmRasyonHesap_(ss, yil, ay) {
  var fiyat = {}, eksik = {}, gruplar = [], hl = ss.getSheetByName('HAMMADDE LİSTESİ');
  if (hl && hl.getLastRow() > 1) hl.getRange(2, 1, hl.getLastRow() - 1, 6).getValues().forEach(function (r) {
    var a = rmMetin_(r[0]); if (a) fiyat[a] = { f: rmSayi_(r[3]), km: r[4] === '' ? null : 1, hp: r[5] === '' ? null : 1 };
  });
  var gun = ay >= 0 ? new Date(yil, ay + 1, 0).getDate() : 1, gec = rmGecmisOku_(ss), FG = rmFiyatGecmisOku_(ss);
  function fiyatGun(a, d) { // d: Date; ay içinde o gün geçerli birim fiyat
    var h = FG[a], f = fiyat[a] ? fiyat[a].f : 0;
    if (!h || !d) return f;
    var n = rmGunNo_(d), son = null;
    h.forEach(function (x) { if (rmGunNo_(x.bas) <= n) son = x; });
    return son ? son.f : h[0].f;
  }
  ss.getSheets().forEach(function (sh) {
    var g = rmGrupOku_(sh); if (!g) return;
    var H = gec[g.sayfa], don = [];
    if (H && ay >= 0) {
      var ks = Object.keys(H).map(Number).sort(function (a, b) { return a - b; });
      ks.forEach(function (k, i) {
        var b = H[k].bas, s = i + 1 < ks.length ? H[ks[i + 1]].bas : new Date(yil, ay + 1, 1);
        var b0 = i === 0 ? new Date(yil, ay, 1) : b, n = Math.round((new Date(s.getFullYear(), s.getMonth(), s.getDate()) - new Date(b0.getFullYear(), b0.getMonth(), b0.getDate())) / 864e5);
        if (n > 0) don.push({ bas: b0, gun: n, kalem: H[k].kalem, yem: H[k].yem, ogun: H[k].ogun });
      });
    }
    if (!don.length) don = [{ bas: ay >= 0 ? new Date(yil, ay, 1) : null, gun: gun, kalem: g.kalem, yem: g.yem, ogun: g.ogun }];
    g.don = don; g.ayKg = 0; g.ayTl = 0; g.yemGun = 0; g.kAy = {};
    g.tlBas = 0; Object.keys(g.kalem).forEach(function (a) { g.tlBas += g.kalem[a] * (fiyat[a] ? fiyat[a].f : 0); });
    don.forEach(function (d) {
      g.yemGun += d.yem * d.gun;
      Object.keys(d.kalem).forEach(function (a) {
        var kg = d.kalem[a] * d.yem * d.gun, tl = 0, x = g.kAy[a] = g.kAy[a] || { kg: 0, tl: 0 };
        for (var j = 0; j < d.gun; j++) tl += d.kalem[a] * d.yem * fiyatGun(a, d.bas ? new Date(d.bas.getFullYear(), d.bas.getMonth(), d.bas.getDate() + j) : null);
        x.kg += kg; x.tl += tl; g.ayKg += kg; g.ayTl += tl;
        var fz = fiyat[a];
        if (!fz || !fz.f) eksik[a] = (eksik[a] || []).concat('fiyat');
        if (fz && fz.km === null) eksik[a] = (eksik[a] || []).concat('KM');
        if (fz && fz.hp === null) eksik[a] = (eksik[a] || []).concat('HP');
      });
    });
    delete g.v; gruplar.push(g);
  });
  return { g: gruplar, eksik: eksik, gun: gun, fg: FG };
}

function rmRasyonAylik_(R, d) {
  var gun = d.gun, topH = 0, topY = 0, kg = 0, tl = 0, yg = 0, hm = {};
  d.g.forEach(function (g) {
    topH += g.hayvan; topY += g.yem; kg += g.ayKg; tl += g.ayTl; yg += g.yemGun;
    Object.keys(g.kAy).forEach(function (a) { var x = hm[a] = hm[a] || { kg: 0, tl: 0 }; x.kg += g.kAy[a].kg; x.tl += g.kAy[a].tl; });
  });
  R.bolum('ÖZET');
  R.tablo(['Gösterge', 'Değer']);
  [['Hayvan sayısı (güncel)', topH], ['Yemlenen hayvan (güncel, yemleme oranıyla)', rmYuv_(topY, 1)], ['Aylık toplam yem (ton)', rmYuv_(kg / 1000, 1)],
   ['Ortalama günlük yem (kg)', rmYuv_(kg / gun)], ['Aylık yem maliyeti (₺)', rmYuv_(tl)], ['Ortalama günlük yem maliyeti (₺)', rmYuv_(tl / gun)],
   ['Baş başı günlük maliyet (₺)', yg ? rmYuv_(tl / yg, 2) : 0]].forEach(function (x) { R.satir(x); });
  R.bolum('GRUPLAR');
  R.tablo(['Grup', 'Öğün', 'Hayvan', 'Yemlenen', 'Baş başı kg', 'KM kg / baş', 'HP / KM (%)', 'Baş başı ₺ / gün', 'Aylık yem (ton)', 'Aylık ₺']);
  d.g.forEach(function (g) {
    R.satir([g.ad + (g.don.length > 1 ? ' *' : ''), g.ogun, g.hayvan, rmYuv_(g.yem, 1), rmYuv_(g.kgBas, 2), rmYuv_(g.km, 2), g.km ? rmYuv_(g.hp / g.km * 100, 1) : '', rmYuv_(g.tlBas, 2), rmYuv_(g.ayKg / 1000, 2), rmYuv_(g.ayTl)]);
  });
  if (d.g.some(function (g) { return g.don.length > 1; })) R.not('* Ay içinde rasyonu değişen gruplar: baş başı değerler güncel rasyonu, aylık değerler dönemlerin toplamını gösterir.');
  R.bolum('HAMMADDE İHTİYACI');
  R.tablo(['Hammadde', 'Ortalama günlük kg', 'Aylık kg', 'Aylık ton', 'Aylık tutar (₺)', 'Payı (%)']);
  Object.keys(hm).sort(function (a, c) { return hm[c].kg - hm[a].kg; }).forEach(function (k) {
    R.satir([k, rmYuv_(hm[k].kg / gun), rmYuv_(hm[k].kg), rmYuv_(hm[k].kg / 1000, 2), rmYuv_(hm[k].tl), tl ? rmYuv_(hm[k].tl / tl * 100, 1) : '']);
  });
  if (!Object.keys(hm).length) R.not('Grup sayfalarında miktar ya da hayvan sayısı girilmemiş.');
  var deg = d.g.filter(function (g) { return g.don.length > 1; });
  if (deg.length) {
    R.bolum('RASYON DEĞİŞİKLİKLERİ');
    deg.forEach(function (g) {
      R.alt(g.ad);
      R.tablo(['Geçerlilik', 'Gün', 'Yemlenen', 'Öğün', 'Değişen hammaddeler (kg / baş)']);
      g.don.forEach(function (x, i) {
        var son = new Date(x.bas.getFullYear(), x.bas.getMonth(), x.bas.getDate() + x.gun - 1), fark = [];
        if (i) { var o = g.don[i - 1].kalem; Object.keys(o).concat(Object.keys(x.kalem)).filter(function (a, j, A) { return A.indexOf(a) === j; }).forEach(function (a) {
          var e = o[a] || 0, y = x.kalem[a] || 0; if (e !== y) fark.push(a + ': ' + String(rmYuv_(e, 2)).replace('.', ',') + ' → ' + String(rmYuv_(y, 2)).replace('.', ','));
        }); }
        R.satir([rmTarihYaz_(x.bas) + ' – ' + rmTarihYaz_(son), x.gun, rmYuv_(x.yem, 1), x.ogun, i ? (fark.join('; ') || 'Hammadde değişikliği yok') : 'Ay başı rasyonu']);
      });
    });
  }
  var fd = Object.keys(d.fg || {}).filter(function (a) { return d.fg[a].length > 1; });
  if (fd.length) {
    R.bolum('FİYAT DEĞİŞİKLİKLERİ');
    R.tablo(['Hammadde', 'Geçerlilik başlangıcı', 'Önceki fiyat (₺/kg)', 'Yeni fiyat (₺/kg)']);
    fd.forEach(function (a) { d.fg[a].forEach(function (x, i) { if (i) R.satir([a, rmTarihYaz_(x.bas), d.fg[a][i - 1].f, x.f]); }); });
  }
  var e = Object.keys(d.eksik);
  if (e.length) { R.bolum('KONTROL – EKSİK BİLGİ'); R.tablo(['Hammadde', 'Eksik']); e.forEach(function (k) { R.satir([k, d.eksik[k].filter(function (x, i, a) { return a.indexOf(x) === i; }).join(', ') + ' (HAMMADDE LİSTESİ)']); }); }
  var hs = d.g.filter(function (g) { return g.kgBas && !g.yem; });
  if (hs.length) { if (!e.length) R.bolum('KONTROL – EKSİK BİLGİ'); R.not('Rasyonu girilmiş ama hayvan sayısı yazılmamış gruplar: ' + hs.map(function (g) { return g.ad; }).join(', ') + '.'); }
}

function rmRasyonYillik_(R, L, yil) {
  var ayl = [], hmY = {};
  L.forEach(function (x) {
    var d = rmRasyonHesap_(SpreadsheetApp.openById(x.f.getId()), yil, x.ay), H = 0, kg = 0, tl = 0, yg = 0;
    d.g.forEach(function (g) {
      H += g.hayvan; kg += g.ayKg; tl += g.ayTl; yg += g.yemGun;
      Object.keys(g.kAy).forEach(function (a) { var h = hmY[a] = hmY[a] || { kg: 0, tl: 0, ay: {} }; h.kg += g.kAy[a].kg; h.tl += g.kAy[a].tl; h.ay[x.ay] = (h.ay[x.ay] || 0) + g.kAy[a].kg; });
    });
    ayl.push([RM_AY_[x.ay], H, rmYuv_(kg / d.gun), rmYuv_(kg / 1000, 1), rmYuv_(tl), yg ? rmYuv_(tl / yg, 2) : 0, yg ? rmYuv_(kg / yg, 2) : 0]);
  });
  R.bolum('AY AY ÖZET');
  R.tablo(['Ay', 'Hayvan', 'Ortalama günlük yem (kg)', 'Aylık yem (ton)', 'Aylık maliyet (₺)', 'Baş başı ₺ / gün', 'Baş başı kg / gün']);
  ayl.forEach(function (r) { R.satir(r); });
  var top = ayl.reduce(function (t, r) { return [t[0] + r[3], t[1] + r[4]]; }, [0, 0]);
  R.satir(['TOPLAM', '', '', rmYuv_(top[0], 1), rmYuv_(top[1]), '', '']);
  R.bolum('HAMMADDE – YILLIK TÜKETİM (rasyona göre)');
  var aylar = L.map(function (x) { return x.ay; });
  R.tablo(['Hammadde'].concat(aylar.map(function (a) { return RM_AY_[a].slice(0, 3) + ' (ton)'; }), ['Toplam ton', 'Tutar (₺)']));
  Object.keys(hmY).sort(function (a, c) { return hmY[c].kg - hmY[a].kg; }).forEach(function (k) {
    R.satir([k].concat(aylar.map(function (a) { return rmYuv_((hmY[k].ay[a] || 0) / 1000, 1); }), [rmYuv_(hmY[k].kg / 1000, 1), rmYuv_(hmY[k].tl)]));
  });
}

/* --- Yem tüketimi dosyası okuma: "Çiftlik Tüketim" ve "SİSTEM Tüketim" tabloları, grup blokları GRUP başlığından --- */
function rmYemOku_(ss) {
  var sh = ss.getSheetByName('RASYON TÜKETİM'), o = { r: {}, s: {}, gruplar: [], kalan: [] };
  if (sh) {
    var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues();
    function tablo(baslik, hedef) {
      var r0 = -1; for (var i = 0; i < v.length; i++) if (rmMetin_(v[i][0]).indexOf(baslik) === 0) { r0 = i; break; }
      if (r0 < 0) return;
      var hb = r0 + 1;
      v[hb].forEach(function (x, c) {
        if (rmMetin_(x) !== 'GRUP') return;
        var ad = rmMetin_(v[hb + 1][c]); if (!ad) return;
        var g = hedef[ad] = { hayvan: rmSayi_(v[hb + 1][c + 1]), k: {} };
        if (o.gruplar.indexOf(ad) < 0) o.gruplar.push(ad);
        for (var i = hb + 2; i < v.length; i++) {
          var m = rmMetin_(v[i][c]); if (m === 'TOPLAM') break; if (!m) continue;
          var bb = rmSayi_(v[i][c + 1]), ay = rmSayi_(v[i][c + 3]);
          if (bb || ay) g.k[m] = { bb: bb, ay: ay };
        }
      });
    }
    tablo('Çiftlik Tüketim', o.r); tablo('SİSTEM Tüketim', o.s);
  }
  var k = ss.getSheetByName('KALAN');
  if (k && k.getLastRow() > 1) k.getRange(2, 1, k.getLastRow() - 1, 8).getValues().forEach(function (r) {
    if ([r[2], r[4], r[5], r[6], r[7]].some(function (x) { return x !== '' && x !== null; }))
      o.kalan.push({ kod: rmMetin_(r[0]), ad: rmMetin_(r[1]), stok: rmSayi_(r[2]), br: rmMetin_(r[3]), sayim: r[4] === '' ? null : rmSayi_(r[4]), tuk: rmSayi_(r[5]), anac: rmSayi_(r[6]), diger: rmSayi_(r[7]) });
  });
  return o;
}

function rmYemAylik_(R, d) {
  var top = {};
  d.gruplar.forEach(function (ad) {
    [['r', d.r[ad]], ['s', d.s[ad]]].forEach(function (p) { if (!p[1]) return; Object.keys(p[1].k).forEach(function (m) { var t = top[m] = top[m] || { r: 0, s: 0 }; t[p[0]] += p[1].k[m].ay; }); });
  });
  var tr = 0, tsis = 0; Object.keys(top).forEach(function (m) { tr += top[m].r; tsis += top[m].s; });
  R.bolum('ÖZET');
  R.tablo(['Gösterge', 'Değer']);
  R.satir(['Rasyona göre aylık tüketim (kg)', rmYuv_(tr)]); R.satir(['Sistem tüketimi (kg)', rmYuv_(tsis)]);
  R.satir(['Fark (kg)', rmYuv_(tsis - tr)]); R.satir(['Fark (%)', tr ? rmYuv_((tsis - tr) / tr * 100, 1) : '']);
  R.bolum('MALZEME BAZINDA – RASYON VE SİSTEM TÜKETİMİ (çiftlik toplamı)');
  R.tablo(['Malzeme', 'Rasyona göre (kg)', 'Sistem (kg)', 'Fark (kg)', 'Fark (%)']);
  Object.keys(top).sort(function (a, c) { return top[c].r - top[a].r; }).forEach(function (m) {
    var t = top[m]; R.satir([m, rmYuv_(t.r), rmYuv_(t.s), rmYuv_(t.s - t.r), t.r ? rmYuv_((t.s - t.r) / t.r * 100, 1) : '']);
  });
  if (!Object.keys(top).length) R.not('RASYON TÜKETİM sayfasında baş başı miktar girilmemiş.');
  R.bolum('GRUPLAR');
  d.gruplar.forEach(function (ad) {
    var r = d.r[ad] || { hayvan: 0, k: {} }, s = d.s[ad] || { k: {} }, m = Object.keys(r.k).concat(Object.keys(s.k)).filter(function (x, i, a) { return a.indexOf(x) === i; });
    if (!m.length && !r.hayvan) return;
    R.alt(ad + ' – ' + r.hayvan + ' hayvan');
    R.tablo(['Malzeme', 'Rasyon kg / baş', 'Sistem kg / baş', 'Rasyon aylık kg', 'Sistem aylık kg', 'Fark (kg)']);
    m.forEach(function (x) { var a = r.k[x] || { bb: 0, ay: 0 }, b = s.k[x] || { bb: 0, ay: 0 }; R.satir([x, rmYuv_(a.bb, 2), rmYuv_(b.bb, 2), rmYuv_(a.ay), rmYuv_(b.ay), rmYuv_(b.ay - a.ay)]); });
  });
  if (d.kalan.length) {
    R.bolum('KALAN – SAP STOK VE SAYIM');
    R.tablo(['Malzeme kodu', 'Malzeme', 'Birim', 'SAP stok', 'Sayım', 'Sayım farkı', 'Tüketim', 'Anaç tüketim', 'Diğer tüketim']);
    d.kalan.forEach(function (k) { R.satir([k.kod, k.ad, k.br, rmYuv_(k.stok, 2), k.sayim === null ? '' : rmYuv_(k.sayim, 2), k.sayim === null ? '' : rmYuv_(k.sayim - k.stok, 2), rmYuv_(k.tuk, 2), rmYuv_(k.anac, 2), rmYuv_(k.diger, 2)]); });
  }
}

function rmYemYillik_(R, L) {
  var satirlar = [], mY = {};
  L.forEach(function (x) {
    var d = rmYemOku_(SpreadsheetApp.openById(x.f.getId())), r = 0, s = 0, H = 0;
    d.gruplar.forEach(function (ad) {
      if (d.r[ad]) { H += d.r[ad].hayvan; Object.keys(d.r[ad].k).forEach(function (m) { r += d.r[ad].k[m].ay; var t = mY[m] = mY[m] || { r: 0, s: 0 }; t.r += d.r[ad].k[m].ay; }); }
      if (d.s[ad]) Object.keys(d.s[ad].k).forEach(function (m) { s += d.s[ad].k[m].ay; var t = mY[m] = mY[m] || { r: 0, s: 0 }; t.s += d.s[ad].k[m].ay; });
    });
    satirlar.push([RM_AY_[x.ay], H, rmYuv_(r), rmYuv_(s), rmYuv_(s - r), r ? rmYuv_((s - r) / r * 100, 1) : '']);
  });
  R.bolum('AY AY TÜKETİM');
  R.tablo(['Ay', 'Hayvan', 'Rasyona göre (kg)', 'Sistem (kg)', 'Fark (kg)', 'Fark (%)']);
  satirlar.forEach(function (x) { R.satir(x); });
  R.bolum('MALZEME BAZINDA YILLIK');
  R.tablo(['Malzeme', 'Rasyona göre (kg)', 'Sistem (kg)', 'Fark (kg)', 'Fark (%)']);
  Object.keys(mY).sort(function (a, c) { return mY[c].r - mY[a].r; }).forEach(function (m) { var t = mY[m]; R.satir([m, rmYuv_(t.r), rmYuv_(t.s), rmYuv_(t.s - t.r), t.r ? rmYuv_((t.s - t.r) / t.r * 100, 1) : '']); });
}

/* --- HTML rapor yazıcı --- */
function rmYazici_() {
  var g = '', acik = false;
  function e(x) { return String(x).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
  function kapat() { if (acik) { g += '</table>'; acik = false; } }
  function hucre(x) { return typeof x === 'number' ? '<td class="s">' + e(x.toLocaleString('tr-TR')) + '</td>' : '<td>' + e(x) + '</td>'; }
  return {
    baslik: function (t) { kapat(); g += '<h1>' + e(t) + '</h1>'; },
    bolum: function (t) { kapat(); g += '<h2>' + e(t) + '</h2>'; },
    alt: function (t) { kapat(); g += '<h3>' + e(t) + '</h3>'; },
    not: function (t) { kapat(); g += '<p class="n">' + e(t) + '</p>'; },
    tablo: function (b) { kapat(); g += '<table><tr>' + b.map(function (x) { return '<th>' + e(x) + '</th>'; }).join('') + '</tr>'; acik = true; },
    satir: function (r) { if (!acik) { g += '<table>'; acik = true; } g += '<tr>' + r.map(hucre).join('') + '</tr>'; },
    html: function () {
      kapat();
      var stil = '<style>body{font-family:Arial;font-size:12px;margin:10px;color:#222}h1{background:#21734d;color:#fff;font-size:17px;padding:8px 10px;margin:0 0 6px}' +
        'h2{background:#3d7a55;color:#fff;font-size:13px;padding:5px 8px;margin:16px 0 6px}h3{font-size:12px;margin:10px 0 4px}.n{color:#555;font-style:italic;margin:2px 0}' +
        'table{border-collapse:collapse;margin:4px 0 8px}th,td{border:1px solid #ccc;padding:3px 7px;text-align:left;vertical-align:top}th{background:#d9ebdf}td.s{text-align:right}' +
        '.ust{position:sticky;top:0;background:#fff;padding:4px 0 6px;text-align:right}button{padding:7px 14px;background:#3d7a55;color:#fff;border:0;font-size:13px;cursor:pointer}' +
        '@media print{.ust{display:none}h1,h2,th{-webkit-print-color-adjust:exact;print-color-adjust:exact}}</style>';
      return '<div class="ust"><button onclick="yazdir()">Yazdır / PDF</button></div><div id="r">' + stil + g + '</div>' +
        '<script>function yazdir(){var w=window.open("","_blank");if(!w){window.print();return;}' +
        'w.document.write("<!DOCTYPE html><html><head><meta charset=\\"utf-8\\"><title>Rapor</title></head><body>"+document.getElementById("r").innerHTML+"</body></html>");' +
        'w.document.close();w.focus();setTimeout(function(){w.print();},400);}</script>';
    }
  };
}

/* ---------- Giriş pencereleri ----------
 * Her pencere: sayfa seçimi (birden fazla grup varsa), satırlar iki sütunda, yalnızca değişen hücreler yazılır.
 * Formül içeren hücrelere ve GRUPLAR VE KÜPELER sayfasına hiçbir zaman yazılmaz.
 * Alan: {r, c, v, t} — r/c 1 tabanlı satır/sütun; t: 's' sayı, 'y' yüzde (hücrede oran), 'm' metin. */
function rmAlan_(r, c, v, t, sayfa) { var a = { r: r, c: c, v: v === null || v === undefined ? '' : v, t: t || 's' }; if (sayfa) a.s = sayfa; return a; }

function rmFormRasyonAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), L = [];
  ss.getSheets().forEach(function (sh) {
    if (RM_YARDIMCI_.indexOf(sh.getName()) >= 0 || sh.getLastRow() < 5) return;
    var v = sh.getRange(1, 1, sh.getLastRow(), 7).getValues(), h = -1, t = -1, a = -1, i;
    for (i = 0; i < Math.min(v.length, 6); i++) if (rmMetin_(v[i][0]) === 'Hammaddeler') { h = i; break; }
    if (h < 0) return;
    for (i = h + 1; i < v.length; i++) if (rmMetin_(v[i][0]) === 'Toplam') { t = i; break; }
    for (i = t + 1; t >= 0 && i < v.length; i++) if (rmMetin_(v[i][0]) === 'AHIR / BÖLME') { a = i; break; }
    if (t < 0) return;
    var kalem = [], ahir = [];
    for (i = h + 1; i < t; i++) if (rmMetin_(v[i][0])) kalem.push({ e: rmMetin_(v[i][0]), a: [rmAlan_(i + 1, 2, v[i][1])] });
    var bos = 0;
    for (i = a + 1; a >= 0 && i < v.length && rmMetin_(v[i][0]) !== 'TOPLAM'; i++)
      if (rmMetin_(v[i][0]) || v[i][1] !== '' || bos++ < 2) ahir.push({ a: [rmAlan_(i + 1, 1, v[i][0], 'm'), rmAlan_(i + 1, 2, v[i][1]), rmAlan_(i + 1, 6, v[i][5], 'y')] });
    L.push({ sayfa: sh.getName(), ad: rmMetin_(v[0][0]) || sh.getName(), ust: [{ e: 'Öğün sayısı', a: [rmAlan_(1, 6, v[0][5])] }],
      bolum: [{ b: 'Hammaddeler – baş başı günlük miktar (kg)', k: ['kg / baş'], s: kalem },
              { b: 'Ahır / bölme', k: ['Ahır / bölme adı', 'Hayvan sayısı', 'Yemleme oranı (%)'], s: ahir, not: 'Yemleme oranı boş bırakılırsa %100 sayılır. Yeni bölme için boş satıra ad ve hayvan sayısı yazılır.' }] });
  });
  if (!L.length) throw new Error('Bu dosyada grup sayfası bulunamadı.');
  var ek = rmTarihEk_(ss, 'rmRasyonKaydet');
  rmFormGoster_('Rasyon gir', L, 'Miktarlar hammadde başına, bir hayvan için günlük kg olarak girilir. Fiyat, KM ve HP HAMMADDE LİSTESİ\'nden kendiliğinden gelir.' +
    (ek.tarih ? ' Ay içinde rasyon değiştiğinde geçerlilik tarihini seçin; önceki rasyon o tarihe kadar geçerli olarak saklanır.' : ''), ek);
}

function rmFormHammaddeAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('HAMMADDE LİSTESİ');
  if (!sh) throw new Error('HAMMADDE LİSTESİ sayfası bulunamadı.');
  var v = sh.getRange(2, 1, Math.max(sh.getLastRow() - 1, 1), 6).getValues(), s = [], bos = 0, ek = rmTarihEk_(ss, 'rmHammaddeKaydet');
  // TÜKETİM VE İHTİYAÇ sayfası varsa fire oranı (Y) ve beklenen fiyat (AB) aynı pencereden girilir; satır = liste satırı + 2.
  var tk = ss.getSheetByName(RM_TUKETIM_), tv = tk ? tk.getRange(4, 25, v.length, 4).getValues() : null;
  v.forEach(function (r, i) {
    var ad = rmMetin_(r[0]);
    if (!ad && bos++ >= 2) return;
    var eksik = ad && (r[3] === '' || r[4] === '' || r[5] === '');
    var a = [ad ? null : rmAlan_(i + 2, 1, '', 'm'), rmAlan_(i + 2, 2, r[1], 'm'), rmAlan_(i + 2, 4, r[3]), rmAlan_(i + 2, 5, r[4]), rmAlan_(i + 2, 6, r[5])];
    if (tv) a.push(rmAlan_(i + 4, 25, tv[i][0], 'y', RM_TUKETIM_), rmAlan_(i + 4, 28, tv[i][3], 's', RM_TUKETIM_));
    s.push({ e: ad ? ad : '', u: eksik, a: a.filter(function (x) { return x; }), yeni: !ad });
  });
  if (tv) ek.genislik = 1150;
  rmFormGoster_('Hammadde bilgisi gir', [{ sayfa: 'HAMMADDE LİSTESİ', ad: 'Hammadde listesi', ust: [],
    bolum: [{ b: 'Hammaddeler', k: ['SAP malzeme kodu', 'Birim fiyat (₺/kg)', 'KM (%)', 'HP (%)'].concat(tv ? ['Fire oranı (%)', 'Beklenen fiyat (₺/kg)'] : []), s: s, not: (tv ? 'Fire oranı ve beklenen fiyat TÜKETİM VE İHTİYAÇ sayfasına yazılır. ' : '') + 'Turuncu satırlarda fiyat, KM ya da HP eksik. Boş satırlara yeni hammadde adı yazılabilir; yazılan ad grup sayfalarında kendiliğinden görünür.' }] }],
    'Hammadde adları grup sayfalarındaki satırları belirler; mevcut adlar buradan değiştirilmez.' +
    (ek.tarih ? ' Ay içinde fiyat değiştiğinde geçerlilik tarihini seçin; önceki fiyat o tarihe kadar geçerli olarak saklanır.' : ''), ek);
}

function rmFormTuketimAc() {
  var L = rmTuketimVeri_();
  if (!L.length) throw new Error('RASYON TÜKETİM sayfasında grup bulunamadı.');
  var b = rmBilgi_(SpreadsheetApp.getActiveSpreadsheet().getName());
  rmFormGoster_('Tüketim gir', L, 'Aylık toplamlar gün sayısı ve hayvan sayısıyla kendiliğinden hesaplanır.' +
    (b && b.ay >= 0 ? ' "Rasyon dosyasından doldur" düğmesi, Rasyona göre sütununu aynı ayın rasyon dosyasından EŞLEŞTİRME sayfasına göre doldurur.' : ''), { doldur: b && b.ay >= 0 });
}
function rmTuketimVeri_() {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('RASYON TÜKETİM');
  if (!sh) throw new Error('RASYON TÜKETİM sayfası bulunamadı.');
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues(), G = {}, sira = [];
  function tablo(baslik, anahtar) {
    var r0 = -1, i; for (i = 0; i < v.length; i++) if (rmMetin_(v[i][0]).indexOf(baslik) === 0) { r0 = i; break; }
    if (r0 < 0) return;
    var hb = r0 + 1;
    v[hb].forEach(function (x, c) {
      if (rmMetin_(x) !== 'GRUP') return;
      var ad = rmMetin_(v[hb + 1][c]); if (!ad) return;
      var g = G[ad] = G[ad] || { hayvan: 0, m: {}, ms: [] };
      if (sira.indexOf(ad) < 0) sira.push(ad);
      if (anahtar === 'r') g.hayvan = rmSayi_(v[hb + 1][c + 1]);
      for (var j = hb + 2; j < v.length; j++) {
        var m = rmMetin_(v[j][c]); if (m === 'TOPLAM') break; if (!m) continue;
        if (!g.m[m]) { g.m[m] = {}; g.ms.push(m); }
        g.m[m][anahtar] = rmAlan_(j + 1, c + 2, v[j][c + 1]);
      }
    });
  }
  tablo('Çiftlik Tüketim', 'r'); tablo('SİSTEM Tüketim', 's');
  var L = sira.map(function (ad) {
    var g = G[ad];
    return { sayfa: 'RASYON TÜKETİM', ad: ad, bilgi: 'Hayvan sayısı: ' + g.hayvan + ' (GRUPLAR VE KÜPELER sayfasından)', ust: [],
      bolum: [{ b: 'Baş başı günlük tüketim (kg)', k: ['Rasyona göre', 'Sistem'],
        s: g.ms.map(function (m) { return { e: m, a: [g.m[m].r || null, g.m[m].s || null].map(function (x) { return x || { yok: true }; }) }; }) }] };
  });
  return L;
}

/** EŞLEŞTİRME sayfası: {grup: {rasyon sayfa adı → yem grup adı}, ham: {rasyon hammadde → yem malzeme}} (büyük harf, boşluk sadeleştirilmiş). */
function rmAnahtar_(x) { return rmMetin_(x).toLocaleUpperCase('tr-TR').replace(/\s+/g, ' '); }
function rmEslestirme_(ss) {
  var sh = ss.getSheetByName('EŞLEŞTİRME'), E = { grup: {}, ham: {} };
  if (!sh || sh.getLastRow() < 2) throw new Error('EŞLEŞTİRME sayfası bulunamadı ya da boş.');
  sh.getRange(2, 1, sh.getLastRow() - 1, 3).getValues().forEach(function (r) {
    var t = rmAnahtar_(r[0]), a = rmAnahtar_(r[1]), y = rmAnahtar_(r[2]);
    if (!a || !y) return;
    if (t === 'GRUP') E.grup[a] = y; else if (t === 'HAMMADDE') E.ham[a] = y;
  });
  return E;
}

/** Rasyona göre baş başı kg'ı aynı ayın rasyon dosyasından yazar; ay içi değişiklik varsa gün ağırlıklı ortalama alınır. */
function rmRasyondanDoldur() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), b = rmBilgi_(ss.getName());
  if (!b || b.ay < 0) throw new Error('Şablonda kullanılamaz; aylık dosyada çalıştırın.');
  var ad = b.cf + ' ' + RM_AY_[b.ay] + ' AYI RASYON ' + b.yil, f = null;
  rmDosyalar_(rmKlasor_()).some(function (x) { var k = rmBilgi_(x.getName()); if (k && k.tur === 'RASYON' && !k.sablon && k.cf === b.cf && k.ay === b.ay && k.yil === b.yil && !x.isTrashed()) { f = x; return true; } return false; });
  if (!f) throw new Error('"' + ad + '" çiftlik klasöründe bulunamadı.');
  var E = rmEslestirme_(ss), rs = SpreadsheetApp.openById(f.getId()), d = rmRasyonHesap_(rs, b.yil, b.ay), Y = {};
  d.g.forEach(function (g) {
    var yg = E.grup[rmAnahtar_(g.sayfa)] || E.grup[rmAnahtar_(g.ad)]; if (!yg) return;
    var o = Y[yg] = {};
    g.don.forEach(function (p) { Object.keys(p.kalem).forEach(function (h) { var m = E.ham[rmAnahtar_(h)]; if (m) o[m] = (o[m] || 0) + p.kalem[h] * p.gun / d.gun; }); });
  });
  var hedef = {}; Object.keys(E.ham).forEach(function (h) { hedef[E.ham[h]] = 1; });
  var sh = ss.getSheetByName('RASYON TÜKETİM'), v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues(), n = 0, gr = 0, r0 = -1, i;
  for (i = 0; i < v.length; i++) if (rmMetin_(v[i][0]).indexOf('Çiftlik Tüketim') === 0) { r0 = i; break; }
  if (r0 < 0) throw new Error('RASYON TÜKETİM sayfasında "Çiftlik Tüketim" tablosu bulunamadı.');
  v[r0 + 1].forEach(function (x, c) {
    if (rmMetin_(x) !== 'GRUP') return;
    var o = Y[rmAnahtar_(v[r0 + 2][c])]; if (!o) return; gr++;
    for (var j = r0 + 3; j < v.length; j++) {
      var m = rmAnahtar_(v[j][c]); if (m === 'TOPLAM') break; if (!m || !hedef[m]) continue;
      var deger = o[m] ? rmYuv_(o[m], 3) : '', rg = sh.getRange(j + 1, c + 2);
      if (rg.getFormula() || String(v[j][c + 1]) === String(deger)) continue;
      rg.setValue(deger); n++;
    }
  });
  return { mesaj: gr + ' grup için ' + n + ' hücre rasyon dosyasından güncellendi.', L: rmTuketimVeri_() };
}

/** Hammadde bilgisi kaydı: birim fiyat ay içinde değiştiyse fiyatlar FİYAT GEÇMİŞİ sayfasına tarihleriyle yazılır. */
function rmHammaddeKaydet(sayfa, hucreler, tarih) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), b = rmBilgi_(ss.getName()), sh = ss.getSheetByName('HAMMADDE LİSTESİ');
  if (!b || b.ay < 0 || !tarih) return rmKaydet(sayfa, hucreler);
  var D = rmTarihOku_(b, tarih), ilk = new Date(b.yil, b.ay, 1), FG = rmFiyatGecmisOku_(ss), z = new Date(), deg = [];
  hucreler.forEach(function (h) {
    if (h[1] !== 4 || h[3]) return;
    var r = sh.getRange(h[0], 1, 1, 4).getValues()[0], ad = rmMetin_(r[0]);
    hucreler.forEach(function (k) { if (k[0] === h[0] && k[1] === 1) ad = rmMetin_(k[2]); });
    if (ad && (FG[ad] || rmGunNo_(D) > rmGunNo_(ilk))) deg.push({ ad: ad, eski: r[3], yeni: h[2] });
  });
  var m = rmKaydet(sayfa, hucreler);
  if (!deg.length) return m;
  var gh = ss.getSheetByName(RM_FGECMIS_);
  if (!gh) {
    gh = ss.insertSheet(RM_FGECMIS_);
    gh.getRange(1, 1, 1, 4).setValues([['HAMMADDE', 'GEÇERLİLİK BAŞLANGICI', 'BİRİM FİYAT (₺/KG)', 'KAYIT ZAMANI']]).setFontWeight('bold');
    gh.hideSheet();
  }
  deg.forEach(function (x) {
    if (!FG[x.ad] && x.eski !== '' && x.eski !== null) gh.appendRow([x.ad, ilk, x.eski, z]);
    var son = gh.getLastRow(), v = son > 1 ? gh.getRange(2, 1, son - 1, 2).getValues() : [];
    for (var i = v.length - 1; i >= 0; i--) if (rmMetin_(v[i][0]) === x.ad && v[i][1] instanceof Date && rmGunNo_(v[i][1]) === rmGunNo_(D)) gh.deleteRow(i + 2);
    gh.appendRow([x.ad, D, x.yeni, z]);
  });
  return m + ' Fiyatlar ' + rmTarihYaz_(D) + ' tarihinden itibaren geçerli olarak kaydedildi.';
}

function rmFormSayimAc() {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('KALAN');
  if (!sh || sh.getLastRow() < 2) throw new Error('KALAN sayfası bulunamadı.');
  var v = sh.getRange(2, 1, sh.getLastRow() - 1, 5).getValues(), s = [];
  v.forEach(function (r, i) {
    if (!rmMetin_(r[1])) return;
    s.push({ e: rmMetin_(r[1]) + ' (' + rmMetin_(r[0]) + ', ' + rmMetin_(r[3]) + ')', kg: /^KG$/i.test(rmMetin_(r[3])), a: [rmAlan_(i + 2, 3, r[2]), rmAlan_(i + 2, 5, r[4])] });
  });
  rmFormGoster_('Sayım gir', [{ sayfa: 'KALAN', ad: 'Kalan', ust: [], ara: true, bolum: [{ b: 'Malzemeler', k: ['SAP stok', 'Sayım'], s: s }] }],
    'SAP stok ve ay sonu sayım miktarı girilir; fark raporda gösterilir.');
}

/* ---------- Vardiya düzeni: vardiya yükleme sayfalarındaki blokların grup seçimi ---------- */
var RM_VBLOK_ = ['H3', 'P3', 'H40', 'P40', 'H77', 'P77'];
function rmVardiyaOku_(ss) {
  var gruplar = [], V = {};
  ss.getSheets().forEach(function (sh) { var g = rmGrupOku_(sh); if (g) gruplar.push({ sayfa: g.sayfa, ad: g.ad, ogun: g.ogun }); });
  RM_VARDIYA_.forEach(function (n, i) {
    var sh = ss.getSheetByName(n);
    if (!sh) throw new Error(n + ' sayfası bulunamadı. Vardiya sayfaları şablona eklendikten sonra kullanılabilir.');
    V[i + 1] = RM_VBLOK_.map(function (a) { return rmMetin_(sh.getRange(a).getValue()); }).filter(function (x) { return x; });
  });
  return { g: gruplar, v: V };
}
function rmFormVardiyaAc() {
  var d = rmVardiyaOku_(SpreadsheetApp.getActiveSpreadsheet());
  var html = '<style>body{font-family:Arial;font-size:13px;margin:6px;color:#222}table{border-collapse:collapse;width:100%}th,td{padding:5px 8px;border-bottom:1px solid #eee;text-align:left}' +
    'th{background:#3d7a55;color:#fff;font-size:12px}td.c,th.c{text-align:center}input[type=checkbox]{width:18px;height:18px}.n{color:#555;font-size:11px;margin:4px 0 8px}' +
    'button{margin-top:10px;padding:8px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{font-size:12px;margin-left:10px}.u{color:#b00020;font-size:12px}</style>' +
    '<div class="n">Her grubun hangi vardiyanın yükleme listesinde yer alacağını işaretleyin. İki öğünlük gruplar genellikle iki vardiyada da yer alır. Bir vardiya sayfasında en fazla 6 grup bulunabilir.</div>' +
    '<table><tr><th>Grup</th><th class="c">Öğün</th><th class="c">1. vardiya</th><th class="c">2. vardiya</th></tr><tbody id="tb"></tbody></table><div id="uyari" class="u"></div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><span id="sonuc"></span>' +
    '<script>var D=' + JSON.stringify(d).replace(/</g, '\\u003c') + ';' +
    'document.getElementById("tb").innerHTML=D.g.map(function(g,i){return"<tr><td>"+g.ad+" <span style=\'color:#777;font-size:11px\'>("+g.sayfa+")</span></td><td class=c>"+(g.ogun||"")+"</td>"+[1,2].map(function(v){return"<td class=c><input type=checkbox data-i="+i+" data-v="+v+(D.v[v].indexOf(g.sayfa)>=0?" checked":"")+" onchange=\'kontrol()\'></td>";}).join("")+"</tr>";}).join("");' +
    'function secim(){var S={1:[],2:[]};document.querySelectorAll("input[type=checkbox]").forEach(function(x){if(x.checked)S[x.dataset.v].push(D.g[x.dataset.i].sayfa);});return S;}' +
    'function kontrol(){var S=secim(),m=[];[1,2].forEach(function(v){if(S[v].length>6)m.push(v+". vardiyada "+S[v].length+" grup seçili; en fazla 6 olabilir.");});' +
    'D.g.forEach(function(g){if(g.ogun===1&&S[1].indexOf(g.sayfa)>=0&&S[2].indexOf(g.sayfa)>=0)m.push(g.ad+" tek öğünlük; iki vardiyada da seçili.");});document.getElementById("uyari").innerHTML=m.join("<br>");return m;}' +
    'function kaydet(){var S=secim(),r=document.getElementById("sonuc");if(S[1].length>6||S[2].length>6){kontrol();return;}var b=document.getElementById("btn");b.disabled=true;r.style.color="#222";r.textContent="Kaydediliyor…";' +
    'google.script.run.withSuccessHandler(function(m){b.disabled=false;r.textContent=m;}).withFailureHandler(function(e){b.disabled=false;r.style.color="#b00020";r.textContent=e.message;}).rmVardiyaKaydet(S);}kontrol();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(560).setHeight(520), 'Vardiya düzeni');
}
function rmVardiyaKaydet(S) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), d = rmVardiyaOku_(ss), gecerli = d.g.map(function (g) { return g.sayfa; });
  [1, 2].forEach(function (v) {
    var L = (S[v] || []).filter(function (x) { return gecerli.indexOf(x) >= 0; });
    if (L.length > 6) throw new Error(v + '. vardiyada en fazla 6 grup seçilebilir.');
    var sh = ss.getSheetByName(RM_VARDIYA_[v - 1]);
    RM_VBLOK_.forEach(function (a, i) { sh.getRange(a).setValue(L[i] || ''); });
  });
  return 'Vardiya düzeni kaydedildi.';
}

/** Pencereden gelen hücreleri yazar: [[r, c, değer, (başka sayfa)]]. */
function rmKaydet(sayfa, hucreler) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), S = {};
  function sayfaAl(ad) {
    if (ad === 'GRUPLAR VE KÜPELER') throw new Error('Bu sayfaya yazılmaz.');
    if (!S[ad]) { S[ad] = ss.getSheetByName(ad); if (!S[ad]) throw new Error(ad + ' sayfası bulunamadı.'); }
    return S[ad];
  }
  sayfaAl(sayfa);
  var n = 0, atlanan = 0;
  hucreler.forEach(function (h) {
    var rg = sayfaAl(h[3] || sayfa).getRange(h[0], h[1]);
    if (rg.getFormula()) { atlanan++; return; }
    rg.setValue(h[2]); n++;
  });
  return n + ' hücre kaydedildi.' + (atlanan ? ' Formül içeren ' + atlanan + ' hücreye yazılmadı.' : '');
}

/** Rasyon gir kaydı: geçerlilik tarihi ay başından sonraysa ya da grubun geçmişi varsa, dönemler RASYON GEÇMİŞİ sayfasına yazılır. */
function rmRasyonKaydet(sayfa, hucreler, tarih) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), b = rmBilgi_(ss.getName()), sh = ss.getSheetByName(sayfa);
  if (!sh) throw new Error(sayfa + ' sayfası bulunamadı.');
  if (!b || b.ay < 0 || !tarih) return rmKaydet(sayfa, hucreler);
  var D = rmTarihOku_(b, tarih), ilk = new Date(b.yil, b.ay, 1);
  var gec = rmGecmisOku_(ss)[sayfa], kayit = !!gec || rmGunNo_(D) > rmGunNo_(ilk);
  var gh = ss.getSheetByName(RM_GECMIS_);
  function anlik(bas) {
    var g = rmGrupOku_(sh), z = new Date(), r = Object.keys(g.kalem).map(function (a) { return [sayfa, g.ad, bas, a, g.kalem[a], g.ogun, g.yem, z]; });
    return r.length ? r : [[sayfa, g.ad, bas, '', '', g.ogun, g.yem, z]];
  }
  if (kayit && !gh) {
    gh = ss.insertSheet(RM_GECMIS_);
    gh.getRange(1, 1, 1, 8).setValues([['GRUP SAYFASI', 'GRUP', 'GEÇERLİLİK BAŞLANGICI', 'HAMMADDE', 'KG / BAŞ', 'ÖĞÜN', 'YEMLENEN HAYVAN', 'KAYIT ZAMANI']]).setFontWeight('bold');
    gh.hideSheet();
  }
  if (kayit && !gec) { var ilkR = anlik(ilk); gh.getRange(gh.getLastRow() + 1, 1, ilkR.length, 8).setValues(ilkR); }
  var m = rmKaydet(sayfa, hucreler);
  if (!kayit) return m;
  SpreadsheetApp.flush();
  var son = gh.getLastRow(), v = son > 1 ? gh.getRange(2, 1, son - 1, 3).getValues() : [];
  for (var i = v.length - 1; i >= 0; i--) if (rmMetin_(v[i][0]) === sayfa && v[i][2] instanceof Date && rmGunNo_(v[i][2]) === rmGunNo_(D)) gh.deleteRow(i + 2);
  var yeni = anlik(D); gh.getRange(gh.getLastRow() + 1, 1, yeni.length, 8).setValues(yeni);
  return m + ' ' + rmTarihYaz_(D) + ' tarihinden itibaren geçerli olarak kaydedildi.';
}

function rmFormGoster_(baslik, L, aciklama, ek) {
  ek = ek || {};
  var html = '<style>body{font-family:Arial;font-size:13px;margin:4px 6px;color:#222}select,input{padding:2px 4px;height:22px;box-sizing:border-box;font-size:13px}' +
    '.ust{display:flex;gap:10px;align-items:end;flex-wrap:wrap;margin-bottom:6px}.ust label{font-size:11px;font-weight:bold;display:block}' +
    'h3{background:#3d7a55;color:#fff;font-size:12px;padding:3px 8px;margin:6px 0 2px}.n{color:#555;font-size:11px;margin:2px 0 4px}' +
    '.iz{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:0 18px}.iz.g{grid-template-columns:1fr}.st{display:flex;align-items:center;gap:6px;padding:1px 0;border-bottom:1px solid #eee}' +
    '.st .e:empty{display:none}.bas .e:empty{display:none}.st .e{flex:1;min-width:0;font-size:12px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.st input{width:80px;text-align:right}.st input.m{flex:1;min-width:0;width:auto;text-align:left}' +
    '.st.u{background:#fff3e0}.bas{display:flex;gap:6px;font-size:11px;font-weight:bold;color:#555}.bas .e{flex:1}.bas span{width:80px;text-align:right}' +
    '.bas span.m{flex:1;width:auto;text-align:left}.yok{display:inline-block;width:80px}input.d{background:#fffde7}' +
    '.iz.dar .st input{width:58px}.iz.dar .st input.m{flex:none;width:70px}.iz.dar .bas span{width:58px;font-size:10px}.iz.dar .bas span.m{flex:none;width:70px}' +
    'button{padding:8px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{font-size:12px;margin-left:10px}</style>' +
    '<div class="n">' + aciklama + '</div><div class="ust" id="ust"></div><div id="govde"></div>' +
    '<div style="position:sticky;bottom:0;background:#fff;padding:6px 0"><button id="btn" onclick="kaydet()">Kaydet</button><span id="sonuc"></span></div>' +
    '<script>var L=' + JSON.stringify(L).replace(/</g, '\\u003c') + ',E=' + JSON.stringify(ek) + ',ak=0,TR=E.tarih?E.tarih.v:"";' +
    'function sy(v,t){if(v===""||v===null)return"";if(t==="m")return v;var n=Number(v);if(isNaN(n))return v;if(t==="y")n=Math.round(n*10000)/100;return String(n).replace(".",",");}' +
    'function inp(a){if(!a||a.yok)return"<span class=yok></span>";return"<input class=\'"+(a.t==="m"?"m":"")+"\' data-r="+a.r+" data-c="+a.c+" data-t="+a.t+(a.s?" data-s=\\""+a.s+"\\"":"")+" data-o=\\""+String(sy(a.v,a.t)).replace(/"/g,"&quot;")+"\\" value=\\""+String(sy(a.v,a.t)).replace(/"/g,"&quot;")+"\\" oninput=\\"this.classList.toggle(\'d\',this.value!==this.dataset.o)\\">";}' +
    'function ciz(){var p=L[ak],h="";if(E.tarih)h+="<div><label>Geçerlilik tarihi</label><input type=date id=tarih min="+E.tarih.min+" max="+E.tarih.max+" value="+TR+" onchange=\\"TR=this.value\\"></div>";if(L.length>1){h+="<div><label>Grup</label><select onchange=\\"degis(this.value)\\">"+L.map(function(x,i){return"<option value="+i+(i===ak?" selected":"")+">"+x.ad+"</option>";}).join("")+"</select></div>";}' +
    'p.ust.forEach(function(u){h+="<div><label>"+u.e+"</label>"+u.a.map(inp).join("")+"</div>";});if(p.ara)h+="<div><label>Ara</label><input id=q oninput=\\"ara()\\" placeholder=\\"malzeme adı ya da kodu\\"></div><div><label><input type=checkbox id=kg checked onchange=\\"ara()\\" style=\\"height:auto\\"> Yalnızca yem malzemeleri (KG)</label></div>";' +
    'if(p.bilgi)h+="<div class=n>"+p.bilgi+"</div>";if(E.doldur)h+="<div><button type=button id=dbtn onclick=\\"doldur()\\" style=\\"padding:4px 10px;font-size:12px;background:#fff;color:#3d7a55;border:1px solid #3d7a55\\">Rasyon dosyasından doldur</button></div>";document.getElementById("ust").innerHTML=h;var g="";' +
    'p.bolum.forEach(function(b){g+="<h3>"+b.b+"</h3>"+(b.not?"<div class=n>"+b.not+"</div>":"");var ilk=(b.s.filter(function(x){return!x.yeni;})[0]||{a:[]}).a;var bas="<div class=bas><span class=e>"+(b.s.some(function(x){return x.e||x.yeni;})?"&nbsp;":"")+"</span>"+b.k.map(function(k,i){return"<span class=\'"+(ilk[i]&&ilk[i].t===\'m\'?"m":"")+"\'>"+k+"</span>";}).join("")+"</div>";' +
    'g+="<div class=\'iz"+(b.genis?" g":"")+(b.k.length>=4?" dar":"")+"\'>"+bas+(b.genis?"":bas);b.s.forEach(function(s){g+="<div class=\'st"+(s.u?" u":"")+"\' data-k="+(s.kg?1:0)+" data-e=\\""+(s.e||"").toLocaleLowerCase("tr")+"\\"><span class=e title=\\""+(s.e||"")+"\\">"+(s.yeni?"<i>Yeni: </i>"+inp(s.a[0]):(s.e||""))+"</span>"+(s.yeni?s.a.slice(1):s.a).map(inp).join("")+"</div>";});g+="</div>";});' +
    'document.getElementById("govde").innerHTML=g;}' +
    'function ara(){var q=(document.getElementById("q")||{value:""}).value.toLocaleLowerCase("tr"),k=document.getElementById("kg");document.querySelectorAll(".st").forEach(function(d){d.style.display=d.dataset.e.indexOf(q)>=0&&(!k||!k.checked||d.dataset.k==="1")?"":"none";});}' +
    'function doldur(){if(!confirm("Rasyona göre sütunu, aynı ayın rasyon dosyasındaki baş başı miktarlarla güncellenecek. Eşleşmeyen malzemelere dokunulmaz. Devam edilsin mi?"))return;var r=document.getElementById("sonuc");r.style.color="#222";r.textContent="Rasyon dosyası okunuyor…";' +
    'google.script.run.withSuccessHandler(function(o){L=o.L;if(ak>=L.length)ak=0;ciz();r.textContent=o.mesaj;}).withFailureHandler(function(e){r.style.color="#b00020";r.textContent=e.message;}).rmRasyondanDoldur();}' +
    'function degis(i){if(document.querySelector("input.d")&&!confirm("Kaydedilmemiş değişiklikler var. Yine de grup değiştirilsin mi?"))return ciz();ak=+i;ciz();}' +
    'function kaydet(){var H=[],hata="";document.querySelectorAll("input.d").forEach(function(x){var v=x.value.trim(),t=x.dataset.t;if(t!=="m"&&v!==""){var n=Number(/,/.test(v)||/^-?\\d{1,3}(\\.\\d{3})+$/.test(v)?v.replace(/\\./g,"").replace(",","."):v);if(isNaN(n)){hata=v;return;}v=t==="y"?n/100:n;}H.push(x.dataset.s?[+x.dataset.r,+x.dataset.c,v,x.dataset.s]:[+x.dataset.r,+x.dataset.c,v]);});' +
    'var r=document.getElementById("sonuc");if(hata){r.style.color="#b00020";r.textContent="Sayı değil: "+hata;return;}if(!H.length){r.textContent="Değişiklik yok.";return;}' +
    'var b=document.getElementById("btn");b.disabled=true;r.style.color="#222";r.textContent="Kaydediliyor…";' +
    'google.script.run.withSuccessHandler(function(m){b.disabled=false;r.textContent=m;document.querySelectorAll("input.d").forEach(function(x){x.dataset.o=x.value;x.classList.remove("d");});})' +
    '.withFailureHandler(function(e){b.disabled=false;r.style.color="#b00020";r.textContent=e.message;})[E.fn||"rmKaydet"](L[ak].sayfa,H,TR);}ciz();if(L[ak].ara)ara();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(ek.genislik || 900).setHeight(640), baslik);
}
