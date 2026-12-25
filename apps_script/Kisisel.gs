/**
 * Kişisel kayıtlar (yalnızca uygulama sahibi): Puantajım ve Aracım.
 * KVKK: Bu veriler hazır veriye ve paylaşımlara eklenmez; yalnızca sahibin anahtarıyla
 * doPost üzerinden okunur ve yazılır. Dosyalar sahibin kendi Drive'ındadır.
 */

var PJ_ANAHTAR = 'PUANTAJ_DOSYA';
var ARAC_ANAHTAR = 'ARACIM_DOSYA';
var ARAC_DOSYA_ADI = 'Aracım – Km ve Akaryakıt';

function kisisel_(g) {
  switch (g.tur) {
    case 'puantajOku': return puantajOku_(g);
    case 'puantajYaz': return puantajYaz_(g);
    case 'aracOku': return aracOku_();
    case 'aracKaydet': return aracKaydet_(g);
  }
  return { ok: false, hata: 'Bilinmeyen işlem.' };
}

// ---------------------------------------------------------------------------
// Puantajım

/**
 * Puantaj dosyası: sahibin kendisine ait, içinde PUANTAJ ve AYLIK ÖZET sayfaları bulunan,
 * adında "Puantaj" geçen en son düzenlenmiş tablo. Bulunan kimlik saklanır.
 */
function puantajDosyasi_() {
  var pr = PropertiesService.getScriptProperties();
  var id = pr.getProperty(PJ_ANAHTAR);
  if (id) {
    try { var ss = SpreadsheetApp.openById(id); if (ss.getSheetByName('PUANTAJ')) return ss; } catch (e) { /* yeniden ara */ }
  }
  var ben = Session.getEffectiveUser().getEmail();
  var it = DriveApp.searchFiles("title contains 'Puantaj' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
  var aday = null, zaman = 0;
  while (it.hasNext()) {
    var f = it.next();
    try { if (f.getOwner().getEmail() !== ben) continue; } catch (e) { continue; }
    var t = f.getLastUpdated().getTime();
    if (t <= zaman) continue;
    var s = SpreadsheetApp.openById(f.getId());
    if (s.getSheetByName('PUANTAJ') && s.getSheetByName('AYLIK ÖZET')) { aday = s; zaman = t; }
  }
  if (!aday) throw new Error('Puantaj dosyası bulunamadı (Drive\'ınızda PUANTAJ sayfalı, size ait bir tablo olmalı).');
  pr.setProperty(PJ_ANAHTAR, aday.getId());
  return aday;
}

/** Başlık satırına (2. satır) göre sütun numaraları. */
function pjSutunlar_(sh) {
  var bas = sh.getRange(2, 1, 1, sh.getLastColumn()).getDisplayValues()[0];
  var s = {};
  bas.forEach(function (b, i) { s[String(b).trim()] = i + 1; });
  var gerekli = ['TARİH', 'DURUM', 'GİRİŞ', 'ÇIKIŞ', 'İZİN TÜRÜ', 'BAŞLANGIÇ', 'BİTİŞ', 'İZİN SÜRESİ', 'ÇALIŞILAN SÜRE', 'EBA KAYDI', 'AÇIKLAMA', 'NOT'];
  gerekli.forEach(function (g) { if (!s[g]) throw new Error('Puantaj dosyasında "' + g + '" sütunu bulunamadı.'); });
  return s;
}

function pjSatir_(sh, s, no, tz) {
  var w = sh.getLastColumn();
  var r = sh.getRange(no, 1, 1, w);
  var d = r.getDisplayValues()[0], v = r.getValues()[0];
  var t = v[s['TARİH'] - 1];
  function al(ad) { return String(d[s[ad] - 1] || ''); }
  return {
    satir: no,
    tarih: t instanceof Date ? Utilities.formatDate(t, tz, 'yyyy-MM-dd') : '',
    durum: al('DURUM'), giris: al('GİRİŞ'), cikis: al('ÇIKIŞ'),
    tur: al('İZİN TÜRÜ'), bas: al('BAŞLANGIÇ'), bit: al('BİTİŞ'),
    izinSure: al('İZİN SÜRESİ'), calisilan: al('ÇALIŞILAN SÜRE'),
    eba: al('EBA KAYDI'), aciklama: al('AÇIKLAMA'), not: al('NOT')
  };
}

/**
 * Puantaj tablosunda gelecek ayın günleri yoksa ekler (saatlik görevden çağrılır). Tabloda yalnızca geçmiş aylar,
 * içinde bulunulan ay ve bir sonraki ay bulunur; sıralama tarihe göre azalan (güncel ay üstte, geçmiş aylar aşağıda; ay içi
 * dahil tarih azalan: en yeni gün en üstte). Yeni satırlar mevcut bir satırın biçimini, açılır listelerini ve giriş/çıkış formüllerini alır. AYLIK ÖZET'e
 * de ayın satırı eklenir. Kişisel veri eklenmez; yalnızca tarih satırları oluşturulur.
 */
function puantajAyEkle_() {
  var ss = puantajDosyasi_();
  var sh = ss.getSheetByName('PUANTAJ');
  var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  var son = sh.getLastRow();
  if (son < 3) return;
  var tarihler = sh.getRange(3, 1, son - 2, 1).getValues().map(function (r) { return r[0]; })
    .filter(function (t) { return t instanceof Date; });
  if (!tarihler.length) return;
  var enSon = new Date(Math.max.apply(null, tarihler));
  var bugun = new Date(Utilities.formatDate(new Date(), tz, 'yyyy/MM/dd'));
  var hedef = new Date(bugun.getFullYear(), bugun.getMonth() + 2, 0);
  var gunler = [];
  for (var t = new Date(enSon.getFullYear(), enSon.getMonth(), enSon.getDate() + 1); t <= hedef;
    t = new Date(t.getFullYear(), t.getMonth(), t.getDate() + 1)) gunler.push(t);
  if (!gunler.length) return;

  // Örnek satır: giriş formülü elle değiştirilmemiş ilk satır.
  var formuller = sh.getRange(3, 4, son - 2, 1).getFormulas();
  var ornek = 0;
  for (var i = 0; i < formuller.length && !ornek; i++) if (formuller[i][0]) ornek = i + 3;
  if (!ornek) return;
  var w = 13, n = gunler.length;
  sh.insertRowsAfter(son, n);
  // Dizi formülü sütunlarına (B, I, J, L) dokunulmaz; diğerleri örnek satırdan kopyalanıp içerikleri temizlenir.
  [[1, 1], [3, 8], [11, 11], [13, 13]].forEach(function (c) {
    sh.getRange(ornek, c[0], 1, c[1] - c[0] + 1).copyTo(sh.getRange(son + 1, c[0], n, c[1] - c[0] + 1));
  });
  [[3, 1], [6, 3], [11, 1], [13, 1]].forEach(function (c) { sh.getRange(son + 1, c[0], n, c[1]).clearContent(); });
  sh.getRange(son + 1, 1, n, 1).setValues(gunler.map(function (g) { return [g]; }));
  SpreadsheetApp.flush();
  var yeniSon = son + n;
  sh.getRange(3, 1, yeniSon - 2, 14).sort({ column: 1, ascending: false });

  var f = sh.getFilter();
  if (f) { f.remove(); sh.getRange(2, 1, yeniSon - 1, w).createFilter(); }
  sh.getSlicers().forEach(function (d) { d.setRange(sh.getRange(2, 1, yeniSon - 1, 14)); });

  // AYLIK ÖZET: eksik aylar TOPLAM satırının üstüne eklenir; toplamlar yeniden kapsanır.
  var oz = ss.getSheetByName('AYLIK ÖZET');
  if (!oz) return;
  var aylar = {};
  gunler.forEach(function (g) { aylar[g.getFullYear() * 12 + g.getMonth()] = 1; });
  Object.keys(aylar).map(Number).sort(function (a, b) { return a - b; }).forEach(function (k) {
    var a = oz.getRange(1, 1, oz.getLastRow(), 1).getValues();
    var top = 0, var_ = false;
    for (var r = 0; r < a.length; r++) {
      if (String(a[r][0]).trim() === 'TOPLAM') top = r + 1;
      if (a[r][0] instanceof Date && a[r][0].getFullYear() * 12 + a[r][0].getMonth() === k) var_ = true;
    }
    if (var_ || top < 3) return;
    oz.insertRowBefore(top);
    oz.getRange(top - 1, 1, 1, oz.getLastColumn()).copyTo(oz.getRange(top, 1, 1, oz.getLastColumn()));
    oz.getRange(top, 1).setValue(new Date(Math.floor(k / 12), k % 12, 1));
    var tr = oz.getRange(top + 1, 1, 1, oz.getLastColumn());
    tr.getFormulas()[0].forEach(function (x, j) {
      if (x) oz.getRange(top + 1, j + 1).setFormula(x.replace(/([A-Z]+)2:\1\d+/g, function (m, c) { return c + '2:' + c + top; }));
    });
  });
}

/** Bir ayın satırları ve aylık özet: g.ay = 'yyyy-MM'. */
function puantajOku_(g) {
  var ss = puantajDosyasi_();
  var sh = ss.getSheetByName('PUANTAJ');
  var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  var s = pjSutunlar_(sh);
  var son = sh.getLastRow();
  if (son < 3) return { ok: true, satirlar: [] };
  var tarihler = sh.getRange(3, s['TARİH'], son - 2, 1).getValues();
  var ay = String(g.ay || Utilities.formatDate(new Date(), tz, 'yyyy-MM'));
  var l = [];
  for (var i = 0; i < tarihler.length; i++) {
    var t = tarihler[i][0];
    if (!(t instanceof Date) || Utilities.formatDate(t, tz, 'yyyy-MM') !== ay) continue;
    l.push(pjSatir_(sh, s, i + 3, tz));
  }
  l.sort(function (a, b) { return a.tarih < b.tarih ? -1 : a.tarih > b.tarih ? 1 : 0; }); // tablo azalan sıralı; uygulama artan gösterir
  return { ok: true, ay: ay, satirlar: l, ozet: pjOzet_(ss, ay, tz) };
}

function pjOzet_(ss, ay, tz) {
  var sh = ss.getSheetByName('AYLIK ÖZET');
  if (!sh || sh.getLastRow() < 2) return null;
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getDisplayValues();
  var ham = sh.getRange(2, 1, sh.getLastRow() - 1, 1).getValues();
  for (var i = 0; i < ham.length; i++) {
    var t = ham[i][0];
    if (t instanceof Date && Utilities.formatDate(t, tz, 'yyyy-MM') === ay) {
      var o = {};
      v[0].forEach(function (b, j) { if (j > 0) o[String(b)] = v[i + 1][j]; });
      return o;
    }
  }
  return null;
}

/**
 * Bir günü yazar. Dosyadaki kurallar burada da uygulanır: izin türü yoksa saatler ve
 * (tam gün izin değilse) EBA kaydı silinir; izin türü varken Durum boşsa "Çalıştı" olur.
 */
function puantajYaz_(g) {
  var kilit = LockService.getUserLock(); // saatlik hazır veri işinin kilidini beklemez
  kilit.waitLock(30000);
  try {
    var ss = puantajDosyasi_();
    var sh = ss.getSheetByName('PUANTAJ');
    var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
    var s = pjSutunlar_(sh);
    var no = parseInt(g.satir, 10);
    if (!(no >= 3) || no > sh.getLastRow()) return { ok: false, hata: 'Gün bulunamadı; listeyi yenileyin.' };
    var t = sh.getRange(no, s['TARİH']).getValue();
    if (!(t instanceof Date) || Utilities.formatDate(t, tz, 'yyyy-MM-dd') !== String(g.tarih)) {
      return { ok: false, hata: 'Tablo bu arada değişmiş; listeyi yenileyip tekrar deneyin.' };
    }
    var tur = String(g.izinTuru || '').trim();
    var durum = String(g.durum || '').trim();
    var bas = tur ? String(g.bas || '').trim() : '';
    var bit = tur ? String(g.bit || '').trim() : '';
    var eba = String(g.eba || '').trim();
    if (!tur && durum !== 'İzin') eba = '';
    if (tur && !durum) durum = 'Çalıştı';
    sh.getRange(no, s['DURUM']).setValue(durum);
    sh.getRange(no, s['İZİN TÜRÜ']).setValue(tur);
    sh.getRange(no, s['BAŞLANGIÇ']).setNumberFormat('@').setValue(bas);
    sh.getRange(no, s['BİTİŞ']).setNumberFormat('@').setValue(bit);
    sh.getRange(no, s['EBA KAYDI']).setValue(eba);
    sh.getRange(no, s['NOT']).setValue(String(g.not || ''));
    SpreadsheetApp.flush();
    return { ok: true, satir: pjSatir_(sh, s, no, tz) };
  } finally {
    kilit.releaseLock();
  }
}

// ---------------------------------------------------------------------------
// Aracım

function aracDosyasi_() {
  var pr = PropertiesService.getScriptProperties();
  var id = pr.getProperty(ARAC_ANAHTAR);
  if (id) {
    try { return SpreadsheetApp.openById(id); } catch (e) { /* yeniden oluştur */ }
  }
  var it = DriveApp.searchFiles("title = '" + ARAC_DOSYA_ADI + "' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
  var ss = it.hasNext() ? SpreadsheetApp.openById(it.next().getId()) : SpreadsheetApp.create(ARAC_DOSYA_ADI);
  aracSayfalari_(ss);
  pr.setProperty(ARAC_ANAHTAR, ss.getId());
  return ss;
}

function aracSayfalari_(ss) {
  var tanim = [
    ['KİLOMETRE', ['TARİH SAAT', 'KİLOMETRE', 'SONRAKİ KULLANIM']],
    ['AKARYAKIT', ['TARİH', 'LİTRE', 'TUTAR (TL)', 'LİTRE FİYATI (TL)', 'KİLOMETRE', 'DEPO', 'TAHMİNİ SAYAÇ (KM)', 'YAKILAN (L)', 'GİDİLEN (KM)',
      'TÜKETİM (L/100 KM)', 'KAYNAK']],
    ['TRAFİK CEZALARI', ['CEZA TARİHİ', 'TEBLİĞ TARİHİ', 'İHLAL TÜRÜ', 'TUTAR (TL)', 'KULLANIM', 'ÖDEME TARİHİ', 'DURUM', 'ÖDENEN TUTAR (TL)']],
    ['BORDRO KESİNTİLERİ', ['AY', 'ARAÇ YAKIT KESİNTİSİ (TL)', 'TRAFİK CEZASI KESİNTİSİ (TL)', 'BİRİM FİYAT (TL/KM)',
      'ÖZEL KULLANIM (KM)', 'KARŞILIĞI AKARYAKIT (L)', 'DÖNEM BAŞLANGIÇ', 'DÖNEM BİTİŞ']],
    ['ARAÇ ŞİRKETTE', ['TARİH']],
    ['BİLDİRİMLER', ['BORDRO AYI', 'BİLDİRİM HAZIRLANMA TARİHİ']],
    ['AYARLAR', ['AYAR', 'DEĞER']],
    ['SÜRÜŞLER', ['BAŞLANGIÇ', 'BİTİŞ', 'MESAFE (KM)', 'ARAÇ']]
  ];
  tanim.forEach(function (t) {
    var sh = ss.getSheetByName(t[0]) || ss.insertSheet(t[0]);
    sh.getRange(1, 1, 1, t[1].length).setValues([t[1]]).setFontWeight('bold').setBackground('#1F7A4D').setFontColor('#FFFFFF');
    sh.setFrozenRows(1);
  });
  var eski = ss.getSheetByName('AYAR'); // önceki sürümün mesai ayarı; artık kullanılmıyor
  if (eski) ss.deleteSheet(eski);
  var ilk = ss.getSheetByName('Sayfa1') || ss.getSheetByName('Sheet1');
  if (ilk && ss.getSheets().length > 1) ss.deleteSheet(ilk);
}

function aracOku_() {
  var ss = aracDosyasi_();
  var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  function satirlar(ad, w) {
    var sh = ss.getSheetByName(ad);
    return sh && sh.getLastRow() > 1 ? sh.getRange(2, 1, sh.getLastRow() - 1, w).getValues() : [];
  }
  function iso(v) { return v instanceof Date ? Utilities.formatDate(v, tz, "yyyy-MM-dd'T'HH:mm:ss") : String(v); }
  var km = satirlar('KİLOMETRE', 3).filter(function (r) { return r[0] !== '' && r[1] !== ''; })
    .map(function (r) { return { z: iso(r[0]), km: Number(r[1]), o: r[2] === 'Özel' }; });
  var yakit = satirlar('AKARYAKIT', 6).filter(function (r) { return r[0] !== '' && r[1] !== ''; })
    .map(function (r) {
      var y = { t: iso(r[0]), l: Number(r[1]), tl: Number(r[2]), d: r[5] !== 'Kısmi' };
      if (r[4] !== '' && Number(r[4]) > 0) y.km = Number(r[4]);
      return y;
    });
  var ceza = satirlar('TRAFİK CEZALARI', 8).filter(function (r) { return r[0] !== '' && r[3] !== ''; })
    .map(function (r) {
      var c = { t: iso(r[0]), tb: iso(r[1] || r[0]), tr: String(r[2] || 'Diğer'), tl: Number(r[3]), o: r[4] === 'Özel' };
      if (r[5] !== '') c.od = iso(r[5]);
      if (r[6] === 'Bordrodan kesildi') c.b = true;
      if (r[7] !== '' && Number(r[7]) > 0) c.ot = Number(r[7]);
      return c;
    });
  function gun(x) { return x instanceof Date ? Utilities.formatDate(x, tz, 'yyyy-MM-dd') : undefined; }
  var bordro = satirlar('BORDRO KESİNTİLERİ', 8).filter(function (r) { return r[0] !== ''; })
    .map(function (r) { return { ay: r[0] instanceof Date ? Utilities.formatDate(r[0], tz, 'yyyy-MM') : String(r[0]), y: Number(r[1]) || 0, c: Number(r[2]) || 0, f: typeof r[3] === 'number' && r[3] > 0 ? r[3] : undefined, db: gun(r[6]), ds: gun(r[7]) }; });
  // Zaman Çizelgesi yolculukları: yalnızca saat ve mesafe (konum yok).
  var surus = satirlar('SÜRÜŞLER', 4).filter(function (r) { return r[0] !== '' && r[2] !== ''; })
    .map(function (r) { var x = { b: iso(r[0]), e: iso(r[1]), km: Number(r[2]) }; if (r[3] === 'Diğer') x.s = false; return x; });
  var sirkette = satirlar('ARAÇ ŞİRKETTE', 1).map(function (r) { return gun(r[0]); }).filter(function (x) { return x; });
  var bildirim = {};
  satirlar('BİLDİRİMLER', 2).forEach(function (r) {
    var ay = r[0] instanceof Date ? Utilities.formatDate(r[0], tz, 'yyyy-MM') : String(r[0]).replace("'", '');
    if (/^\d{4}-\d{2}$/.test(ay) && gun(r[1])) bildirim[ay] = gun(r[1]);
  });
  var sonuc = { ok: true, km: km, yakit: yakit, ceza: ceza, bordro: bordro, surus: surus, sirkette: sirkette, bildirim: bildirim };
  satirlar('AYARLAR', 2).forEach(function (r) {
    if (r[0] === 'ÖZEL KULLANIM BİRİM FİYATI (TL/KM)' && Number(r[1]) > 0) sonuc.kmFiyat = Number(r[1]);
    if (r[0] === 'TESLİM KİLOMETRESİ' && r[1] !== '') sonuc.teslimKm = Number(r[1]);
    if (r[0] === 'DEPO HACMİ (L)' && Number(r[1]) > 0) sonuc.depo = Number(r[1]);
  });
  return sonuc;
}

/** Telefondaki kayıtların tamamı dosyaya yazılır (dosya, telefonun yedeğidir). */
function aracKaydet_(g) {
  var kilit = LockService.getUserLock(); // saatlik hazır veri işinin kilidini beklemez
  kilit.waitLock(30000);
  try {
    var v = JSON.parse(String(g.veri || '{}'));
    var ss = aracDosyasi_();
    aracSayfalari_(ss);
    function zaman(s) { return new Date(String(s).replace(' ', 'T')); }
    function yaz(ad, satirlar, w, bicim) {
      var sh = ss.getSheetByName(ad);
      if (sh.getLastRow() > 1) sh.getRange(2, 1, sh.getLastRow() - 1, Math.max(w, sh.getLastColumn())).clearContent();
      if (!satirlar.length) return;
      var r = sh.getRange(2, 1, satirlar.length, w);
      r.setValues(satirlar);
      if (bicim) sh.getRange(2, 1, satirlar.length, 1).setNumberFormat(bicim);
    }
    yaz('KİLOMETRE', (v.km || []).map(function (k) { return [zaman(k.z), k.km, k.o ? 'Özel' : 'Görev']; }), 3, 'dd.MM.yyyy HH:mm');
    v.yakit = (v.yakit || []).slice().sort(function (a, b) { return zaman(a.t) - zaman(b.t); });
    yaz('AKARYAKIT', v.yakit.map(function (y) {
      return [zaman(y.t), y.l, y.tl, y.l > 0 ? Math.round(y.tl / y.l * 100) / 100 : '', y.km || '', y.d === false ? 'Kısmi' : 'Dolu'];
    }), 6, 'dd.MM.yyyy HH:mm');
    yaz('TRAFİK CEZALARI', (v.ceza || []).map(function (c) {
      return [zaman(c.t), zaman(c.tb || c.t), c.tr || 'Diğer', c.tl, c.o ? 'Özel' : 'Görev', c.od ? zaman(c.od) : '',
        c.od ? (c.b ? 'Bordrodan kesildi' : 'Ödendi') : 'Bekliyor', c.ot || ''];
    }), 8, 'dd.MM.yyyy');
    // Özel km = kesinti ÷ birim fiyat (aylık ya da genel); akaryakıt = kesinti ÷ o ayın ortalama litre fiyatı
    // (o ay alım yoksa tüm alımların ortalaması).
    function litreFiyati(ay) {
      var l = 0, t = 0, L = 0, T = 0;
      (v.yakit || []).forEach(function (y) {
        L += Number(y.l) || 0; T += Number(y.tl) || 0;
        if (String(y.t).slice(0, 7) === ay) { l += Number(y.l) || 0; t += Number(y.tl) || 0; }
      });
      return l > 0 ? t / l : (L > 0 ? T / L : 0);
    }
    function yuvarla(x) { return Math.round(x * 100) / 100; }
    yaz('SÜRÜŞLER', (v.surus || []).map(function (x) {
      return [zaman(x.b), zaman(x.e), Math.round(Number(x.km) * 100) / 100, x.s === false ? 'Diğer' : 'Şirket aracı'];
    }), 4, 'dd.MM.yyyy HH:mm');
    var sh = ss.getSheetByName('SÜRÜŞLER');
    if (sh.getLastRow() > 1) sh.getRange(2, 2, sh.getLastRow() - 1, 1).setNumberFormat('dd.MM.yyyy HH:mm');
    yaz('BORDRO KESİNTİLERİ', (v.bordro || []).map(function (b) {
      var f = Number(b.f) || Number(v.kmFiyat) || 0, lf = litreFiyati(b.ay), y = Number(b.y) || 0;
      return ["'" + b.ay, y, b.c || 0, b.f || (v.kmFiyat ? v.kmFiyat + ' (genel)' : ''),
        f > 0 && y > 0 ? yuvarla(y / f) : '', lf > 0 && y > 0 ? yuvarla(y / lf) : '',
        b.db ? zaman(b.db) : '', b.ds ? zaman(b.ds) : ''];
    }), 8);
    var bs = ss.getSheetByName('BORDRO KESİNTİLERİ');
    if (bs.getLastRow() > 1) bs.getRange(2, 7, bs.getLastRow() - 1, 2).setNumberFormat('dd.MM.yyyy');
    yaz('ARAÇ ŞİRKETTE', (v.sirkette || []).map(function (x) { return [zaman(x)]; }), 1, 'dd.MM.yyyy');
    yaz('BİLDİRİMLER', Object.keys(v.bildirim || {}).sort().map(function (k) { return ["'" + k, zaman(v.bildirim[k])]; }), 2);
    var bl = ss.getSheetByName('BİLDİRİMLER');
    if (bl.getLastRow() > 1) bl.getRange(2, 2, bl.getLastRow() - 1, 1).setNumberFormat('dd.MM.yyyy');
    var cs = ss.getSheetByName('TRAFİK CEZALARI');
    if (cs.getLastRow() > 1) cs.getRange(2, 2, cs.getLastRow() - 1, 1).setNumberFormat('dd.MM.yyyy');
    if (cs.getLastRow() > 1) cs.getRange(2, 6, cs.getLastRow() - 1, 1).setNumberFormat('dd.MM.yyyy');
    var ayar = [];
    if (v.kmFiyat) ayar.push(['ÖZEL KULLANIM BİRİM FİYATI (TL/KM)', v.kmFiyat]);
    if (v.teslimKm !== undefined && v.teslimKm !== null) ayar.push(['TESLİM KİLOMETRESİ', v.teslimKm]);
    if (v.depo) ayar.push(['DEPO HACMİ (L)', v.depo]);
    yaz('AYARLAR', ayar, 2);
    try { aracTahminiSayac_(ss, v); } catch (e) { /* tahmin yazılamazsa kayıt yine geçerli */ }
    try { aracPuantaj_(ss); } catch (e) { /* puantaj dosyası yoksa araç kaydı yine yazılır */ }
    return { ok: true };
  } finally {
    kilit.releaseLock();
  }
}


/**
 * Aracım dosyasına PUANTAJ sayfası: teslimden bugüne her günün puantaj durumu ve şirket kuralına göre
 * değerlendirmesi (hafta içi 06:00–19:30 mesai; hafta sonu, izin ve tatil özel; hafta sonu çalışma, nöbet ve
 * 19:30 sonrası çalışma şirkete bildirilecek görev).
 */
function aracPuantaj_(ss) {
  var pj = puantajDosyasi_();
  var sh = pj.getSheetByName('PUANTAJ');
  var tz = pj.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  var s = pjSutunlar_(sh);
  var son = sh.getLastRow();
  if (son < 3) return;
  var w = sh.getLastColumn();
  var v = sh.getRange(3, 1, son - 2, w).getValues(), d = sh.getRange(3, 1, son - 2, w).getDisplayValues();
  var bas = new Date(2026, 8, 29), bugun = new Date();
  var gunAd = ['Pazar', 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi'];
  function dk(x) { var m = String(x).match(/^(\d{1,2}):(\d{2})/); return m ? Number(m[1]) * 60 + Number(m[2]) : null; }
  function saat(x) { return ('0' + Math.floor(x / 60)).slice(-2) + ':' + ('0' + (x % 60)).slice(-2); }
  var MB = 6 * 60, MS = 19 * 60 + 30;
  var satirlar = [];
  for (var i = 0; i < v.length; i++) {
    var t = v[i][s['TARİH'] - 1];
    if (!(t instanceof Date) || t < bas || t > bugun) continue;
    var al = function (ad) { return String(d[i][s[ad] - 1] || '').trim(); };
    var durum = al('DURUM'), gi = al('GİRİŞ'), ci = al('ÇIKIŞ');
    var tur = al('İZİN TÜRÜ'), ib = al('BAŞLANGIÇ'), ie = al('BİTİŞ');
    var hs = t.getDay() === 0 || t.getDay() === 6;
    var izin = tur ? tur + (ib ? ' ' + ib.split(',').map(function (x, k) { return x.trim() + '–' + (ie.split(',')[k] || '').trim(); }).join(', ') : '') : '';
    var deg = '', bildir = '', ozelNot = '';
    if (['İzin', 'Rapor', 'Resmî tatil', 'H.T'].indexOf(durum) >= 0) {
      deg = 'Özel kullanım (' + durum + ')';
    } else if (durum === 'Çalıştı' || durum === 'Nöbet') {
      var g = dk(gi), c = dk(ci);
      var a = g === null ? MB : g, b = c === null ? MS : c;
      if (hs || durum === 'Nöbet') {
        deg = 'Görev (' + (durum === 'Nöbet' ? 'nöbet' : 'hafta sonu çalışma') + ')';
        bildir = (durum === 'Nöbet' ? 'Nöbet ' : 'Hafta sonu çalışma ') + saat(a) + '–' + saat(b);
      } else {
        deg = 'Mesai günü (06:00–19:30 görev)';
        var l = [];
        if (a < MB) l.push('Mesai öncesi çalışma ' + saat(a) + '–06:00');
        if (b > MS) l.push('Mesai sonrası çalışma 19:30–' + saat(b));
        bildir = l.join(', ');
      }
      if (izin && !(hs || durum === 'Nöbet')) {
        // İzin mesai başındaysa (08:30) özel kullanım 06:00'dan, mesai sonundaysa (18:00) 19:30'a kadar sayılır.
        var oz = [];
        ib.split(',').forEach(function (x, k) {
          var b0 = dk(x.trim()), e0 = dk((ie.split(',')[k] || '').trim());
          if (b0 === null || e0 === null || e0 <= b0) return;
          oz.push([b0 <= 510 ? MB : b0, e0 >= 1080 ? MS : e0]);
        });
        oz.sort(function (x, y) { return x[0] - y[0]; });
        var bir = [];
        oz.forEach(function (x) { if (bir.length && x[0] <= bir[bir.length - 1][1]) bir[bir.length - 1][1] = Math.max(bir[bir.length - 1][1], x[1]); else bir.push(x); });
        var gor = [], bas0 = MB;
        bir.forEach(function (x) { if (x[0] > bas0) gor.push([bas0, x[0]]); bas0 = Math.max(bas0, x[1]); });
        if (bas0 < MS) gor.push([bas0, MS]);
        function ara(l) { return l.map(function (x) { return saat(x[0]) + '–' + saat(x[1]); }).join(', '); }
        function sure(dkk) { var h = dkk / 60; return (h % 1 ? String(h).replace('.', ',') : h) + ' saat'; }
        deg = 'Saatlik izinli gün (' + (gor.length ? ara(gor) + ' görev' : 'görev yok') + ')';
        ozelNot = bir.length ? bir.map(function (x) { return saat(x[0]) + '–' + saat(x[1]) + ' (' + sure(x[1] - x[0]) + ')'; }).join(', ') : '';
      } else if (izin) {
        deg += '; saatlik izin özel';
      }
    } else {
      deg = hs ? 'Özel kullanım (hafta sonu)' : 'Mesai günü (puantaj girilmemiş)';
    }
    satirlar.push([t, gunAd[t.getDay()], durum, gi, ci, izin, deg, bildir, ozelNot]);
  }
  var hedef = ss.getSheetByName('PUANTAJ') || ss.insertSheet('PUANTAJ');
  var baslik = ['TARİH', 'GÜN', 'DURUM', 'GİRİŞ', 'ÇIKIŞ', 'İZİN', 'DEĞERLENDİRME', 'ŞİRKETE BİLDİRİLECEK ÇALIŞMA',
    'ÖZEL KULLANIM (SAATLİK İZİN)'];
  hedef.clearContents();
  hedef.getRange(1, 1, 1, baslik.length).setValues([baslik]).setFontWeight('bold').setBackground('#1F7A4D').setFontColor('#FFFFFF');
  hedef.setFrozenRows(1);
  if (!satirlar.length) return;
  satirlar.sort(function (a, b) { return b[0] - a[0]; }); // puantaj dosyasıyla aynı: en yeni gün en üstte
  hedef.getRange(2, 1, satirlar.length, baslik.length).setValues(satirlar);
  hedef.getRange(2, 1, satirlar.length, 1).setNumberFormat('dd.MM.yyyy');
  hedef.getRange(2, 4, satirlar.length, 2).setNumberFormat('@');
}


/**
 * AKARYAKIT sayfasına, sayacı girilmemiş alımlar için tahmini gösterge değeri (G sütunu).
 * İlk alım teslim deposudur; sonraki her dolum, önceki dolumdan beri yakılan yakıt kabul edilir. Son km okumasına
 * kadar yakılan yakıt, son dolumdan sonra geçen süre oranında tahmin edilir; sayaç değerleri bu yakıta orantılıdır.
 */
function aracTahminiSayac_(ss, v) {
  var sh = ss.getSheetByName('AKARYAKIT');
  var y = v.yakit || [], km = v.km || [];
  if (sh.getLastRow() > 1) sh.getRange(2, 7, sh.getLastRow() - 1, 5).clearContent().setFontStyle('normal');
  if (y.length < 2 || !km.length) return;
  function zaman(x) { return new Date(String(x).replace(' ', 'T')).getTime(); }
  var son = km.reduce(function (a, k) { return zaman(k.z) > zaman(a.z) ? k : a; });
  var teslim = Number(v.teslimKm) || 0, toplamKm = Number(son.km) - teslim;
  var C = [0];
  for (var i = 1; i < y.length; i++) C.push(C[i - 1] + (Number(y[i].l) || 0));
  var CL = C[C.length - 1];
  var t0 = zaman(y[0].t), tL = zaman(y[y.length - 1].t), tK = zaman(son.z);
  if (CL <= 0 || toplamKm <= 0 || tL <= t0 || tK < tL) return;
  var sonraki = CL * (tK - tL) / (tL - t0);
  var sonDolumKm = toplamKm * CL / (CL + sonraki);
  var deger = y.map(function (x, i) { return [x.km ? Number(x.km) : Math.round(teslim + C[i] / CL * sonDolumKm)]; });
  sh.getRange(2, 7, deger.length, 1).setValues(deger).setNumberFormat('#,##0').setFontStyle('italic');
  // Depo bazında: dolu depodan dolu depoya alınan litre o aralıkta yakılan yakıttır; km iki dolumun sayaç farkıdır.
  // İki dolumda da gösterge km'si girildiyse "Gösterge", değilse "Tahmini".
  var donem = y.map(function () { return ['', '', '', '']; }), onceki = 0;
  for (var j = 1; j < y.length; j++) {
    if (y[j].d === false) continue;
    var litre = 0;
    for (var k = onceki + 1; k <= j; k++) litre += Number(y[k].l) || 0;
    var git = deger[j][0] - deger[onceki][0];
    var gercek = (onceki === 0 ? (y[0].km || v.teslimKm != null) : y[onceki].km) && y[j].km;
    if (git > 0) donem[j] = [Math.round(litre * 100) / 100, git, Math.round(litre / git * 10000) / 100, gercek ? 'Gösterge' : 'Tahmini'];
    onceki = j;
  }
  sh.getRange(2, 8, donem.length, 4).setValues(donem);
  sh.getRange(2, 8, donem.length, 1).setNumberFormat('#,##0.00');
  sh.getRange(2, 9, donem.length, 1).setNumberFormat('#,##0');
  sh.getRange(2, 10, donem.length, 1).setNumberFormat('0.00');
  donem.forEach(function (x, i) { if (x[3] === 'Tahmini') sh.getRange(i + 2, 8, 1, 4).setFontStyle('italic'); });
}
