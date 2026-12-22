// PiyasaHava.gs — Piyasa, hava durumu ve kurum duyuruları (17.12.2026 kararı).
//
// Kaynak: Panagro Drive › "Piyasa ve Duyuru Takibi" Google E-Tablosu. Tabloyu Claude hesabındaki iki zamanlanmış görev doldurur:
// hava durumu her akşam 19:37 (çiftlik ve arazi konumları), Konya Ticaret Borsası günlük bülteni hafta içi 17:43,
// TMO / hayvancılık / girdi fiyatları ve kurum duyuruları cuma günleri. Tablonun bütün satır ve sütunları okunur.
//
// Çıktı: uygulama veri klasöründe "piyasa_hava.json" (uygulama "dosyalar.piyasa_hava" olarak okur). Uygulamada
// Ortak › Piyasa ve Hava menüsü (Hava, Ürün, Hayvancılık, Girdi, Duyuru sekmeleri).
//
// KVKK: tabloda yalnızca kamuya açık piyasa fiyatı, hava tahmini ve kurum duyurusu bulunur; kişisel veri yoktur.

var PH_SONUC_ = 'piyasa_hava.json';
var PH_TABLO_ID_ = '1bLmLNhMrh4pl9GnLe-2ldEQD0TTBcsqIkNRcaWRaWi0';   // Piyasa ve Duyuru Takibi

// Sayfa → [anahtar, sütun alanları (sırayla), sayısal alanlar]
var PH_SAYFALAR_ = [
  ['hava', 'Hava Durumu', ['tarih', 'bolge', 'enDusuk', 'enYuksek', 'yagis', 'olasilik', 'ruzgar', 'hamle', 'risk', 'kaynak'],
    ['enDusuk', 'enYuksek', 'yagis', 'olasilik', 'ruzgar', 'hamle']],
  ['borsa', 'Borsa Fiyatları', ['tarih', 'borsa', 'urun', 'enAz', 'enCok', 'ortalama', 'miktar', 'kaynak'],
    ['enAz', 'enCok', 'ortalama', 'miktar']],
  ['hayvancilik', 'Hayvancılık Fiyatları', ['tarih', 'kalem', 'deger', 'birim', 'kurum', 'degisim', 'kaynak'], ['deger', 'degisim']],
  ['girdi', 'Girdi Fiyatları', ['tarih', 'kalem', 'deger', 'birim', 'kurum', 'degisim', 'kaynak'], ['deger', 'degisim']],
  ['duyurular', 'Duyurular', ['tarih', 'konu', 'kurum', 'ozet', 'sonTarih', 'onem', 'baglanti'], []],
  // 22.12.2026: KTB aylık (2026) ve yıllık (2021–2025) bültenlerinden ürün bazında ağırlıklı ortalamalar.
  ['gecmis', 'Borsa Aylık Ortalamalar', ['donem', 'tur', 'urun', 'birim', 'enAz', 'enCok', 'ortalama', 'miktar', 'degisim', 'kaynak'],
    ['enAz', 'enCok', 'ortalama', 'miktar', 'degisim']]
];

/** Zamanlanmış iş: tablonun tamamını okuyup piyasa_hava.json'ı yeniden yazar. */
function phGuncelle_() {
  var ss = SpreadsheetApp.openById(PH_TABLO_ID_);
  var o = { surum: 1, zaman: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm"), hatalar: [] }, sayim = [];
  PH_SAYFALAR_.forEach(function (t) {
    try {
      o[t[0]] = phSayfa_(ss.getSheetByName(t[1]), t[2], t[3]);
      sayim.push(t[1] + ' ' + o[t[0]].length);
    } catch (e) {
      o[t[0]] = [];
      o.hatalar.push(t[1] + ': ' + String(e && e.message || e).slice(0, 200));
    }
  });
  kmJsonYaz_(PH_SONUC_, o);
  try { var f = kmVeriDosyasi_(PH_SONUC_); if (f) CacheService.getScriptCache().remove('dosya_piyasa_hava_' + f.getId() + '_n'); } catch (e) {}
  return 'Piyasa ve hava verisi güncellendi (' + sayim.join(', ') + ')' + (o.hatalar.length ? '; okunamayan: ' + o.hatalar.join(' | ').slice(0, 150) : '') + '.';
}

/** Başlık satırından sonraki bütün satırlar → [{alan: değer}]. Tarih hücreleri "gg.aa.yyyy" ve sıralama için "gun" (yyyy-aa-gg). */
function phSayfa_(sh, alanlar, sayisal) {
  if (!sh) throw new Error('sayfa bulunamadı');
  var r = sh.getLastRow(), l = [];
  if (r < 2) return l;
  var rg = sh.getRange(2, 1, r - 1, alanlar.length), h = rg.getValues(), g = rg.getDisplayValues();
  for (var i = 0; i < h.length; i++) {
    if (!g[i].join('').trim()) continue;
    var x = {};
    for (var j = 0; j < alanlar.length; j++) {
      var a = alanlar[j], v = h[i][j];
      if (v instanceof Date) {
        x[a] = Utilities.formatDate(v, TZ_, 'dd.MM.yyyy');
        if (a === 'tarih') x.gun = Utilities.formatDate(v, TZ_, 'yyyy-MM-dd');
      } else if (sayisal.indexOf(a) >= 0) {
        x[a] = phSayi_(v);
      } else {
        x[a] = String(g[i][j] || '').trim();
        if (a === 'tarih') x.gun = phGun_(x[a]);
      }
    }
    l.push(x);
  }
  return l;
}

/** Sayı hücresi: sayı ya da "15,8365" / "%5,2" gibi metin. Boş ise null. */
function phSayi_(v) {
  if (typeof v === 'number') return v;
  var s = String(v || '').replace(/[%\s]/g, '').replace(/^\+/, '');
  if (!s) return null;
  if (/^-?\d{1,3}(\.\d{3})+(,\d+)?$/.test(s)) s = s.replace(/\./g, '');
  s = s.replace(',', '.');
  return /^-?\d+(\.\d+)?$/.test(s) ? Number(s) : null;
}

/** "gg.aa.yyyy" → "yyyy-aa-gg" (tanınmazsa boş). */
function phGun_(s) {
  var m = /^(\d{1,2})[.\/](\d{1,2})[.\/](\d{4})/.exec(s);
  return m ? m[3] + '-' + ('0' + m[2]).slice(-2) + '-' + ('0' + m[1]).slice(-2) : '';
}
