// FaaliyetRaporu.gs — aylık "ÇİFTLİKLER <AY> <YIL> FAALİYET RAPORU" belgeleri (17.12.2026 kararı).
// Kaynak: ortak drive "HAYVANCILIK AYLIK RAPORLAR › FAALİYET RAPORLARI" klasörü ve alt klasörleri (yıl klasörleri).
// Okunan: çiftlik bazında doğum, ölüm, kesim (normal, zorunlu, inek-düve), aylık sağılan ortalama hayvan sayısı,
// üretilen ve satılan süt. Birleşik Panel'de SAP, günlük raporlar ve yem tüketimi dosyasıyla karşılaştırılır.
// KVKK: belge metni saklanmaz; yalnızca çiftlik ve ay bazında sayılar kaydedilir. Kişi adı yoktur.

var FR_KLASOR_ = '1xdtDuYgjEFpvQtRPUxbuG-OzCvMA2l7g';
var FR_DOSYA_ = 'faaliyet_raporu.json';
var FR_SURUM_ = 2;
var FR_ILK_YIL_ = 2025; // Daha eski yılların raporları okunmaz (17.12.2026 kararı).
var FR_AYLAR_ = ['ocak', 'şubat', 'mart', 'nisan', 'mayıs', 'haziran', 'temmuz', 'ağustos', 'eylül', 'ekim', 'kasım', 'aralık'];

/** Klasör ve alt klasörlerdeki faaliyet raporu belgeleri: [{id, ad, guncelleme}]. */
function frDosyalar_() {
  var l = [], kuyruk = [DriveApp.getFolderById(FR_KLASOR_)], n = 0;
  while (kuyruk.length && n++ < 50) {
    var k = kuyruk.shift(), fi = k.getFilesByType(MimeType.GOOGLE_DOCS), al = k.getFolders();
    while (fi.hasNext()) {
      var f = fi.next();
      var ad = kmKucuk_(f.getName());
      var yil = (ad.match(/20\d\d/) || [])[0];
      if (yil && +yil < FR_ILK_YIL_) continue;
      // Kopya belgeler ("… kopyası", "Copy of …") aynı ayı iki kez saydırmasın diye atlanır.
      if (/faaliyet raporu/i.test(ad) && !/kopyas[ıi]|copy of/i.test(ad)) l.push({ id: f.getId(), ad: f.getName(), guncelleme: f.getLastUpdated().getTime() });
    }
    while (al.hasNext()) {
      var a = al.next(), ay = (a.getName().match(/20\d\d/) || [])[0];
      if (!ay || +ay >= FR_ILK_YIL_) kuyruk.push(a); // eski yıl klasörlerine girilmez
    }
  }
  return l;
}

/** Belge adından yıl ve ay: "ÇİFTLİKLER EKİM 2026 FAALİYET RAPORU" → {yil: 2026, ay: 10}. */
function frDonem_(ad) {
  var k = kmKucuk_(ad), y = k.match(/(20\d{2})/), ay = 0;
  FR_AYLAR_.forEach(function (a, i) { if (k.indexOf(a) >= 0 && !ay) ay = i + 1; });
  return y && ay ? { yil: +y[1], ay: ay } : null;
}

function frCiftlik_(t) {
  var k = kmKucuk_(t).replace(/\s+/g, '');
  return /şekersüt|sekersut/.test(k) ? 'Şekersüt' : /pan-?gev|erentepe/.test(k) ? 'Pan-Gev' : /aslım|aslim/.test(k) ? 'Aslım' : null;
}

/** Düz metinden çiftlik × gösterge sayıları. */
function frCoz_(metin) {
  var sat = String(metin || '').split(/\r?\n/).map(function (s) { return s.trim(); }).filter(function (s) { return s; });
  var o = {};
  function c(ad) { return o[ad] || (o[ad] = {}); }
  function sayi(s) { return /^-?[\d.,]+$/.test(s) ? seSayi_(s) : null; }
  function bolum(bas, son) {
    var i = -1, j = sat.length;
    for (var a = 0; a < sat.length; a++) if (bas.test(kmKucuk_(sat[a]))) { i = a; break; }
    if (i < 0) return [];
    for (var b = i + 1; b < sat.length; b++) if (son.test(kmKucuk_(sat[b]))) { j = b; break; }
    return sat.slice(i + 1, j);
  }
  // Kesim tabloları: çiftlik adı, ardından sayı (ve ortalama karkas).
  function kesim(bas, son, alan) {
    var b = bolum(bas, son);
    for (var i = 0; i < b.length; i++) {
      var cf = frCiftlik_(b[i]);
      if (cf && i + 1 < b.length && sayi(b[i + 1]) !== null) c(cf)[alan] = sayi(b[i + 1]);
    }
  }
  kesim(/normal kesilen/, /zorunlu kesilen/, 'kesimNormal');
  kesim(/zorunlu kesilen/, /inek-?düve|ınek-?düve/, 'kesimZorunlu');
  kesim(/kesilen inek-?düve say/, /doğum ve ölüm/, 'kesimInekDuve');
  // Doğum ve ölümler: çiftlik adı, ardından doğum, toplam ölüm, besi, inek, düve, dana, buzağı, ithal dana ölümü.
  var d = bolum(/doğum ve ölüm/, /süt bilgileri/);
  for (var i = 0; i < d.length; i++) {
    var cf = frCiftlik_(d[i]);
    if (!cf) continue;
    var s = [];
    for (var j = i + 1; j < d.length && s.length < 8 && sayi(d[j]) !== null; j++) s.push(sayi(d[j]));
    if (s.length >= 2) { c(cf).dogum = s[0]; c(cf).olum = s[1]; }
  }
  // Süt bilgileri: başlık sırasıyla çiftlik sütunları (son sütun TOPLAM).
  var st = bolum(/süt bilgileri/, /tohumlama/), kol = [];
  for (var i = 0; i < st.length && sayi(st[i]) === null && !/aylık/.test(kmKucuk_(st[i])); i++) kol.push(frCiftlik_(st[i]));
  var etiket = { 'aylık satılan süt': 'satilanSut', 'aylık üretilen': 'uretilenSut', 'sağılan ort': 'sagilanOrt' };
  for (var i = 0; i < st.length; i++) {
    var k = kmKucuk_(st[i]).replace(/\s+/g, ' '), alan = null;
    Object.keys(etiket).forEach(function (e) { if (k.indexOf(e) >= 0) alan = etiket[e]; });
    if (!alan) continue;
    for (var j = 0; j < kol.length; j++) {
      var v = sayi(st[i + 1 + j] || '');
      if (kol[j] && v !== null) c(kol[j])[alan] = v;
    }
  }
  return o;
}

function faaliyetRaporuIsle_(yeniden) {
  var l = frDosyalar_();
  if (!l.length) return 'Faaliyet raporu bulunamadı.';
  var imza = l.map(function (f) { return f.id + ':' + f.guncelleme; }).sort().join(',') + ':s' + FR_SURUM_;
  var eski = kmJsonOku_(FR_DOSYA_, null);
  if (!yeniden && eski && eski.imza === imza) return 'Güncel (' + l.length + ' rapor).';
  var aylar = [], hatalar = [];
  l.forEach(function (f) {
    var dn = frDonem_(f.ad);
    if (!dn) { hatalar.push(f.ad + ': dönem adından okunamadı'); return; }
    try {
      var o = frCoz_(stMetin_(f.id));
      if (!Object.keys(o).length) throw new Error('tablo bulunamadı');
      aylar.push({ yil: dn.yil, ay: dn.ay, dosya: f.ad.trim(), ciftlikler: o });
    } catch (e) { hatalar.push(f.ad + ': ' + e); }
  });
  aylar.sort(function (a, b) { return a.yil * 12 + a.ay - (b.yil * 12 + b.ay); });
  kmJsonYaz_(FR_DOSYA_, { surum: FR_SURUM_, imza: imza, tarih: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"), aylar: aylar, hatalar: hatalar });
  return aylar.length + ' faaliyet raporu okundu.' + (hatalar.length ? ' Okunamayan: ' + hatalar.join('; ') : '');
}
