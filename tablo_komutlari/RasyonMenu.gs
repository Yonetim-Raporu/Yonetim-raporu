/**
 * Rasyon ve yem tüketimi dosyaları menüsü (şablonlar ve her ay kopyalanan dosyalar; çiftlik başına aynı kod).
 * - Rapor hazırla: aylık (bu dosya) ya da yıllık (aynı klasördeki o çiftliğin o yıla ait aylık dosyaları) raporu açılır pencerede.
 * - Yeni ay dosyasını oluştur: şablon (ya da bu ayın dosyası) kopyalanır, doğru adla aynı klasöre konur.
 * Dosyalar yalnızca okunur; kopya dışında hiçbir dosyaya yazılmaz, dışarıya veri gönderilmez.
 * GRUPLAR VE KÜPELER sayfası (küpe numaraları) okunmaz.
 */
var RM_AY_ = ['OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN', 'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK'];
var RM_YARDIMCI_ = ['Açıklama', 'HAMMADDE LİSTESİ', 'GRUP ÖZETİ', 'Listeler'];

function onOpen() {
  var b = rmBilgi_(SpreadsheetApp.getActiveSpreadsheet().getName());
  if (!b) return;
  SpreadsheetApp.getUi().createMenu(b.tur === 'RASYON' ? 'Rasyon İşlemleri' : 'Yem Tüketimi İşlemleri')
    .addItem('Rapor hazırla', 'rmRaporAc').addItem('Yeni ay dosyasını oluştur', 'rmYeniAyAc').addToUi();
}

/** Dosya adından çiftlik, tür, ay (0–11, şablonda -1) ve yıl. */
function rmBilgi_(ad) {
  var a = String(ad).toLocaleUpperCase('tr-TR').replace(/\s+/g, ' ').trim();
  var tur = /YEM TÜKETİM/.test(a) ? 'YEM TÜKETİMİ' : /RASYON/.test(a) ? 'RASYON' : '';
  if (!tur) return null;
  var y = (a.match(/(20\d\d)/) || [])[1], m = new RegExp('^(.+?) (' + RM_AY_.join('|') + ') AYI ').exec(a), s = /^(.+?) (RASYON|YEM TÜKETİMİ) ŞABLONU/.exec(a);
  return { tur: tur, yil: y ? +y : new Date().getFullYear(), ay: m ? RM_AY_.indexOf(m[2]) : -1, cf: (m ? m[1] : s ? s[1] : a.split(' ')[0]).trim(), sablon: !m };
}

function rmKlasor_() {
  var it = DriveApp.getFileById(SpreadsheetApp.getActiveSpreadsheet().getId()).getParents();
  if (!it.hasNext()) throw new Error('Dosyanın klasörü bulunamadı.');
  return it.next();
}

/** Klasördeki aynı çiftlik + türün aylık dosyaları: [{ay, dosya}] (ay sırasıyla). */
function rmAylikDosyalar_(b, yil) {
  var it = rmKlasor_().getFiles(), L = [];
  while (it.hasNext()) {
    var f = it.next(), x = rmBilgi_(f.getName());
    if (!x || x.sablon || x.tur !== b.tur || x.cf !== b.cf || x.yil !== yil || f.isTrashed()) continue;
    if (f.getMimeType() !== MimeType.GOOGLE_SHEETS) continue;
    L.push({ ay: x.ay, f: f });
  }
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
    '<div class="n">İşaretlenmezse boş şablon kopyalanır. Dosya bu klasöre "' + b.cf + ' &lt;AY&gt; AYI ' + b.tur + ' &lt;YIL&gt;" adıyla konur.</div>' +
    '<button id="btn" onclick="olustur()">Oluştur</button><div id="sonuc" class="n"></div>' +
    '<script>var V=' + veri + ';var s=document.getElementById("ay");V.ay.forEach(function(a,i){var o=document.createElement("option");o.value=i;o.textContent=a;s.appendChild(o);});' +
    's.value=V.s;document.getElementById("yil").value=V.y;if(!V.kaynak)document.getElementById("kk").style.display="none";' +
    'function olustur(){var b=document.getElementById("btn"),r=document.getElementById("sonuc");b.disabled=true;r.textContent="Oluşturuluyor…";' +
    'google.script.run.withSuccessHandler(function(m){r.innerHTML=m;}).withFailureHandler(function(e){b.disabled=false;r.style.color="#b00020";r.textContent=e.message;})' +
    '.rmYeniAy(+s.value,+document.getElementById("yil").value,document.getElementById("kaynak").checked);}</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(460).setHeight(330), 'Yeni ay dosyasını oluştur');
}

function rmYeniAy(ay, yil, buDosyadan) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), b = rmBilgi_(ss.getName()), kl = rmKlasor_();
  var ad = b.cf + ' ' + RM_AY_[ay] + ' AYI ' + b.tur + ' ' + yil;
  if (kl.getFilesByName(ad).hasNext()) throw new Error('"' + ad + '" bu klasörde zaten var.');
  var kaynak;
  if (buDosyadan && !b.sablon) kaynak = DriveApp.getFileById(ss.getId());
  else {
    var it = kl.getFiles();
    while (it.hasNext()) { var f = it.next(), x = rmBilgi_(f.getName()); if (x && x.sablon && x.tur === b.tur && x.cf === b.cf && x.yil === yil && !f.isTrashed()) { kaynak = f; break; } }
    if (!kaynak) throw new Error(b.cf + ' ' + b.tur + ' ŞABLONU ' + yil + ' bu klasörde bulunamadı.');
  }
  var yeni = kaynak.makeCopy(ad, kl), ys = SpreadsheetApp.openById(yeni.getId());
  var rt = ys.getSheetByName('RASYON TÜKETİM');
  if (rt) rt.getRange('B1').setValue(new Date(yil, ay, 1));
  return 'Oluşturuldu: <a href="' + ys.getUrl() + '" target="_blank">' + ad + '</a>';
}

/* ---------- Rapor ---------- */
function rmRaporAc() {
  var b = rmBilgi_(SpreadsheetApp.getActiveSpreadsheet().getName());
  var veri = JSON.stringify({ y: b.yil, ay: b.ay, sablon: b.sablon, ad: RM_AY_ });
  var html = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold;font-size:12px}select,input{width:100%;padding:5px;box-sizing:border-box}' +
    'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}.n{color:#555;font-size:12px;margin-top:6px}</style>' +
    '<label>Rapor türü</label><select id="tur"><option value="ay">Aylık (bu dosya)</option><option value="yil">Yıllık (klasördeki aylık dosyalar)</option></select>' +
    '<label>Yıl</label><input id="yil" type="number">' +
    '<div class="n">Yıllık raporda bu klasördeki aynı çiftliğin seçilen yıla ait aylık dosyaları ay ay okunur. Rapor ayrı pencerede açılır; dosyada sekme oluşturmaz.</div>' +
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
    if (b.tur === 'RASYON') rmRasyonAylik_(R, rmRasyonOku_(ss), gun); else rmYemAylik_(R, rmYemOku_(ss));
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
function rmRasyonOku_(ss) {
  var gruplar = [], eksik = {};
  var hl = ss.getSheetByName('HAMMADDE LİSTESİ'), fiyat = {};
  if (hl && hl.getLastRow() > 1) hl.getRange(2, 1, hl.getLastRow() - 1, 6).getValues().forEach(function (r) {
    var a = rmMetin_(r[0]); if (!a) return; fiyat[a] = { f: rmSayi_(r[3]), km: r[4] === '' ? null : rmSayi_(r[4]), hp: r[5] === '' ? null : rmSayi_(r[5]) };
  });
  ss.getSheets().forEach(function (sh) {
    if (RM_YARDIMCI_.indexOf(sh.getName()) >= 0 || sh.getLastRow() < 5) return;
    var v = sh.getRange(1, 1, sh.getLastRow(), Math.max(sh.getLastColumn(), 13)).getValues();
    var h = -1; for (var i = 0; i < Math.min(v.length, 6); i++) if (rmMetin_(v[i][0]) === 'Hammaddeler') { h = i; break; }
    if (h < 0) return;
    var bas = v[h].map(rmMetin_), cM = bas.indexOf('Miktar'), cK = bas.indexOf('YENİ RASYON FİYAT'), cKM = bas.indexOf('KM'), cHP = bas.indexOf('CP');
    var t = -1; for (i = h + 1; i < v.length; i++) if (rmMetin_(v[i][0]) === 'Toplam') { t = i; break; }
    if (t < 0) return;
    var hs = -1; for (i = t + 1; i < v.length; i++) if (rmMetin_(v[i][0]) === 'TOPLAM') { hs = i; break; }
    var g = { ad: rmMetin_(v[0][0]) || sh.getName(), ogun: rmSayi_(v[0][5]), hayvan: hs >= 0 ? rmSayi_(v[hs][1]) : 0,
      kg: rmSayi_(v[t][cM]), tl: cK >= 0 ? rmSayi_(v[t][cK]) : 0, km: cKM >= 0 ? rmSayi_(v[t][cKM]) : 0, hp: cHP >= 0 ? rmSayi_(v[t][cHP]) : 0, kalem: [] };
    for (i = h + 1; i < t; i++) {
      var ad = rmMetin_(v[i][0]), m = rmSayi_(v[i][cM]);
      if (!ad || !m) continue;
      g.kalem.push({ ad: ad, kg: m, tl: cK >= 0 ? rmSayi_(v[i][cK]) : 0 });
      var fz = fiyat[ad];
      if (!fz || !fz.f) eksik[ad] = (eksik[ad] || []).concat('fiyat');
      if (fz && fz.km === null) eksik[ad] = (eksik[ad] || []).concat('KM');
      if (fz && fz.hp === null) eksik[ad] = (eksik[ad] || []).concat('HP');
    }
    gruplar.push(g);
  });
  return { g: gruplar, eksik: eksik };
}

function rmRasyonAylik_(R, d, gun) {
  var topH = 0, topGunKg = 0, topGunTl = 0;
  d.g.forEach(function (g) { topH += g.hayvan; topGunKg += g.kg * g.hayvan; topGunTl += g.tl * g.hayvan; });
  R.bolum('ÖZET');
  R.tablo(['Gösterge', 'Değer']);
  [['Hayvan sayısı', topH], ['Günlük toplam yem (kg)', rmYuv_(topGunKg)], ['Aylık toplam yem (ton)', rmYuv_(topGunKg * gun / 1000, 1)],
   ['Günlük yem maliyeti (₺)', rmYuv_(topGunTl)], ['Aylık yem maliyeti (₺)', rmYuv_(topGunTl * gun)], ['Baş başı günlük maliyet (₺)', topH ? rmYuv_(topGunTl / topH, 2) : 0]].forEach(function (x) { R.satir(x); });
  R.bolum('GRUPLAR');
  R.tablo(['Grup', 'Öğün', 'Hayvan', 'Baş başı kg', 'KM kg / baş', 'HP / KM (%)', 'Baş başı ₺ / gün', 'Günlük ₺', 'Aylık ₺']);
  d.g.forEach(function (g) {
    R.satir([g.ad, g.ogun, g.hayvan, rmYuv_(g.kg, 2), rmYuv_(g.km, 2), g.km ? rmYuv_(g.hp / g.km * 100, 1) : '', rmYuv_(g.tl, 2), rmYuv_(g.tl * g.hayvan), rmYuv_(g.tl * g.hayvan * gun)]);
  });
  var hm = {};
  d.g.forEach(function (g) { g.kalem.forEach(function (k) { var x = hm[k.ad] = hm[k.ad] || { kg: 0, tl: 0 }; x.kg += k.kg * g.hayvan; x.tl += k.tl * g.hayvan; }); });
  R.bolum('HAMMADDE İHTİYACI');
  R.tablo(['Hammadde', 'Günlük kg', 'Aylık kg', 'Aylık ton', 'Aylık tutar (₺)', 'Payı (%)']);
  Object.keys(hm).sort(function (a, c) { return hm[c].kg - hm[a].kg; }).forEach(function (k) {
    R.satir([k, rmYuv_(hm[k].kg), rmYuv_(hm[k].kg * gun), rmYuv_(hm[k].kg * gun / 1000, 2), rmYuv_(hm[k].tl * gun), topGunTl ? rmYuv_(hm[k].tl / topGunTl * 100, 1) : '']);
  });
  if (!Object.keys(hm).length) R.not('Grup sayfalarında miktar girilmemiş.');
  var e = Object.keys(d.eksik);
  if (e.length) { R.bolum('KONTROL – EKSİK BİLGİ'); R.tablo(['Hammadde', 'Eksik']); e.forEach(function (k) { R.satir([k, d.eksik[k].filter(function (x, i, a) { return a.indexOf(x) === i; }).join(', ') + ' (HAMMADDE LİSTESİ)']); }); }
  var hs = d.g.filter(function (g) { return g.kg && !g.hayvan; });
  if (hs.length) { if (!e.length) R.bolum('KONTROL – EKSİK BİLGİ'); R.not('Rasyonu girilmiş ama hayvan sayısı yazılmamış gruplar: ' + hs.map(function (g) { return g.ad; }).join(', ') + '.'); }
}

function rmRasyonYillik_(R, L, yil) {
  var ayl = [], hmY = {};
  L.forEach(function (x) {
    var d = rmRasyonOku_(SpreadsheetApp.openById(x.f.getId())), gun = new Date(yil, x.ay + 1, 0).getDate(), H = 0, kg = 0, tl = 0;
    d.g.forEach(function (g) { H += g.hayvan; kg += g.kg * g.hayvan; tl += g.tl * g.hayvan;
      g.kalem.forEach(function (k) { var h = hmY[k.ad] = hmY[k.ad] || { kg: 0, tl: 0, ay: {} }; h.kg += k.kg * g.hayvan * gun; h.tl += k.tl * g.hayvan * gun; h.ay[x.ay] = (h.ay[x.ay] || 0) + k.kg * g.hayvan * gun; }); });
    ayl.push([RM_AY_[x.ay], H, rmYuv_(kg), rmYuv_(kg * gun / 1000, 1), rmYuv_(tl * gun), H ? rmYuv_(tl / H, 2) : 0, H ? rmYuv_(kg / H, 2) : 0]);
  });
  R.bolum('AY AY ÖZET');
  R.tablo(['Ay', 'Hayvan', 'Günlük yem (kg)', 'Aylık yem (ton)', 'Aylık maliyet (₺)', 'Baş başı ₺ / gün', 'Baş başı kg / gün']);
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
