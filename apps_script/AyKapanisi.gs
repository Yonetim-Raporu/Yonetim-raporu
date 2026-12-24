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
//   • 'Gerçek' satırların yalnızca işletme gideri ve kâr/zararı, Esk çalışma dosyasındaki ay eksiksizse dosyadan güncellenir (akEskDosya_).
//   • Satır yoksa eklenir; 'Gerçek' satırlara ay kapanışı dokunmaz. 'Tahmini' satırda farklı çıkan değerler güncellenir,
//     eski değer Not sütununa eklenir.
//   • Gelen hayvan: ahırda kalan sayısındaki günlük artış + o gün çıkanlar (kesim, ölüm).
//   • İşletme gideri: Esk çalışma SMM + faaliyet gideri (faaliyet gideri boşsa son üç 'Gerçek' ayın ortalaması); SMM yoksa son üç 'Gerçek' ayın ortalaması (Tahmini).
//   • Kâr/Zarar = bakım geliri + kira − işletme gideri (sap balyası marjı eklenmez).
// KVKK: kartela, araç, kantar fişi, küpe ve açıklama sütunları okunmaz; yalnızca sayılar yazılır.

var AK_AYLAR_ = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
var AK_KALEMLER_ = ['Gelen hayvan', 'Bakılan hayvan-gün', 'Ort. baş/gün', 'Panagro kesim', 'Dış kesim', 'Ölen',
  'Bakım geliri', 'Kira geliri', 'Sap balyası satışı', 'Sap maliyeti', 'İşletme gideri', 'Kâr/Zarar'];

/** Ay hücresi: sayfa "Ekim 2026" metnini tarihe çevirmiş olabilir (16.12.2026: eşleşmediği için satır her çalışmada yeniden ekleniyordu). */
function akAyAdi_(v) {
  if (Object.prototype.toString.call(v) === '[object Date]' && !isNaN(v.getTime())) return AK_AYLAR_[v.getMonth()] + ' ' + v.getFullYear();
  return String(v == null ? '' : v).trim();
}

/** Mali Raporlar gelir verisinden ayın ESK hayvan bakım hizmeti faturası: {hg, tutar} ya da null (fatura teyidi). */
function akEskFatura_(yil, ay) {
  var m = maliVeri_(), l = m && m.gelirGider && m.gelirGider.gelir || [], hg = 0, t = 0, n = 0;
  l.forEach(function (r) { if (r[0] === yil && r[1] === ay && r[3] === 'ESK hayvan bakım hizmeti') { hg += r[6] || 0; t += r[7] || 0; n++; } });
  return n ? { hg: Math.round(hg), tutar: Math.round(t) } : null;
}

/** Zamanlanmış iş: önceki iki ayı kapatır. */
function akEskKapanis_() {
  var bugun = new Date(), y = Number(Utilities.formatDate(bugun, TZ_, 'yyyy')), m = Number(Utilities.formatDate(bugun, TZ_, 'M'));
  var sonuc = [];
  for (var k = 2; k >= 1; k--) {
    var ay = m - k, yil = y;
    if (ay < 1) { ay += 12; yil--; }
    try { sonuc.push(akEskAy_(yil, ay)); } catch (e) { sonuc.push(AK_AYLAR_[ay - 1] + ' ' + yil + ': hata – ' + e); }
  }
  try { sonuc.push(akEskDosya_()); } catch (e) { sonuc.push('Esk çalışma karşılaştırması: hata – ' + e); }
  return sonuc.join(' ');
}

/** 'Gerçek' ayların işletme gideri ve kâr/zararını Esk çalışma › Gelir Tablosuna Göre. ile eşler. Faaliyet ya da finansman
 *  gideri boş olan veya bakım geliri faturadan %2'den fazla sapan ay aktarılmaz, nedeni bildirilir. */
function akEskDosya_() {
  var sh = anaTablo_().getSheetByName(SAYFALAR.eskAylik);
  if (!sh) return '';
  var tablo = sh.getDataRange().getValues(), guncel = [], bekleyen = [];
  (eskEk_().gelir || []).forEach(function (g) {
    var ad = AK_AYLAR_[g.ay - 1] + ' ' + g.yil, i = -1;
    for (var j = 1; j < tablo.length; j++) if (akAyAdi_(tablo[j][0]) === ad) { i = j; break; }
    if (i < 0 || String(tablo[i][13]).trim() !== 'Gerçek' || !g.smm) return;
    var bos = [];
    if (!g.faaliyet) bos.push('faaliyet gideri');
    if (g.finansman === undefined) bos.push('finansman gideri');
    if (bos.length) { bekleyen.push(ad + ' (' + bos.join(' ve ') + ' boş)'); return; }
    var bakim = eskTrSayi_(tablo[i][7]);
    if (bakim && g.bakim && Math.abs(g.bakim - bakim) > bakim * 0.02) { bekleyen.push(ad + ' (bakım geliri faturadan farklı)'); return; }
    var gider = Math.round(g.smm + g.faaliyet + g.finansman), kz = Math.round(g.satis - (g.digerMaliyet || 0) - gider);
    var eskiG = eskTrSayi_(tablo[i][11]), eskiK = eskTrSayi_(tablo[i][12]);
    if (Math.abs(gider - eskiG) < 2 && Math.abs(kz - eskiK) < 2) return;
    sh.getRange(i + 1, 12).setValue(gider);
    sh.getRange(i + 1, 13).setValue(kz);
    sh.getRange(i + 1, 15).setValue(String(tablo[i][14] || '') + ' | Sunucu ' + Utilities.formatDate(new Date(), TZ_, 'dd.MM.yyyy') +
      ': Esk çalışma dosyasından – işletme gideri ' + eskiG + ' → ' + gider + ', kâr/zarar ' + eskiK + ' → ' + kz + '.');
    guncel.push(ad);
  });
  return 'Esk çalışma: ' + (guncel.length ? guncel.join(', ') + ' güncellendi' : 'güncellenen ay yok') +
    (bekleyen.length ? '; aktarılmayan: ' + bekleyen.join(', ') : '') + '.';
}

/** Son üç 'Gerçek' ayın faaliyet gideri ortalaması: resmi işletme gideri − dosyadaki SMM. Üç ay yoksa null. */
function akFaaliyetOrt_(tablo, yil, ay) {
  var l = (eskEk_().gelir || []).filter(function (g) { return g.smm && g.yil * 12 + g.ay < yil * 12 + ay; }).map(function (g) {
    var r = tablo.filter(function (x) { return akAyAdi_(x[0]) === AK_AYLAR_[g.ay - 1] + ' ' + g.yil && String(x[13]).trim() === 'Gerçek'; })[0];
    return r ? { s: g.yil * 12 + g.ay, f: eskTrSayi_(r[11]) - g.smm, ad: AK_AYLAR_[g.ay - 1].slice(0, 3) } : null;
  }).filter(function (x) { return x && x.f > 0; }).sort(function (a, b) { return b.s - a.s; }).slice(0, 3);
  return l.length < 3 ? null : { deger: Math.round((l[0].f + l[1].f + l[2].f) / 3), aylar: l[2].ad + '–' + l[0].ad };
}

/** Bir ayın ESK_Aylık satırını hesaplar ve yazar; yapılanı tek cümleyle döner. */
function akEskAy_(yil, ay) {
  var ad = AK_AYLAR_[ay - 1] + ' ' + yil;
  var sh = anaTablo_().getSheetByName(SAYFALAR.eskAylik);
  if (!sh) return ad + ': ESK_Aylık sayfası yok.';
  var tablo = sh.getDataRange().getValues(), satir = -1;
  for (var i = 1; i < tablo.length; i++) if (akAyAdi_(tablo[i][0]) === ad) { satir = i; break; }
  var durum = satir >= 0 ? String(tablo[satir][13]).trim() : '';
  if (durum === 'Gerçek') return ad + ': gerçekleşen satır, dokunulmadı.';

  var h = akEskHesap_(yil, ay, tablo);
  if (h.eksik) return ad + ': ' + h.eksik;
  var tarih = Utilities.formatDate(new Date(), TZ_, 'dd.MM.yyyy');

  if (satir < 0) {
    // Önceki ayın satırının altına eklenir (sayfa sırası korunur); bulunamazsa sona.
    var onceki = AK_AYLAR_[(ay + 10) % 12] + ' ' + (ay === 1 ? yil - 1 : yil), yer = -1;
    for (var j = 1; j < tablo.length; j++) if (akAyAdi_(tablo[j][0]) === onceki) yer = j;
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
  if (!degisen.length) {
    // Fatura teyidi değerler değişmese de bir kez Not'a eklenir.
    var teyit = (h.not.match(/(bakım faturayla teyitli[^;.]*|FATURA FARKI[^;.]*)/) || [])[0];
    if (teyit && String(eski[14] || '').indexOf(teyit) < 0) {
      sh.getRange(satir + 1, 15).setValue(String(eski[14] || '') + ' | Sunucu ' + tarih + ': ' + teyit + '.');
      return ad + ': kaynaklarla aynı; ' + teyit + '.';
    }
    return ad + ': kaynaklarla aynı, değişiklik yok.';
  }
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
  if (g) {
    var fo = g.faaliyet ? null : akFaaliyetOrt_(tablo, yil, ay);
    gider = Math.round(g.smm + (g.faaliyet || (fo ? fo.deger : 0)));
    notlar.push('gider Esk çalışma SMM + ' + (g.faaliyet ? 'faaliyet gideri' : fo ? fo.aylar + ' ortalama faaliyet gideri ' + fo.deger + ' (tahmini; dosyada boş)' : 'faaliyet gideri dosyada boş'));
  }
  else {
    var ort = akGercekGiderOrt_(tablo, yil, ay);
    if (ort) { gider = ort.deger; notlar.push('gider ' + ort.aylar + ' gerçekleşen ortalaması (tahmini)'); }
  }
  var kz = bakim !== '' && kira !== '' && gider !== '' ? bakim + kira - gider : '';
  var fat = akEskFatura_(yil, ay);
  if (!fat) notlar.push('bakım faturası Mali Raporlar\'da yok (fatura teyidi bekliyor)');
  else if (bakim !== '' && Math.abs(fat.tutar - bakim) < 1 && Math.abs(fat.hg - m.hayvanGun) < 1) notlar.push('bakım faturayla teyitli (' + fat.hg + ' hayvan-gün, ' + fat.tutar + ' TL)');
  else notlar.push('FATURA FARKI: fatura ' + fat.hg + ' hayvan-gün / ' + fat.tutar + ' TL, hesap ' + m.hayvanGun + ' / ' + bakim + ' TL');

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
  var sh = anaTablo_().getSheetByName(SAYFALAR.eskBilgi);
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
    var p = akAyAdi_(r[0]).split(/\s+/), a = AK_AYLAR_.indexOf(p[0]) + 1, y = Number(p[1]), g = eskTrSayi_(r[11]);
    if (!a || !y || String(r[13]).trim() !== 'Gerçek' || g === null || y * 12 + a >= hedef) return;
    l.push({ s: y * 12 + a, g: g, ad: AK_AYLAR_[a - 1].slice(0, 3) });
  });
  l.sort(function (a, b) { return b.s - a.s; });
  l = l.slice(0, 3);
  if (l.length < 3) return null;
  return { deger: Math.round((l[0].g + l[1].g + l[2].g) / 3), aylar: l[2].ad + '–' + l[0].ad };
}

// ---- İşletme ay kapanışı: Fethiye (Şekersüt) ve Erentepe (Pangev) şube raporlarının aylık özeti → Bilgi Bankası › Veriler ----
// Kaynak: Hayvan_Detay (şube raporlarının günlük kayıtları). Ayın her günü kayıtlıysa yazılır.
// Sürü/süt satırları her ay, kesim/ölüm/üreme satırları yalnızca sıfırdan büyükse yazılır. Var olan satır (aynı yıl, ay, alan,
// gösterge ve kaynağı şube raporu olan) farklıysa güncellenir, eski değer Not'a eklenir. Sürü hareketleri (çiftlikler arası
// nakil, satış, satın alma) yorum gerektirdiği için Claude görevinde kalır.
var AK_ISLETMELER_ = [
  { isletme: 'Fethiye Şube', alan: 'Şekersüt', dosya: 'fethiye şube raporları' },
  { isletme: 'Erentepe Şube', alan: 'Pangev', dosya: 'erentepe şube raporları' }
];
var AK_CIKIS_ = [
  [/^kesilen inek$/, 'Kesim', 'Kesilen inek'], [/^kesilen d[uü]ve$/, 'Kesim', 'Kesilen düve'],
  [/^kesilen (dana erkek|erkek dana)$/, 'Kesim', 'Kesilen erkek dana'], [/^kesilen di[sş]i dana$/, 'Kesim', 'Kesilen dişi dana'],
  [/^kesilen ithal dana$/, 'Kesim', 'Kesilen ithal dana'],
  [/^[öo]len inek$/, 'Sağlık', 'Ölen inek'], [/^[öo]len d[uü]ve$/, 'Sağlık', 'Ölen düve'], [/^[öo]len di[sş]i dana$/, 'Sağlık', 'Ölen dişi dana'],
  [/^[öo]len erkek dana$/, 'Sağlık', 'Ölen erkek dana'], [/^[öo]len buza[gğ][ıi]$/, 'Sağlık', 'Ölen buzağı'],
  [/^[öo]len ithal dana$/, 'Sağlık', 'Ölen ithal dana'],
  [/^[öo]l[üu] do[gğ]um$/, 'Üreme', 'Ölü doğum'], [/^at[ıi]k buza[gğ][ıi]$/, 'Üreme', 'Abort (atık)']
];

function akIsletmeKapanis_() {
  var bugun = new Date(), y = Number(Utilities.formatDate(bugun, TZ_, 'yyyy')), m = Number(Utilities.formatDate(bugun, TZ_, 'M'));
  var detay = akDetayOku_(), sonuc = [];
  for (var k = 2; k >= 1; k--) {
    var ay = m - k, yil = y;
    if (ay < 1) { ay += 12; yil--; }
    AK_ISLETMELER_.forEach(function (i) {
      try { sonuc.push(akIsletmeAy_(i, yil, ay, detay)); } catch (e) { sonuc.push(i.alan + ' ' + AK_AYLAR_[ay - 1] + ' ' + yil + ': hata – ' + e); }
    });
  }
  return sonuc.join(' ');
}

/** Hayvan_Detay: 'işletme|yyyy-MM' → [[gün, bölüm, gösterge, değer], …] (bölüm ve gösterge küçük harf). */
function akDetayOku_() {
  var sh = anaTablo_().getSheetByName(DETAY_SAYFA_), o = {};
  if (!sh || sh.getLastRow() < 2) return o;
  sh.getRange(2, 1, sh.getLastRow() - 1, 5).getValues().forEach(function (r) {
    var t = r[0], gun, ym;
    if (t instanceof Date) { gun = Number(Utilities.formatDate(t, TZ_, 'd')); ym = Utilities.formatDate(t, TZ_, 'yyyy-MM'); }
    else {
      var p = /^(\d{1,2})\.(\d{1,2})\.(\d{4})$/.exec(String(t).trim());
      if (!p) return;
      gun = Number(p[1]); ym = p[3] + '-' + ('0' + p[2]).slice(-2);
    }
    var v = typeof r[4] === 'number' ? r[4] : eskTrSayi_(r[4]);
    if (v === null) return;
    var kucukle = function (x) { return String(x || '').toLocaleLowerCase('tr-TR').replace(/\s+/g, ' ').trim(); };
    (o[String(r[1]).trim() + '|' + ym] = o[String(r[1]).trim() + '|' + ym] || []).push([gun, kucukle(r[2]), kucukle(r[3]), v]);
  });
  return o;
}

/** Bir işletme-ayın özet satırları: [[konu, gösterge, değer, birim, not], …] ya da {eksik}. */
function akIsletmeHesap_(kayitlar, yil, ay) {
  var gunSay = new Date(yil, ay, 0).getDate(), gunler = {};
  kayitlar.forEach(function (x) { gunler[x[0]] = true; });
  var n = Object.keys(gunler).length;
  if (n < gunSay) return { eksik: n + '/' + gunSay + ' gün kayıtlı; ay tamamlanınca yazılır.' };
  var S = {};
  kayitlar.forEach(function (x) { var k = x[1] + '|' + x[2]; S[k] = (S[k] || 0) + x[3]; });
  function t(b, g) { return S[b + '|' + g] || 0; }
  var sutB = (Object.keys(S).map(function (k) { return k.split('|')[0]; }).filter(function (b) { return /^s[uü]t \(/.test(b); })[0]) || '';
  var kgB = (Object.keys(S).map(function (k) { return k.split('|')[0]; }).filter(function (b) { return b === 'kg' || b === 'lt'; })[0]) || '';
  var inek = t('hayvan sayisi', 'sagılan hay.say.'), sagilan = t(sutB, 'sagilan');
  if (!inek || !sagilan) return { eksik: 'sağılan inek veya süt kaydı bulunamadı.' };
  var not = n + ' günlük veriden', l = [
    ['Sürü', 'Toplam hayvan (aylık ort.)', Math.round(t('hayvan sayisi', 'toplam hayv.say.') / n), 'baş', not],
    ['Süt', 'Sağılan inek (aylık ort.)', Math.round(inek / n), 'baş', not],
    ['Süt', 'Aylık sağılan süt', Math.round(sagilan), 'kg', not],
    ['Süt', 'Ortalama süt verimi', Math.round(sagilan / inek * 10) / 10, 'kg/gün/inek', not],
    ['Süt', 'Antibiyotikli (sağılıp satılmayan) süt', Math.round(t(sutB, 'antibiyotik')), 'kg', not]
  ];
  var buz = t(kgB, 'buzag.ver.sut') + t(kgB, 'buzag.ver.süt');
  if (buz) l.push(['Süt', 'Buzağıya verilen süt', Math.round(buz), 'kg', not]);
  l.push(['Süt', 'Aylık satılan süt', Math.round(t(kgB, 'satilan sut (kg)') + t(kgB, 'satilan sut')), 'kg', not]);
  var cikis = {};
  Object.keys(S).forEach(function (k) {
    var p = k.split('|');
    if (!/[çc][ıi]kan/.test(p[0])) return;
    for (var i = 0; i < AK_CIKIS_.length; i++) {
      if (AK_CIKIS_[i][0].test(p[1])) { var a = AK_CIKIS_[i][1] + '|' + AK_CIKIS_[i][2]; cikis[a] = (cikis[a] || 0) + S[k]; break; }
    }
  });
  AK_CIKIS_.forEach(function (c) {
    var a = c[1] + '|' + c[2];
    if (cikis[a]) { l.push([c[1], c[2], cikis[a], 'baş', not]); delete cikis[a]; }
  });
  var di = t('disiler', 'bugun dogan buzagi') + t('dişiler', 'bugun dogan buzagi'), er = t('erkekler', 'bugun dogan buzagi');
  if (di + er) l.push(['Üreme', 'Doğan buzağı', di + er, 'baş', not + '; ' + di + ' dişi, ' + er + ' erkek']);
  return { satirlar: l };
}

function akIsletmeAy_(isl, yil, ay, detay) {
  var ad = isl.alan + ' ' + AK_AYLAR_[ay - 1] + ' ' + yil;
  var h = akIsletmeHesap_(detay[isl.isletme + '|' + yil + '-' + ('0' + ay).slice(-2)] || [], yil, ay);
  if (h.eksik) return ad + ': ' + h.eksik;
  var sh = SpreadsheetApp.openById(BILGI_BANKASI_ID).getSheetByName('Veriler');
  var tablo = sh.getDataRange().getValues(), ayAd = AK_AYLAR_[ay - 1], tarih = Utilities.formatDate(new Date(), TZ_, 'dd.MM.yyyy');
  var kaynak = isl.dosya + ' ' + ayAd.toLocaleUpperCase('tr-TR') + ' ' + yil, eklenecek = [], guncel = 0;
  h.satirlar.forEach(function (s) {
    var satir = -1;
    for (var i = 1; i < tablo.length; i++) {
      var r = tablo[i];
      if (String(r[0]).trim() === String(yil) && String(r[1]).trim() === ayAd && String(r[2]).trim() === isl.alan &&
          String(r[4]).trim() === s[1] && /[şs]ube raporlar/i.test(String(r[7]))) { satir = i; break; }
    }
    if (satir < 0) { eklenecek.push([String(yil), ayAd, isl.alan, s[0], s[1], s[2], s[3], kaynak, s[4]]); return; }
    var eski = typeof tablo[satir][5] === 'number' ? tablo[satir][5] : eskTrSayi_(tablo[satir][5]);
    if (eski !== null && Math.abs(eski - s[2]) < (s[3] === 'kg/gün/inek' ? 0.05 : 0.5)) return;
    sh.getRange(satir + 1, 6).setValue(s[2]);
    sh.getRange(satir + 1, 9).setValue(String(tablo[satir][8] || '') + ' (eski: ' + (eski === null ? '–' : eski) + '; sunucu ' + tarih + ')');
    guncel++;
  });
  if (eklenecek.length) sh.getRange(sh.getLastRow() + 1, 1, eklenecek.length, 9).setValues(eklenecek);
  if (!eklenecek.length && !guncel) return ad + ': kaynakla aynı.';
  return ad + ': ' + eklenecek.length + ' satır eklendi, ' + guncel + ' satır güncellendi.';
}
