// OrtakKaynaklar.gs — Ortak drive kaynakları (16.12.2026 kararı): Kaba Yem Dengesi, Besi ve Kesim, Toprak ve Su Analizleri,
// Satışlar, Makine Parkı ve Yakıt, Süt ve Sürü Kontrol, Bütçe ve Hedef bölümlerinin verisi.
//
// Çıktı: uygulama veri klasöründe "ortak_kaynaklar.json" (uygulama "dosyalar.ortak_kaynaklar" olarak okur).
// Tablolar her çalışmada baştan sona okunur (satır / sütun sınırı yok). Analiz raporu PDF'leri
// yazı tanımayla metne çevrilir; metin saklanmaz, yalnızca ayrıştırılan değerler "ortak_kaynaklar_ocr.json"da tutulur
// ve dosya değişmedikçe yeniden okunmaz.
//
// KVKK: Aşağıdaki sütunlar hiç okunmaz: teslim eden / alan kişi adı, alım görevlileri, onaylayan, kulak küpe numarası,
// SAP kullanıcı (yaratan), satıcı / firma adı, araç plakası, kartela ve irsaliye numarası, açıklama (serbest metin).
// Plakalı araçların motorin kayıtları "Plakalı araçlar" altında toplanır. Müstahsil sayfaları ve Personel Listesi okunmaz.
// Analiz raporlarındaki laboratuvar personeli adları alınmaz.
// Satış faturaları (süt ve diğer ürünler) SatisFatura.gs'de okunur; burada yalnızca TMO buğday tablosu kontrol için okunur.

var OK_SONUC_ = 'ortak_kaynaklar.json';
var OK_OCR_ = 'ortak_kaynaklar_ocr.json';
var OK_SURUM_ = 1;

// Kaynak dosyalar (Asistan › Yönetim › Kaynak Ayarları'ndan değiştirilebilir).
var OK_KABA_YEM_ID_ = '1VkZB7NNdreTXvcxsibQzaPE6IgDyge0xBSlR-Lvrhok';      // Kaba Yem Alımı › ÇİFTLİKLER KABA YEM ALIMI VE ÜRETİM İCMAL 2026
var OK_KABA_IHTIYAC_ID_ = '1wkk-u1y7n82YGNSApl1e0nAauJ0y56LomebM24_MCFU';  // Kaba Yem Alımı › 2026-2027 Yılı Çiftlikler Kaba Yem İhtiyaçları
var OK_KESIM_ALIM_ID_ = '1zU2hWJ2JWAa2W1iYcAtQmXNooiIgwSLzWbJLPcyzKXk';    // HAYVAN KESİM ve ALIM RAPORLARI 2026
var OK_SAP_KESIM_ID_ = '1FRGAqNO_lh5NZsfcqFh-58nzwU-bBNcRFRh5gJFA0Dg';     // KESİM › KESİM 2026 (SAP kesim dökümü)
var OK_KESIM_FIYAT_ID_ = '1d20dWFPFDfOTvtK5uOjyRycEs08aRLp3k73ChWq7k7o';   // KESİM › HAFTALIK KESİM FİYAT TABLOSU
var OK_TARTIM_SK_ID_ = '1JCzoVgxE6OKM0uxXgPBnUpZNjLhYGsA1h4iFZDvkNlw';     // ŞEKER SÜT BESİ TARTIM 2026
var OK_TARTIM_ASLIM_ID_ = '1zc6JEDWtvYvm7RZufH7l42Lz9VKVsCUzOt5jr9WXNTI';  // ASLIM TARTIM 2026
var OK_MOTORIN_ID_ = '1U3xn86hb58dpahi6iFBTIkmyyszAIwPtd9826s0EU8U';       // MOTORİN KAYIT ÇİFTLİKLER 2026
var OK_SUT_ID_ = '1AKwlu7ETrFYRc9XRFneKpnr9kj48K1Yn2toBAa1kBG8';           // Günlük Üretilen Süt Bilgileri 2026
var OK_ORAN_ID_ = '1dg73_UyaI_jS34GcJI8WjMd0PE_jGTHDN1cNwqG9RiE';          // 2026 Yılları Doğum - Ölüm Oranları
var OK_TMO_ID_ = '1q_1KjgUtPC3xOdyw6mLTDOAVr56KcE2YZZueg8Urs3M';           // ÇİFTLİKLERDEN TMO'YA SATILAN BUĞDAYLAR
var OK_DURAN_VARLIK_KLASOR_ = '0ALRl406VWU-tUk9PVA';                        // ortak drive: DURAN VARLIK
var OK_SU_ANALIZ_KLASOR_ = '0AMV10mmrjVnMUk9PVA';                           // ortak drive: ANALİZLER
var OK_TARIM_ANALIZ_KLASOR_ = '116bjbg_kOkbGcp7yZ0uZnTfZB8ZZ1xeT';          // Çiftlikler Tarım › ANALİZLER (toprak, su)
var OK_BUTCE_ID_ = '';                                                      // bütçe dosyası (henüz yok)

/** Zamanlanmış iş: tüm bölümleri yeniden üretir. PDF okuması sürerse 1 dakika sonra devam eder. */
function okGuncelle_() {
  ScriptApp.getProjectTriggers().forEach(function (x) { if (x.getHandlerFunction() === 'okDevam_') ScriptApp.deleteTrigger(x); });
  var o = { surum: OK_SURUM_, zaman: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm"), hatalar: [] };
  function bolum(ad, f) {
    try { o[ad] = f(); } catch (e) { o.hatalar.push(ad + ': ' + String(e && e.message || e).slice(0, 200)); }
  }
  bolum('kabaYem', okKabaYem_);
  bolum('besiKesim', okBesiKesim_);
  bolum('motorin', okMotorin_);
  bolum('duranVarlik', okDuranVarlik_);
  bolum('sutKontrol', function () { return okSutKontrol_(okTablo_(OK_SUT_ID_)); });
  bolum('oranlar', function () { return okOranlar_(okTablo_(OK_ORAN_ID_)); });
  bolum('butce', okButce_);
  var ocr = okOcrOku_();
  bolum('analizler', function () { return okAnalizOzet_(ocr.kayit); });
  bolum('satislar', okTmoBugday_);
  o.ocrKalan = ocr.kalan;
  o.ocrHata = ocr.hata;
  kmJsonYaz_(OK_SONUC_, o);
  try { var f = kmVeriDosyasi_(OK_SONUC_); if (f) CacheService.getScriptCache().remove('dosya_ortak_kaynaklar_' + f.getId() + '_n'); } catch (e) {}
  if (ocr.kalan) ScriptApp.newTrigger('okDevam_').timeBased().after(60 * 1000).create();
  return 'Ortak drive kaynakları güncellendi' + (o.hatalar.length ? '; ' + o.hatalar.length + ' bölüm hatalı (' + o.hatalar.join(' | ').slice(0, 150) + ')' : '') +
    (ocr.yeni ? '; ' + ocr.yeni + ' PDF okundu' : '') + (ocr.kalan ? ', ' + ocr.kalan + ' PDF sonraki çalışmada' : '') + '.';
}
function okDevam_() { okGuncelle_(); }

// ---------------------------------------------------------------------------------------------------------------
// Ortak yardımcılar

/** {sayfa adı: görünen değerler} — dosyanın bütün sayfaları.
 *  Dönüştürülmüş xlsx kopyalarında tarihler ABD biçiminde (A/G/YYYY) görünür; bu hücreler gerçek tarih değerinden gg.aa.yyyy yazılır. */
function okTablo_(id) {
  var o = {};
  SpreadsheetApp.openById(id).getSheets().forEach(function (sh) {
    var r = sh.getLastRow(), c = sh.getLastColumn();
    if (!r || !c) { o[sh.getName()] = []; return; }
    var rg = sh.getRange(1, 1, r, c), g = rg.getDisplayValues(), h = rg.getValues();
    for (var i = 0; i < g.length; i++) for (var j = 0; j < g[i].length; j++)
      if (h[i][j] instanceof Date && g[i][j].indexOf('/') >= 0) g[i][j] = Utilities.formatDate(h[i][j], TZ_, 'dd.MM.yyyy');
    o[sh.getName()] = g;
  });
  return o;
}

/** Türkçe biçimli sayı: "1.068.000", "3.956,300", "%6,14", "16,75 TL", "-55.000". Sayı değilse null. */
function okSayi_(x) {
  var t = String(x == null ? '' : x).replace(/[₺%\s]|TL|TRY/gi, '');
  if (!t || t === '-') return null;
  if (/^-?\d{1,3}(\.\d{3})+(,\d+)?$/.test(t) || /^-?\d+(,\d+)?$/.test(t)) return Number(t.replace(/\./g, '').replace(',', '.'));
  if (/^-?\d+\.\d+$/.test(t)) return Number(t);   // "8.48" (yazı tanıma)
  return null;
}

var OK_AYLAR_ = ['OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN', 'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK'];
var OK_AY_KISA_ = { oca: 1, şub: 2, sub: 2, mar: 3, nis: 4, may: 5, haz: 6, tem: 7, ağu: 8, agu: 8, eyl: 9, eki: 10, kas: 11, ara: 12 };

/** "15.09.2026", "13,07,24", "17/12/2025", "-Oca-2026" → 'yyyy-MM-dd' (gün yoksa 'yyyy-MM'). Değilse ''. */
function okTarih_(x) {
  var t = String(x == null ? '' : x).trim(), m = /^(\d{1,2})[.,\/-](\d{1,2})[.,\/-](\d{2}|\d{4})$/.exec(t);
  if (m) {
    var y = m[3].length === 2 ? '20' + m[3] : m[3], a = +m[2], g = +m[1];
    if (a < 1 || a > 12 || g < 1 || g > 31) return '';
    return y + '-' + ('0' + a).slice(-2) + '-' + ('0' + g).slice(-2);
  }
  m = /^-?([A-Za-zÇĞİÖŞÜçğıöşü]{3})-(\d{4})$/.exec(t);
  if (m) { var k = OK_AY_KISA_[m[1].toLocaleLowerCase('tr')]; return k ? m[2] + '-' + ('0' + k).slice(-2) : ''; }
  return '';
}

function okBuyuk_(s) { return String(s == null ? '' : s).toLocaleUpperCase('tr').replace(/\s+/g, ' ').trim(); }

/** Başlık satırında anahtar kelimeye uyan ilk sütun (yasak deseni taşıyan sütunlar hiç seçilmez). */
function okSutun_(baslik, desen, haric) {
  for (var i = 0; i < baslik.length; i++) {
    var b = okBuyuk_(baslik[i]);
    if (!b || OK_KISISEL_SUTUN_.test(b) || (haric && haric.test(b))) continue;
    if (desen.test(b)) return i;
  }
  return -1;
}
// KVKK: bu başlıklar hiçbir bölümde okunmaz.
var OK_KISISEL_SUTUN_ = /ADI SOYADI|AD SOYAD|TESLİM EDEN|ALAN KİŞİ|GÖREVLİ|ONAY|KÜPE|YARATAN|KULLANICI|SATICI|FİRMA|PLAKA|KARTEL|İRSALİYE|AÇIKLAMA|ZİMMET|PERSONEL|SORUMLU|TELEFON|ADRES/;

// ---------------------------------------------------------------------------------------------------------------
// KABA YEM DENGESİ: üretim (hasat) ve dış alım kantar kayıtları, ekilen alan ve çıkan tonaj özeti, 2026-2027 ihtiyaç planı.

function okKabaYem_() {
  var t = okTablo_(OK_KABA_YEM_ID_);
  return {
    ozet: okKabaOzet_(t['ÖZET'] || []),
    kantar: okKabaKantar_(t),
    ihtiyac: okKabaIhtiyac_(okTablo_(OK_KABA_IHTIYAC_ID_))
  };
}

/** ÖZET: çiftlik, ürün, ekilen dekar, çıkan tonaj (kaynakta yazıldığı gibi; dosyada kg ve ton birlikte kullanılıyor). */
function okKabaOzet_(d) {
  var l = [], ciftlik = '';
  for (var r = 1; r < d.length; r++) {
    var a = String(d[r][0] || '').trim(), u = String(d[r][1] || '').trim();
    if (a) ciftlik = a;
    if (!u || !ciftlik) continue;
    l.push({ ciftlik: okCiftlik_(ciftlik), urun: u, dekar: okSayi_(d[r][3]), tonaj: String(d[r][5] || '').trim() });
  }
  return l;
}

/** Çiftlik + ürün sayfalarındaki kantar kayıtları → ay × çiftlik × ürün × parsel toplamı (kg, sefer). */
function okKabaKantar_(t) {
  var m = {};
  Object.keys(t).forEach(function (ad) {
    var b = okBuyuk_(ad), c = /^(ŞEKER SÜT|ŞEKERSÜT|ASLIM|TAŞAĞIL|FİDANLIK|PANGEV)\b\s*(ÇİFTLİĞİ)?\s*(.*)$/.exec(b);
    if (!c) return;
    var d = t[ad], bs = -1;
    for (var r = 0; r < Math.min(10, d.length); r++) if (d[r].some(function (x) { return /TARİH/.test(okBuyuk_(x)); })) { bs = r; break; }
    if (bs < 0) return;
    var h = d[bs], ct = okSutun_(h, /TARİH/), cp = okSutun_(h, /MEVKİ|PARSEL/), ck = okSutun_(h, /NET.*(KG|TONAJ)|TONAJ|NET KG|MİKTAR/);
    if (ct < 0 || ck < 0) return;
    var dis = /DIŞ ALIM/.test(c[3]), urun = c[3].replace(/DIŞ ALIMI?/, '').trim() || ad;
    for (var r2 = bs + 1; r2 < d.length; r2++) {
      var tar = okTarih_(d[r2][ct]), kg = okSayi_(d[r2][ck]);
      if (!tar || !kg) continue;
      var parsel = cp >= 0 ? String(d[r2][cp] || '').trim() : '';
      var k = [tar.slice(0, 7), c[1], urun, parsel, dis].join('|');
      var x = m[k] || (m[k] = { ay: tar.slice(0, 7), ciftlik: okCiftlik_(c[1]), urun: urun, parsel: parsel, disAlim: dis, kg: 0, sefer: 0 });
      x.kg += kg; x.sefer++;
    }
  });
  return Object.keys(m).sort().map(function (k) { return m[k]; });
}

/** İhtiyaç planı: "… TAHMİNİ … TÜKETİM MİKTARI TAHMİNİ" blokları; her blokta çiftlik satırları ve not. */
function okKabaIhtiyac_(t) {
  var l = [];
  Object.keys(t).forEach(function (ad) {
    var d = t[ad], blok = null;
    for (var r = 0; r < d.length; r++) {
      var a = String(d[r][0] || '').trim(), b = okBuyuk_(a);
      if (/TAHMİNİ/.test(b) && /TÜKETİM/.test(b)) { blok = { baslik: a, sayfa: ad, satirlar: [], not: '' }; l.push(blok); continue; }
      if (!blok || !a || /ÇİFTLİK ADI/.test(b)) continue;
      if (/^MEVCUT STOK|^NOT\b/.test(b)) { blok.not = (blok.not ? blok.not + ' ' : '') + a; continue; }
      var s = d[r].slice(1, 9).map(okSayi_);
      if (s.every(function (x) { return x === null; })) continue;
      blok.satirlar.push({ ciftlik: /TOPLAM/.test(b) ? 'Genel toplam' : okCiftlik_(a), hayvan: s[0], gunluk: s[1], yillik: s[2], fireli: s[3],
        mevcut: s[4], ihtiyac: s[5], uretim: s[6], disTemin: s[7] });
    }
  });
  return l.filter(function (b) { return b.satirlar.length; });
}

function okCiftlik_(s) {
  var b = okBuyuk_(s);
  if (/ŞEKER ?SÜT|FETHİYE/.test(b)) return 'Şekersüt';
  if (/PANGEV|PAN-GEV|ERENTEPE/.test(b)) return 'Pan-Gev';
  if (/ASLIM/.test(b)) return 'Aslım';
  if (/TAŞAĞIL|ESK/.test(b)) return 'Taşağıl';
  if (/FİDANLIK/.test(b)) return 'Fidanlık';
  if (/GEVREKLİ/.test(b)) return 'Gevrekli';
  if (/ÇUMPAŞ/.test(b)) return 'Çumpaş';
  return String(s).trim();
}

// ---------------------------------------------------------------------------------------------------------------
// BESİ VE KESİM

function okBesiKesim_() {
  var ka = okTablo_(OK_KESIM_ALIM_ID_);
  return {
    besiOzet: okBesiOzet_(ka['BESİ ÖZET'] || []),
    kesimSonuc: okKesimSonuc_(ka['KESİM SONUÇ'] || []),
    hayvanAlim: okHayvanAlim_(ka['DIŞ ALIM'] || []),
    sapKesim: okSapKesim_(okTablo_(OK_SAP_KESIM_ID_)),
    kesimFiyat: okKesimFiyat_(okTablo_(OK_KESIM_FIYAT_ID_)),
    tartim: okTartim_(okTablo_(OK_TARTIM_SK_ID_), 'Şekersüt').concat(okTartim_(okTablo_(OK_TARTIM_ASLIM_ID_), 'Aslım'))
  };
}

/** BESİ ÖZET: başlık satırındaki sütun adlarıyla çiftlik satırları (YEKÜN dahil). */
function okBesiOzet_(d) {
  var bs = -1;
  for (var r = 0; r < d.length; r++) if (/ÇİFTLİK ADI/.test(okBuyuk_(d[r][0])) && d[r].length > 3 && /MEVCUT/.test(okBuyuk_(d[r][1]))) { bs = r; break; }
  if (bs < 0) return { basliklar: [], satirlar: [] };
  var h = d[bs].map(function (x) { return String(x).replace(/\s+/g, ' ').trim(); });
  var son = h.length; while (son > 1 && !h[son - 1]) son--;
  var l = [];
  for (var r2 = bs + 1; r2 < d.length; r2++) {
    var a = String(d[r2][0] || '').trim();
    if (!a) break;
    l.push({ ad: a, degerler: d[r2].slice(1, son).map(okSayi_) });
    if (/YEKÜN|TOPLAM/.test(okBuyuk_(a))) break;
  }
  return { basliklar: h.slice(1, son), satirlar: l };
}

/** KESİM SONUÇ: ay × işletme × cins × kesim tipi → baş, toplam canlı kg. */
function okKesimSonuc_(d) {
  if (!d.length) return [];
  var h = d[0], ct = okSutun_(h, /^TARİH/), ca = okSutun_(h, /ADET/), cn = okSutun_(h, /NEVİ|CİNS/), cc = okSutun_(h, /CANLI/),
    ci = okSutun_(h, /İŞLETME/), cti = okSutun_(h, /KESİM TİPİ/), m = {};
  for (var r = 1; r < d.length; r++) {
    var tar = okTarih_(d[r][ct]), adet = okSayi_(d[r][ca]);
    if (!tar || !adet) continue;
    var tip = String(d[r][cti] || '').trim() || 'Normal kesim', cins = String(d[r][cn] || '').trim(), isl = okCiftlik_(d[r][ci]);
    var k = [tar.slice(0, 7), isl, cins, tip].join('|');
    var x = m[k] || (m[k] = { ay: tar.slice(0, 7), ciftlik: isl, cins: cins, tip: tip, bas: 0, canliKg: 0 });
    x.bas += adet; x.canliKg += adet * (okSayi_(d[r][cc]) || 0);
  }
  return Object.keys(m).sort().map(function (k) { return m[k]; });
}

/** Dışarıdan hayvan alımı: ay × işletme × cins → baş, net tonaj. Firma, plaka ve görevli sütunları okunmaz. */
function okHayvanAlim_(d) {
  if (!d.length) return [];
  var h = d[0], ct = okSutun_(h, /^TARİH/), cn = okSutun_(h, /NEVİ/), ck = okSutun_(h, /NET TONAJ/), ca = okSutun_(h, /ADET/), ci = okSutun_(h, /İŞLETME/), m = {};
  for (var r = 1; r < d.length; r++) {
    var tar = okTarih_(d[r][ct]), adet = okSayi_(d[r][ca]);
    if (!tar || !adet) continue;
    var isl = okCiftlik_(d[r][ci]), cins = String(d[r][cn] || '').trim(), k = [tar.slice(0, 7), isl, cins].join('|');
    var x = m[k] || (m[k] = { ay: tar.slice(0, 7), ciftlik: isl, cins: cins, bas: 0, kg: 0 });
    x.bas += adet; x.kg += okSayi_(d[r][ck]) || 0;
  }
  return Object.keys(m).sort().map(function (k) { return m[k]; });
}

/** SAP kesim dökümü (çiftlik sayfaları): ay × çiftlik × cins × kesim tipi → baş, net karkas kg, net tutar, maliyet, kazanç.
 *  Kulak küpe, satıcı, SAP kullanıcı sütunları okunmaz. */
function okSapKesim_(t) {
  var m = {};
  Object.keys(t).forEach(function (ad) {
    var d = t[ad];
    if (!d.length || !/ŞEKER|ASLIM|PANGEV|PAN-GEV|TAŞAĞIL/.test(okBuyuk_(ad))) return;
    var h = d[0], ct = okSutun_(h, /^GİRİŞ TARİ/), cn = okSutun_(h, /^CANLI HAYV/), cti = okSutun_(h, /^KESİM TİPİ/), ckg = okSutun_(h, /^NET-KG/),
      ctu = okSutun_(h, /^NET-TUTAR/), cm = okSutun_(h, /^TOPLAM MALİYET/), cal = okSutun_(h, /^ALIM MALİYET/), ckz = okSutun_(h, /^KAZANÇ/);
    if (ct < 0 || ckg < 0) return;
    var cf = okCiftlik_(ad);
    for (var r = 1; r < d.length; r++) {
      var tar = okTarih_(d[r][ct]), kg = okSayi_(d[r][ckg]);
      if (!tar || kg === null) continue;
      var cins = String(d[r][cn] || '').trim(), tip = String(d[r][cti] || '').trim(), k = [tar.slice(0, 7), cf, cins, tip].join('|');
      var x = m[k] || (m[k] = { ay: tar.slice(0, 7), ciftlik: cf, cins: cins, tip: tip, bas: 0, karkasKg: 0, tutar: 0, maliyet: 0, alimMaliyet: 0, kazanc: 0 });
      x.bas++; x.karkasKg += kg; x.tutar += okSayi_(d[r][ctu]) || 0; x.maliyet += okSayi_(d[r][cm]) || 0;
      x.alimMaliyet += okSayi_(d[r][cal]) || 0; x.kazanc += okSayi_(d[r][ckz]) || 0;
    }
  });
  return Object.keys(m).sort().map(function (k) { return m[k]; });
}

/** Haftalık kesim fiyatları: "N.HAFTA" satırı ve altındaki kalem satırları (kalem, yeni fiyat, önceki fiyat). */
function okKesimFiyat_(t) {
  var l = [];
  Object.keys(t).forEach(function (ad) {
    var d = t[ad], hafta = '', aralik = '';
    for (var r = 0; r < d.length; r++) {
      var a = String(d[r][0] || '').trim();
      if (/HAFTA/.test(okBuyuk_(a))) { hafta = a; aralik = String(d[r][1] || '').trim(); continue; }
      var kalem = String(d[r][2] || '').trim(), yeni = okSayi_(d[r][3]);
      if (!hafta || !kalem || yeni === null) continue;
      l.push({ sayfa: ad, hafta: hafta, aralik: aralik, kalem: kalem, yeni: yeni, onceki: okSayi_(d[r][4]) });
    }
  });
  return l;
}

/** Tartım icmalleri: grup, son tartım tarihi, hayvan sayısı, ortalama canlı ağırlık, son ortalama günlük canlı ağırlık artışı (kg).
 *  Kaynakta gram yazılan değerler (10'dan büyük) kg'a çevrilir. Açıklama sütunu okunmaz. */
function okTartim_(t, ciftlik) {
  var l = [];
  Object.keys(t).forEach(function (ad) {
    if (!/İCMAL|İÇMAL/.test(okBuyuk_(ad))) return;
    var d = t[ad];
    if (!d.length) return;
    var h = d[0], cg = okSutun_(h, /^GRUP$/), ct = okSutun_(h, /TARTIM TARİHİ/), cs = okSutun_(h, /HAYVAN SAYISI/), co = okSutun_(h, /CANLI AĞIRLIK/),
      cc = okSutun_(h, /SON ORT/), cgi = okSutun_(h, /GİRİŞ TARİHİ/);
    if (cg < 0 || ct < 0) return;
    for (var r = 1; r < d.length; r++) {
      var g = String(d[r][cg] || '').trim(), tar = okTarih_(d[r][ct]);
      if (!g || !tar) continue;
      var caa = cc >= 0 ? okSayi_(d[r][cc]) : null;
      if (caa !== null && caa > 10) caa = caa / 1000;
      l.push({ ciftlik: ciftlik, grup: g, tarih: tar, bas: cs >= 0 ? okSayi_(d[r][cs]) : null, ortKg: co >= 0 ? okSayi_(d[r][co]) : null,
        gcaa: caa, giris: cgi >= 0 ? okTarih_(d[r][cgi]) : '' });
    }
  });
  return l;
}

// ---------------------------------------------------------------------------------------------------------------
// MAKİNE PARKI VE YAKIT

/** Motorin kayıtları: ay × çiftlik × makine → litre, kayıt, sayaç (km / saat) aralığı; tanka gelen motorin ay × çiftlik.
 *  Plakalı araçlar "Plakalı araçlar" altında toplanır; teslim eden ve açıklama sütunları okunmaz. */
function okMotorin_() { return okMotorinAyristir_(okTablo_(OK_MOTORIN_ID_)); }

var OK_PLAKA_ = /^(0[1-9]|[1-7]\d|8[01])\s?[A-ZÇĞİÖŞÜ]{1,3}\s?\d{2,4}\b/;

function okMotorinAyristir_(t) {
  var m = {}, gelen = {};
  Object.keys(t).forEach(function (ad) {
    var d = t[ad], b = okBuyuk_(ad);
    if (/GELEN/.test(b)) {
      var gb = -1;
      for (var r0 = 0; r0 < Math.min(10, d.length); r0++) if (/TANK GELEN/.test(okBuyuk_(d[r0].join('|')))) { gb = r0; break; }
      if (gb < 0) return;
      var gt = okSutun_(d[gb], /^TARİH/), gc = okSutun_(d[gb], /ÇİFTLİK/), gm = okSutun_(d[gb], /TANK GELEN/);
      for (var r1 = gb + 1; r1 < d.length; r1++) {
        var tg = okTarih_(d[r1][gt]), lt = okSayi_(d[r1][gm]);
        if (!tg || !lt) continue;
        var kg = tg.slice(0, 7) + '|' + okCiftlik_(d[r1][gc]);
        gelen[kg] = (gelen[kg] || 0) + lt;
      }
      return;
    }
    var bs = -1;
    for (var r = 0; r < Math.min(10, d.length); r++) if (d[r].some(function (x) { return /^MİKTAR/.test(okBuyuk_(x)); })) { bs = r; break; }
    if (bs < 0) return;
    var h = d[bs], cmk = -1;
    for (var i = 0; i < h.length; i++) if (/İŞ MAKİNASI|MAKİNE ADI|ARAÇ/.test(okBuyuk_(h[i]))) { cmk = i; break; }   // başlık "PLAKA veya İŞ MAKİNASI ADI"
    var cl = okSutun_(h, /^MİKTAR/), cs = okSutun_(h, /KİLOMETRE|ÇALIŞMA SAATİ|SAAT$/, /^SAAT$/), ct = -1;
    for (var j = 0; j < h.length; j++) if (/^TARİH/.test(okBuyuk_(h[j])) && okTarih_(d[bs + 1] ? d[bs + 1][j] : '').length === 10) { ct = j; break; }
    if (ct < 0) ct = okSutun_(h, /^TARİH/);
    if (cmk < 0 || cl < 0 || ct < 0) return;
    var cf = okCiftlik_(ad);
    for (var r2 = bs + 1; r2 < d.length; r2++) {
      var tar = okTarih_(d[r2][ct]), lt2 = okSayi_(d[r2][cl]), mk = okBuyuk_(d[r2][cmk]);
      if (!tar || !lt2 || !mk || /^-+$/.test(mk) || /TANK/.test(mk)) continue;
      var plakali = OK_PLAKA_.test(mk), ad2 = plakali ? 'Plakalı araçlar' : mk, k = [tar.slice(0, 7), cf, ad2].join('|');
      var x = m[k] || (m[k] = { ay: tar.slice(0, 7), ciftlik: cf, makine: ad2, litre: 0, kayit: 0, sayacMin: null, sayacMax: null });
      x.litre += lt2; x.kayit++;
      var sy = plakali || cs < 0 ? null : okSayi_(d[r2][cs]);
      if (sy) { x.sayacMin = x.sayacMin === null ? sy : Math.min(x.sayacMin, sy); x.sayacMax = x.sayacMax === null ? sy : Math.max(x.sayacMax, sy); }
    }
  });
  return {
    tuketim: Object.keys(m).sort().map(function (k) { return m[k]; }),
    tankGelen: Object.keys(gelen).sort().map(function (k) { var p = k.split('|'); return { ay: p[0], ciftlik: p[1], litre: gelen[k] }; })
  };
}

/** Duran varlık listeleri (DURAN VARLIK ortak drive'ı): sınıf bazında adet ve tutar özeti, makine / ekipman satırları.
 *  Zimmet, personel, plaka ve seri numarası sütunları okunmaz; metin hücreleri KVKK maskesinden geçer. */
function okDuranVarlik_() {
  var dosyalar = [], it = DriveApp.getFolderById(OK_DURAN_VARLIK_KLASOR_).getFiles();
  while (it.hasNext()) {
    var f = it.next(), d = kaynakDonustur_(f);
    if (!d) continue;
    if (d.hata) { dosyalar.push({ dosya: f.getName(), hata: d.hata }); continue; }
    var t = okTablo_(d.id), x = okDuranVarlikAyristir_(t);
    x.dosya = f.getName(); x.tarih = Utilities.formatDate(f.getLastUpdated(), TZ_, 'yyyy-MM-dd');
    dosyalar.push(x);
  }
  return dosyalar;
}

// 16.12.2026: SAP duran varlık listesi (Aktfl.trh., Küm.SA değeri, Küm.amrt, Dft.dğr., İş Alanı) ve muhasebe sabit kıymet listesi
// (İsmi, Muh.Kodu, Alış Bedeli, Devr.birik.amort, Kalan değer) başlıkları da tanınır.
var OK_DV_ALAN_ = {
  tanim: /DURAN VARLIK TANIM|VARLIK ADI|TANIM|AÇIKLAMA|MALZEME ADI|^İSMİ$|CİNSİ/,
  sinif: /SINIF|GRUP|HESAP ADI|MUH\.? ?KODU/,
  tarih: /AKTİFLEŞTİRME TARİHİ|AKTFL|EDİNİM TARİHİ|ALIŞ TARİHİ|KAYIT TARİHİ|ALIM TARİHİ|^TARİH$/,
  maliyet: /EDİNİM DEĞERİ|MALİYET|AHD|ALIŞ BEDELİ|SA DEĞER|TUTAR/,
  birikmis: /BİRİKMİŞ|AMORTİSMAN|BİRİK|AMRT/,
  net: /DEFTER DEĞERİ|DFT\.? ?DĞR|NET DEĞER|KALAN DEĞER/,
  yer: /ÜRETİM YERİ|MASRAF YERİ|LOKASYON|BULUNDUĞU YER|İŞLETME|ÇİFTLİK/
};
// SAP iş alanı → çiftlik (diğer iş alanları – fabrika, lojistik, bölge müdürlükleri – Tarım ve Hayvancılık kapsamı dışında).
// Pan-Gev listesi ayrı şirket koduyla (2300) gelir: 2302 Erentepe çiftliği; 2301 Karapınar bulgur fabrikası kapsam dışıdır.
var OK_DV_IS_ALANI_ = { '1604': 'Taşağıl', '1605': 'Aslım', '1611': 'Tarımsal Faaliyet', '1613': 'Şekersüt', '1614': 'Pan-Gev', '2302': 'Pan-Gev' };
// Tek Düzen Hesap Planı duran varlık hesapları (sınıf kodu ilk üç hane).
var OK_DV_HESAP_ = { '250': 'Arazi ve arsalar', '251': 'Yeraltı ve yerüstü düzenleri', '252': 'Binalar', '253': 'Tesis, makine ve cihazlar',
  '254': 'Taşıtlar', '255': 'Demirbaşlar', '256': 'Diğer maddi duran varlıklar', '258': 'Yapılmakta olan yatırımlar', '260': 'Haklar',
  '264': 'Özel maliyetler', '267': 'Diğer maddi olmayan duran varlıklar' };
function okDvSinif_(v) {
  var t = String(v || '').trim(), k = t.replace(/\D/g, '').replace(/^0+/, '').slice(0, 3);
  return k.length === 3 && OK_DV_HESAP_[k] ? k + ' ' + OK_DV_HESAP_[k] : t || 'Belirtilmemiş';
}
var OK_MAKINE_ = /TRAKTÖR|BİÇERDÖVER|RÖMORK|PULLUK|KAMYON|MANİTOU|MANITOU|YÜKLEYİCİ|KEPÇE|FORKLİFT|MİKSER|PİVOT|POMPA|EKİM MAKİNE|MİBZER|İLAÇLAMA|PÜLVERİZATÖR|BALYA|SİLAJ|RAKIM|DİSKARO|KAZAYAĞI|TIRMIK|ROTAVATÖR|GÜBRE SERPME|JENERATÖR|SAĞIM|TANK/;

function okDuranVarlikAyristir_(t) {
  var o = { satirSayisi: 0, siniflar: [], makineler: [], sayfalar: [] }, sn = {};
  Object.keys(t).forEach(function (ad) {
    var d = t[ad], bs = -1, en = 0;
    for (var r = 0; r < Math.min(20, d.length); r++) {
      var isabet = 0;
      Object.keys(OK_DV_ALAN_).forEach(function (k) { if (okSutun_(d[r], OK_DV_ALAN_[k]) >= 0) isabet++; });
      if (isabet > en) { en = isabet; bs = r; }
    }
    if (d.slice(0, 20).some(function (x) { return okSutun_(x, /TOPLAM STOK/) >= 0; })) { o.sayfalar.push({ ad: ad, durum: 'stok listesi; duran varlık listesi değil' }); return; }
    if (en < 3) { o.sayfalar.push({ ad: ad, durum: 'başlık satırı bulunamadı' }); return; }
    var c = {};
    Object.keys(OK_DV_ALAN_).forEach(function (k) {
      c[k] = okSutun_(d[bs], OK_DV_ALAN_[k], k === 'maliyet' ? /BİRİKMİŞ|AMORTİSMAN|NET/ : k === 'tanim' ? /DÖVİZ/ : null);
    });
    var isA = okSutun_(d[bs], /^İŞ ALANI$/), haric = 0;
    // SAP dökümünde tarihler metin olarak ABD biçiminde (A/G/YYYY) gelebilir: sütunda ikinci kısmı 12'den büyük bir değer varsa sütun A/G kabul edilir.
    var abd = c.tarih >= 0 && d.slice(bs + 1).some(function (x) { var m = /^\d{1,2}\/(\d{1,2})\/\d{4}$/.exec(String(x[c.tarih] || '').trim()); return m && +m[1] > 12; });
    var tarihOku = function (v) {
      var t = String(v || '').trim(), m = abd && /^(\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(t);
      return okTarih_(m ? m[2] + '.' + m[1] + '.' + m[3] : t) || t;
    };
    var say = 0;
    for (var r2 = bs + 1; r2 < d.length; r2++) {
      var tanim = c.tanim >= 0 ? kvkkHucre_(String(d[r2][c.tanim] || '').trim()) : '';
      if (!tanim) continue;
      var yerKod = isA >= 0 ? String(d[r2][isA] || '').trim() : '';
      if (isA >= 0 && !OK_DV_IS_ALANI_[yerKod]) { haric++; continue; }
      say++;
      var sinif = c.sinif >= 0 ? okDvSinif_(d[r2][c.sinif]) : 'Belirtilmemiş';
      var mal = c.maliyet >= 0 ? okSayi_(d[r2][c.maliyet]) : null, net = c.net >= 0 ? okSayi_(d[r2][c.net]) : null;
      var s = sn[sinif] || (sn[sinif] = { sinif: sinif, adet: 0, maliyet: 0, net: 0 });
      s.adet++; s.maliyet += mal || 0; s.net += net || 0;
      if (OK_MAKINE_.test(okBuyuk_(tanim))) {
        o.makineler.push({ tanim: tanim, sinif: sinif, tarih: c.tarih >= 0 ? tarihOku(d[r2][c.tarih]) : '',
          maliyet: mal, net: net, yer: isA >= 0 ? OK_DV_IS_ALANI_[yerKod] : c.yer >= 0 ? kvkkHucre_(String(d[r2][c.yer] || '').trim()) : '' });
      }
    }
    o.satirSayisi += say;
    o.sayfalar.push({ ad: ad, durum: say + ' kayıt' + (haric ? ' (' + haric + ' kayıt çiftlik dışı iş alanı, alınmadı)' : '') });
  });
  o.siniflar = Object.keys(sn).map(function (k) { return sn[k]; }).sort(function (a, b) { return b.adet - a.adet; });
  return o;
}

// ---------------------------------------------------------------------------------------------------------------
// SÜT VE SÜRÜ KONTROL

/** "<yıl> YILI SÜT ORTALAMASI" sayfası: blok (toplam / çiftlik) × gösterge × 12 ay. */
function okSutKontrol_(t) {
  var ad = Object.keys(t).filter(function (x) { return /SÜT ORTALAMASI/.test(okBuyuk_(x)); })[0];
  if (!ad) return { sayfa: '', satirlar: [] };
  var d = t[ad], blok = 'Tüm çiftlikler', l = [];
  for (var r = 1; r < d.length; r++) {
    var a = String(d[r][0] || '').trim();
    if (!a) continue;
    var v = d[r].slice(1, 13).map(okSayi_);
    if (v.every(function (x) { return x === null; })) { blok = okCiftlik_(a); continue; }
    l.push({ blok: blok, gosterge: a, aylar: v, ortalama: okSayi_(d[r][13]), toplam: okSayi_(d[r][14]) });
  }
  return { sayfa: ad, satirlar: l };
}

/** GENEL ORANLAR: ay, doğum oranı, 0-12 ay ölüm oranı, 12 ay ve üzeri ölüm oranı (yüzde). */
function okOranlar_(t) {
  var d = t['GENEL ORANLAR'] || [], yil = '', l = [];
  if (d.length) { var m = /(\d{4})/.exec(String(d[0][0] || '')); if (m) yil = m[1]; }
  for (var r = 0; r < d.length; r++) {
    var a = okBuyuk_(d[r][0]), i = OK_AYLAR_.indexOf(a);
    if (i < 0) continue;
    var v = [okSayi_(d[r][1]), okSayi_(d[r][2]), okSayi_(d[r][3])];
    if (v.every(function (x) { return x === null; })) continue;
    l.push({ ay: i + 1, dogum: v[0], olum012: v[1], olum12: v[2] });
  }
  return { yil: yil, satirlar: l };
}

// ---------------------------------------------------------------------------------------------------------------
// BÜTÇE VE HEDEF: kaynak tanımlanana kadar boş döner. Tanımlandığında sayfa adları ve başlık satırları gösterilir;
// sayısal bağlama dosyanın biçimi incelendikten sonra yapılacaktır.

function okButce_() {
  if (!OK_BUTCE_ID_) return { kaynak: null };
  var f = DriveApp.getFileById(OK_BUTCE_ID_), d = kaynakDonustur_(f);
  if (!d || d.hata) return { kaynak: f.getName(), hata: d ? d.hata : 'tablo değil' };
  var t = okTablo_(d.id);
  return { kaynak: f.getName(), sayfalar: Object.keys(t).map(function (ad) { return { ad: ad, satir: t[ad].length }; }) };
}

// ---------------------------------------------------------------------------------------------------------------
// PDF KAYNAKLARI (yazı tanıma): toprak ve su analiz raporları.

var OK_OCR_PARTI_ = 25;

function okPdfListesi_() {
  var l = [];
  function gez(k, tur, yol) {
    var f = k.getFilesByType(MimeType.PDF);
    while (f.hasNext()) { var x = f.next(); l.push({ id: x.getId(), g: x.getLastUpdated().getTime(), dosya: x, tur: tur, yol: yol }); }
    var a = k.getFolders();
    while (a.hasNext()) {
      var s = a.next(), n = okBuyuk_(s.getName());
      if (/TEKLİF|KOMİSYON/.test(n)) continue;
      gez(s, tur, yol.concat([s.getName()]));
    }
  }
  // Su analizleri: ANALİZLER ortak drive'ı (çiftlik klasörleri) ve Çiftlikler Tarım › ANALİZLER › SU ANALİZİ.
  try { gez(DriveApp.getFolderById(OK_SU_ANALIZ_KLASOR_), 'su', []); } catch (e) {}
  try {
    var ta = DriveApp.getFolderById(OK_TARIM_ANALIZ_KLASOR_).getFolders();
    while (ta.hasNext()) {
      var k = ta.next(), n = okBuyuk_(k.getName());
      if (/TOPRAK/.test(n)) gez(k, 'toprak', []); else if (/SU/.test(n)) gez(k, 'su', []);
    }
  } catch (e) {}
  return l;
}

/** Yeni / değişen PDF'leri okur; kayıt: dosya kimliği → { g, tur, yol, v (ayrıştırılmış değerler) }. */
function okOcrOku_() {
  var kayit = kmJsonOku_(OK_OCR_, {}), l = okPdfListesi_(), yeni = 0, hata = 0, kalan = 0, bas = Date.now(), mevcut = {};
  l.forEach(function (p) {
    mevcut[p.id] = 1;
    var k = kayit[p.id];
    if (k && k.g === p.g && k.s === OK_SURUM_) return;
    if (yeni >= OK_OCR_PARTI_ || Date.now() - bas > 3 * 60 * 1000) { kalan++; return; }
    yeni++;
    var o = { g: p.g, s: OK_SURUM_, tur: p.tur, yol: p.yol, ad: p.dosya.getName() };
    try {
      var m = sfMetin_(p.dosya);
      o.v = p.tur === 'su' ? okSuAyristir_(m) : okToprakAyristir_(m);
    } catch (e) { o.hata = String(e && e.message || e).slice(0, 200); hata++; }
    kayit[p.id] = o;
  });
  Object.keys(kayit).forEach(function (id) { if (!mevcut[id]) delete kayit[id]; });
  kmJsonYaz_(OK_OCR_, kayit);
  return { kayit: kayit, yeni: yeni, kalan: kalan, hata: hata };
}

/** Su analiz raporu: işletme, numune / rapor tarihi, rapor no, incelenen parametreler, "Uygun Değil" sonuç sayısı. */
function okSuAyristir_(m) {
  var isl = /(PANAGRO[^\n]{0,30}?(ŞUBESİ|ERENTEPE|ASLIM|TAŞAĞIL|ŞEKERSÜT))/i.exec(m);
  var tarihler = (m.match(/\b\d{2}\/\d{2}\/\d{4}\b/g) || []).map(function (x) { return okTarih_(x); }).filter(String).sort();
  var no = /\b(\d{4}-[A-Z]-\d{2,6})\b/.exec(m);
  var parametreler = [['Koliform bakteri', /Koliform/i], ['E. coli', /Escherichia/i], ['Fekal enterokok', /Enterokok/i],
    ['Clostridium', /Clostridium/i], ['pH', /\bpH\b/], ['İletkenlik', /İletkenlik/i], ['Nitrat', /Nitrat/i], ['Nitrit', /Nitrit/i],
    ['Amonyum', /Amonyum/i], ['Sertlik', /Sertlik/i], ['Demir', /Demir/i], ['Arsenik', /Arsenik/i], ['Bulanıklık', /Bulan[ıi]kl[ıi]k/i]]
    .filter(function (p) { return p[1].test(m); }).map(function (p) { return p[0]; });
  return { isletme: isl ? okCiftlik_(isl[1]) : '', tarih: tarihler[0] || '', raporTarihi: tarihler[tarihler.length - 1] || '', raporNo: no ? no[1] : '',
    parametreler: parametreler,
    // Rapor dipnotundaki kısaltma açıklaması ("UD.:Uygun Değil") sayılmaz.
    uygunDegil: (m.replace(/UD\.?\s*:\s*Uygun\s+De[ğg]il/gi, '').match(/Uygun\s+De[ğg]il/gi) || []).length };
}

var OK_TOPRAK_ = [['Bünye', /^Bünye/i, '%'], ['Kireç', /^Kireç/i, '%'], ['pH', /^pH/, ''], ['Tuzluluk (EC)', /^EC\b/, 'mmhos/cm'],
  ['Toplam tuz', /^Toplam Tuz/i, '%'], ['Organik madde', /^Organik Madde/i, '%'], ['Fosfor (P₂O₅)', /Fosfor/i, 'kg/da'],
  ['Potasyum (K₂O)', /Potasyum/i, 'kg/da'], ['Kalsiyum', /^Ca \(|Kalsiyum/i, 'mg/kg'], ['Magnezyum', /Magnezyum/i, 'mg/kg'],
  ['Sodyum', /Sodyum/i, 'mg/kg'], ['Demir', /^Fe \(|Demir/i, 'mg/kg'], ['Çinko', /Çinko/i, 'mg/kg'], ['Bakır', /Bak[ıi]r/i, 'mg/kg'],
  ['Mangan', /Mangan/i, 'mg/kg']];
var OK_DEGERLENDIRME_ = /^(De[ğg]erlendirme\s+)?(ÇOK AZ|AZ|YETERL[İI]|FAZLA|ÇOK FAZLA|YÜKSEK|ORTA|DÜŞÜK|TUZSUZ|HAFİF TUZLU|TUZLU|K[İI]LL[İI].*|.*K[İI]REÇL[İI].*)$/i;

/** Toprak analiz raporu: rapordaki her parsel bloğu için tarih, parsel açıklaması ve değerler.
 *  Yazı tanıma sırası karışık olabildiğinden değerlendirme metni bulunamazsa boş bırakılır. */
function okToprakAyristir_(m) {
  return m.split(/TOPRAK ANAL[İI]Z RAPORU/i).slice(1).map(function (blok) {
    var sat = blok.split(/\n+/).map(function (x) { return x.trim(); }).filter(String);
    var tarih = '', parsel = '', ciftlik = '';
    for (var i = 0; i < sat.length && !tarih; i++) if (/^\d{2}\.\d{2}\.\d{4}$/.test(sat[i])) tarih = okTarih_(sat[i]);
    for (var j = 0; j < sat.length && !parsel; j++) if (/^(PARSEL\s*\d+|SOL\s*\d+|SAĞ\s*\d+|P[İI]VOT.*)$/i.test(sat[j])) parsel = sat[j].toLocaleUpperCase('tr');
    var cf = /(ASLIM|ŞEKERSÜT|ŞEKER SÜT|TAŞAĞIL|FİDANLIK|PANGEV)/i.exec(blok);
    if (cf) ciftlik = okCiftlik_(cf[1]);
    var degerler = [];
    OK_TOPRAK_.forEach(function (p) {
      for (var a = 0; a < sat.length; a++) {
        if (!p[1].test(sat[a])) continue;
        var v = null, d = '';
        for (var b = a + 1; b < Math.min(sat.length, a + 4) && v === null; b++) if (/^\d+[.,]?\d*$/.test(sat[b])) { v = Number(sat[b].replace(',', '.')); a = b; }
        if (v === null) continue;
        for (var c = a + 1; c < Math.min(sat.length, a + 5); c++) {
          if (OK_TOPRAK_.some(function (q) { return q[1].test(sat[c]); })) break;
          if (OK_DEGERLENDIRME_.test(sat[c])) { d = sat[c].replace(/^De[ğg]erlendirme\s+/i, ''); break; }
        }
        degerler.push({ ad: p[0], deger: v, birim: p[2], degerlendirme: d });
        break;
      }
    });
    return { tarih: tarih, ciftlik: ciftlik, parsel: parsel, degerler: degerler };
  }).filter(function (x) { return x.degerler.length; });
}

function okAnalizOzet_(kayit) {
  var su = [], toprak = [], hata = [];
  Object.keys(kayit).forEach(function (id) {
    var k = kayit[id];
    if (k.tur !== 'su' && k.tur !== 'toprak') return;
    if (k.hata) { hata.push(k.ad + ': ' + k.hata); return; }
    if (k.tur === 'su') { var s = k.v; s.dosya = k.ad; if (!s.isletme && k.yol && k.yol.length) s.isletme = okCiftlik_(k.yol[k.yol.length - 1]); su.push(s); }
    else k.v.forEach(function (p) { p.dosya = k.ad; toprak.push(p); });
  });
  su.sort(function (a, b) { return a.tarih < b.tarih ? 1 : -1; });
  return { su: su, toprak: toprak, okunamadi: hata };
}

/** TMO'ya satılan buğday tablosu (Özet sayfası): tarih, kg, tutar. Satış faturalarıyla karşılaştırma için. */
function okTmoBugday_() {
  var d = okTablo_(OK_TMO_ID_)['Özet'] || [], tmo = [];
  for (var r = 1; r < d.length; r++) {
    var tar = okTarih_(d[r][0]);
    if (tar) tmo.push({ tarih: tar, kg: okSayi_(d[r][1]), tutar: okSayi_(d[r][2]) });
  }
  return { tmoBugday: tmo };
}
