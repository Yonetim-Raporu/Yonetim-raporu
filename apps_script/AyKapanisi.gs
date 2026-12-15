// AyKapanisi.gs — ESK (Taşağıl) ay kapanışı: kapanan ayın ESK_Aylık satırını kaynak tablolardan yazar.
//
// Kaynaklar (yalnızca okunur):
//   • TAŞAĞIL -ESK MALİYET TABLOSU (<AY> <YIL> sayfası): günlük kesim, ölüm, ahırda kalan; birim fiyat
//   • TAŞAĞIL-ESK İTHAL ÖLÜM / KESİM <AY> <YIL> › ÖLÜM: ölen sayısı (dosya yoksa maliyet tablosu)
//   • TAŞAĞIL - ESK SAP BALYASI TÜKETİMİ (<AY> <YIL> sayfası): tüketilen sap kg
//   • Esk çalışma › Gelir Tablosuna Göre.: aylık SMM ve faaliyet gideri
//   • ESK_Bilgi: kira bedeli, sap balyası satış fiyatı ve maliyeti (Fiyat / Alım satırları)
// Kurallar:
//   • Yalnızca kapanmış aylar (önceki iki ay); günlük satırları ayın son gününe ulaşmamış ay yazılmaz.
//   • Satır yoksa eklenir; 'Gerçek' satırlara dokunulmaz. 'Tahmini' satırda farklı çıkan değerler güncellenir,
//     eski değer Not sütununa eklenir.
//   • Gelen hayvan: ahırda kalan sayısındaki günlük artış + o gün çıkanlar (kesim, ölüm).
//   • İşletme gideri: Esk çalışma SMM + faaliyet gideri; yoksa son üç 'Gerçek' ayın ortalaması (Tahmini).
//   • Kâr/Zarar = bakım geliri + kira − işletme gideri (sap balyası marjı eklenmez).
// KVKK: kartela, araç, kantar fişi, küpe ve açıklama sütunları okunmaz; yalnızca sayılar yazılır.

var AK_AYLAR_ = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
var AK_KALEMLER_ = ['Gelen hayvan', 'Bakılan hayvan-gün', 'Ort. baş/gün', 'Panagro kesim', 'Dış kesim', 'Ölen',
  'Bakım geliri', 'Kira geliri', 'Sap balyası satışı', 'Sap maliyeti', 'İşletme gideri', 'Kâr/Zarar'];

/** Zamanlanmış iş: önceki iki ayı kapatır. */
function akEskKapanis_() {
  var bugun = new Date(), y = Number(Utilities.formatDate(bugun, TZ_, 'yyyy')), m = Number(Utilities.formatDate(bugun, TZ_, 'M'));
  var sonuc = [];
  for (var k = 2; k >= 1; k--) {
    var ay = m - k, yil = y;
    if (ay < 1) { ay += 12; yil--; }
    try { sonuc.push(akEskAy_(yil, ay)); } catch (e) { sonuc.push(AK_AYLAR_[ay - 1] + ' ' + yil + ': hata – ' + e); }
  }
  return sonuc.join(' ');
}

/** Bir ayın ESK_Aylık satırını hesaplar ve yazar; yapılanı tek cümleyle döner. */
function akEskAy_(yil, ay) {
  var ad = AK_AYLAR_[ay - 1] + ' ' + yil;
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(SAYFALAR.eskAylik);
  if (!sh) return ad + ': ESK_Aylık sayfası yok.';
  var tablo = sh.getDataRange().getValues(), satir = -1;
  for (var i = 1; i < tablo.length; i++) if (String(tablo[i][0]).trim() === ad) { satir = i; break; }
  var durum = satir >= 0 ? String(tablo[satir][13]).trim() : '';
  if (durum === 'Gerçek') return ad + ': gerçekleşen satır, dokunulmadı.';

  var h = akEskHesap_(yil, ay, tablo);
  if (h.eksik) return ad + ': ' + h.eksik;
  var tarih = Utilities.formatDate(new Date(), TZ_, 'dd.MM.yyyy');

  if (satir < 0) {
    // Önceki ayın satırının altına eklenir (sayfa sırası korunur); bulunamazsa sona.
    var onceki = AK_AYLAR_[(ay + 10) % 12] + ' ' + (ay === 1 ? yil - 1 : yil), yer = -1;
    for (var j = 1; j < tablo.length; j++) if (String(tablo[j][0]).trim() === onceki) yer = j;
    var yeni = [[ad].concat(h.degerler).concat(['Tahmini', 'Sunucu ay kapanışı (' + tarih + '). ' + h.not])];
    if (yer < 0) sh.appendRow(yeni[0]);
    else { sh.insertRowAfter(yer + 1); sh.getRange(yer + 2, 1, 1, 15).setValues(yeni); }
    return ad + ': satır eklendi.';
  }
  var eski = tablo[satir], degisen = [];
  h.degerler.forEach(function (v, j) {
    if (v === '') return;  // kaynağı bulunamayan kalem mevcut değeri korur
    var e = eskTrSayi_(eski[j + 1]);
    if (e !== null && Math.abs(e - v) < 1) return;
    sh.getRange(satir + 1, j + 2).setValue(v);
    degisen.push(AK_KALEMLER_[j] + ' ' + (e === null ? '–' : e) + ' → ' + v);
  });
  if (!degisen.length) return ad + ': kaynaklarla aynı, değişiklik yok.';
  if (durum !== 'Tahmini') sh.getRange(satir + 1, 14).setValue('Tahmini');
  sh.getRange(satir + 1, 15).setValue(String(eski[14] || '') + ' | Sunucu ' + tarih + ': ' + degisen.join(', ') + '. ' + h.not);
  return ad + ': ' + degisen.length + ' kalem güncellendi.';
}

/** {degerler:[12 sayı ya da ''], not} ya da {eksik: neden}. tablo: ESK_Aylık değerleri (gider ortalaması için). */
function akEskHesap_(yil, ay, tablo) {
  var gunSay = new Date(yil, ay, 0).getDate();
  var m = akMaliyetAyi_(yil, ay);
  if (!m) return { eksik: 'maliyet tablosunda ay sayfası yok.' };
  if (m.sonGun < gunSay) return { eksik: 'maliyet tablosu ' + m.sonGun + '. güne kadar dolu; ay tamamlanınca yazılır.' };
  var notlar = [];

  var olen = akOlumSayisi_(yil, ay);
  if (olen === null) { olen = m.padok + m.yolda; notlar.push('ölen maliyet tablosundan'); }
  else if (olen !== m.padok + m.yolda) notlar.push('ölen ölüm listesinden (maliyet tablosunda ' + (m.padok + m.yolda) + ')');

  var bilgi = akEskBilgi_();
  var bakim = m.birimFiyat ? Math.round(m.hayvanGun * m.birimFiyat) : '';
  if (bakim === '') notlar.push('birim fiyat bulunamadı');
  var kira = bilgi.kira !== null ? bilgi.kira : '';

  var sapKg = akSapKg_(yil, ay), sapSatis = '', sapMal = '';
  if (sapKg === null) notlar.push('sap tüketim sayfası yok');
  else if (bilgi.sapFiyat === null || bilgi.sapMaliyet === null) notlar.push('sap fiyatı ESK_Bilgi\'de bulunamadı');
  else {
    sapSatis = Math.round(sapKg * bilgi.sapFiyat); sapMal = Math.round(sapKg * bilgi.sapMaliyet);
    notlar.push('sap ' + sapKg + ' kg × ' + bilgi.sapFiyat + ' TL (hesap)');
  }

  var gider = '', g = (eskEk_().gelir || []).filter(function (x) { return x.yil === yil && x.ay === ay && x.smm; })[0];
  if (g) { gider = Math.round(g.smm + (g.faaliyet || 0)); notlar.push('gider Esk çalışma SMM + faaliyet gideri'); }
  else {
    var ort = akGercekGiderOrt_(tablo, yil, ay);
    if (ort) { gider = ort.deger; notlar.push('gider ' + ort.aylar + ' gerçekleşen ortalaması (tahmini)'); }
  }
  var kz = bakim !== '' && kira !== '' && gider !== '' ? bakim + kira - gider : '';

  return {
    degerler: [m.gelen, m.hayvanGun, Math.round(m.hayvanGun / gunSay), m.panagro, m.sehir, olen, bakim, kira, sapSatis, sapMal, gider, kz],
    not: notlar.join('; ') + '.'
  };
}

/** Maliyet tablosunun ay sayfası: günlük satırlardan toplamlar ve gelen hayvan. */
function akMaliyetAyi_(yil, ay) {
  var ss = SpreadsheetApp.openById(ESK_KAYNAK_.maliyet);
  function sayfa(y, a) {
    var ad = ESK_AYLAR_[a - 1] + ' ' + y;
    return ss.getSheets().filter(function (s) { return s.getName().trim().toLocaleUpperCase('tr') === ad; })[0] || null;
  }
  function oku(s, y, a) {
    var d = s.getDataRange().getDisplayValues(), gunler = [], fiyat = null;
    d.forEach(function (r) {
      var t = eskTarih_(r[1]);
      if (t && t.yil === y && t.ay === a && String(r[0]).trim() !== '') {
        gunler.push({ gun: t.gun, panagro: eskTrSayi_(r[2]) || 0, yolda: eskTrSayi_(r[3]) || 0, sehir: eskTrSayi_(r[4]) || 0,
          padok: eskTrSayi_(r[5]) || 0, kalan: eskTrSayi_(r[6]) });
      }
    });
    // Birim fiyat: başlık satırındaki (2. satır) ₺ değeri; maliyet tablosu okuyucusuyla aynı kural.
    (d[1] || []).forEach(function (x) { var n = eskTrSayi_(x); if (fiyat === null && /₺/.test(String(x)) && n) fiyat = n; });
    gunler.sort(function (a, b) { return a.gun - b.gun; });
    return { gunler: gunler, fiyat: fiyat };
  }
  var s = sayfa(yil, ay);
  if (!s) return null;
  var o = oku(s, yil, ay), g = o.gunler;
  if (!g.length) return null;
  var oy = ay === 1 ? yil - 1 : yil, oa = ay === 1 ? 12 : ay - 1, os = sayfa(oy, oa), onceki = null;
  if (os) { var og = oku(os, oy, oa).gunler; if (og.length) onceki = og[og.length - 1].kalan; }
  var r = { sonGun: g[g.length - 1].gun, birimFiyat: o.fiyat, gelen: 0, hayvanGun: 0, panagro: 0, sehir: 0, padok: 0, yolda: 0 };
  g.forEach(function (x, i) {
    var dun = i ? g[i - 1].kalan : onceki;
    r.hayvanGun += x.kalan || 0; r.panagro += x.panagro; r.sehir += x.sehir; r.padok += x.padok; r.yolda += x.yolda;
    if (dun !== null && x.kalan !== null) r.gelen += Math.max(0, x.kalan - dun + x.panagro + x.yolda + x.sehir + x.padok);
  });
  return r;
}

/** Ayın ithal ölüm listesindeki ölüm sayısı; dosya yoksa null. */
function akOlumSayisi_(yil, ay) {
  var l = (eskEk_().olum || []).filter(function (x) { return x.yil === yil && x.ay === ay; });
  return l.length ? l[0].adet : null;
}

/** Sap balyası tüketim tablolarında ayın sayfasındaki net kg toplamı; sayfa yoksa null. */
function akSapKg_(yil, ay) {
  var ad = ESK_AYLAR_[ay - 1] + ' ' + yil, kg = null;
  eskTablolar_("title contains 'SAP BALYASI TÜKETİMİ' and trashed = false", [], /SAP BALYASI TÜKETİMİ/i).forEach(function (f) {
    SpreadsheetApp.open(f).getSheets().forEach(function (s) {
      if (s.getName().trim().toLocaleUpperCase('tr') !== ad) return;
      var d = s.getDataRange().getDisplayValues();
      var c = eskSutunlar_(d, { tarih: /TARİH/, kg: /NET.*TONAJ/ });
      if (!c) return;
      for (var i = c._bas + 1; i < d.length; i++) {
        var t = eskTarih_(d[i][c.tarih]), v = eskTrSayi_(d[i][c.kg]);
        if (!t || t.yil !== yil || t.ay !== ay || !v) continue;
        kg = (kg || 0) + v;
      }
      if (kg === null) kg = 0;
    });
  });
  return kg;
}

/** ESK_Bilgi'den kira bedeli ile sap balyası satış fiyatı ve maliyeti (TL). Bulunamayan null. */
function akEskBilgi_() {
  var o = { kira: null, sapFiyat: null, sapMaliyet: null };
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(SAYFALAR.eskBilgi);
  if (!sh) return o;
  sh.getDataRange().getDisplayValues().forEach(function (r) {
    var b = String(r[1]).trim(), d = String(r[2]);
    if (r[0] === 'Fiyat' && /^İşletme kira bedeli$/i.test(b)) { var k = d.match(/([\d.]+(?:,\d+)?)\s*TL/); if (k) o.kira = eskTrSayi_(k[1]); }
    if (r[0] === 'Alım' && /^Sap balyası \(Panagro → ESK satış\)$/.test(b)) {
      var f = d.match(/([\d]+(?:,\d+)?)\s*TL\/kg\s*\(sonrası\)/), mm = d.match(/maliyet\s*([\d]+(?:,\d+)?)\s*TL\/kg/);
      if (f) o.sapFiyat = eskTrSayi_(f[1]);
      if (mm) o.sapMaliyet = eskTrSayi_(mm[1]);
    }
  });
  return o;
}

/** Hedef aydan önceki son üç 'Gerçek' ayın işletme gideri ortalaması: {deger, aylar} ya da null. */
function akGercekGiderOrt_(tablo, yil, ay) {
  var hedef = yil * 12 + ay, l = [];
  tablo.slice(1).forEach(function (r) {
    var p = String(r[0]).trim().split(/\s+/), a = AK_AYLAR_.indexOf(p[0]) + 1, y = Number(p[1]), g = eskTrSayi_(r[11]);
    if (!a || !y || String(r[13]).trim() !== 'Gerçek' || g === null || y * 12 + a >= hedef) return;
    l.push({ s: y * 12 + a, g: g, ad: AK_AYLAR_[a - 1].slice(0, 3) });
  });
  l.sort(function (a, b) { return b.s - a.s; });
  l = l.slice(0, 3);
  if (l.length < 3) return null;
  return { deger: Math.round((l[0].g + l[1].g + l[2].g) / 3), aylar: l[2].ad + '–' + l[0].ad };
}
