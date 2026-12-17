// RasyonSap.gs — SAP "Çiftlik Rasyon Tüketim Raporu" aylık dökümleri (17.12.2026 kararı).
// Kaynak: "01 – Rasyon ve Yem" klasöründeki "Rasyon Tüketim Raporu <ay> <yıl>.XLSX" dosyaları (her ay başında SAP'tan
// dışa aktarılır). Her satır bir hayvanın (Satıcı partisi) bir yem kalemine ay sonu rasyon tüketimidir (işlem türü Z09).
// Rapor besi (maliyet tipi B), düve (D) ve buzağı (Y) gruplarını kapsar; sağmal inek rasyonu hayvan başına işlenmez.
// Çıktı rasyon_sap.json: üretim yeri × ay × maliyet tipi × cins için farklı hayvan sayısı ve üretim yeri × malzeme × ay
// için toplam tüketim. Aynı ay birden çok dosyada varsa en yeni dosyanın verisi alınır.
// KVKK: Yalnızca tarih, hayvan partisi (yalnızca sayılır, saklanmaz), malzeme, üretim yeri, işlem türü, miktar, birim,
//   cins ve maliyet tipi sütunları okunur. Sipariş, belge ve masraf yeri sütunlarına erişilmez; kişisel veri yoktur.

var RT_KLASOR_ = '1aYcqQ3yJi3GqmZA2i2G3Nw8qzYkttn8W';
var RT_DOSYA_ = 'rasyon_sap.json';
var RT_SURUM_ = 1;
var RT_SUTUNLAR_ = {
  tarih: 'Kayıt tarihi', hayvan: 'Satıcı partisi', kod: 'Malzeme', metin: 'Malzeme kısa metni', uy: 'Üretim yeri',
  islem: 'İşlem türü', miktar: 'Miktar', birim: 'Temel ölçü birimi', cins: 'Cins tanım', tip: 'Maliyet tipi'
};

function rasyonSapIsle_(yeniden) {
  var it = DriveApp.getFolderById(RT_KLASOR_).getFiles(), dosyalar = [];
  while (it.hasNext()) {
    var f = it.next();
    if (/rasyon t[üu]ketim raporu/i.test(f.getName()) && /\.xlsx?$/i.test(f.getName())) dosyalar.push(f);
  }
  if (!dosyalar.length) return 'Rasyon Tüketim Raporu dökümü bulunamadı.';
  dosyalar.sort(function (a, b) { return a.getLastUpdated() - b.getLastUpdated(); });   // eskiden yeniye: yeni ay verisi üste yazar
  var imza = dosyalar.map(function (f) { return f.getId() + ':' + f.getLastUpdated().getTime(); }).join(',') + ':s' + RT_SURUM_;
  var eski = kmJsonOku_(RT_DOSYA_, null);
  if (!yeniden && eski && eski.imza === imza) return 'Güncel (' + dosyalar.length + ' dosya).';

  var aylar = {}, malzeme = {}, hatalar = [];
  dosyalar.forEach(function (f) {
    try {
      var d = kaynakDonustur_(f);
      if (!d || d.hata) throw new Error('E-Tabloya çevrilemedi: ' + (d && d.hata));
      var sh = SpreadsheetApp.openById(d.id).getSheets()[0], bs = sapSutunlar_(sh, RT_SUTUNLAR_);
      var n = sh.getLastRow() - bs.satir;
      if (n <= 0) return;
      var v = {};
      // Yalnızca gerekli sütunlar tek tek okunur (sipariş ve belge sütunlarına erişilmez).
      Object.keys(bs.sut).forEach(function (a) { v[a] = sh.getRange(bs.satir + 1, bs.sut[a], n, 1).getValues(); });
      var buDosya = {};
      for (var i = 0; i < n; i++) {
        var ay = mb51Ay_(v.tarih[i][0]), uy = String(v.uy[i][0]).trim(), p = String(v.hayvan[i][0]).trim();
        if (!ay || !uy) continue;
        var a = buDosya[ay] || (buDosya[ay] = { hayvan: {}, grup: {}, tuketim: {} });
        if (p) {
          (a.hayvan[uy] || (a.hayvan[uy] = {}))[p] = 1;
          var g = uy + '|' + String(v.tip[i][0]).trim() + '|' + String(v.cins[i][0]).trim();
          (a.grup[g] || (a.grup[g] = {}))[p] = 1;
        }
        var kod = String(v.kod[i][0]).trim(), m = Number(v.miktar[i][0]);
        if (kod && isFinite(m) && m !== 0) {
          var k = uy + '|' + kod;
          a.tuketim[k] = (a.tuketim[k] || 0) + m;
          if (!malzeme[kod]) malzeme[kod] = [String(v.metin[i][0]).trim(), String(v.birim[i][0]).trim()];
        }
      }
      Object.keys(buDosya).forEach(function (ay) { aylar[ay] = { dosya: f.getName(), veri: buDosya[ay] }; });
    } catch (e) {
      hatalar.push(f.getName() + ': ' + e);
    }
  });

  var hayvan = [], grup = [], tuketim = [];
  Object.keys(aylar).sort().forEach(function (ay) {
    var a = aylar[ay].veri;
    Object.keys(a.hayvan).sort().forEach(function (uy) { hayvan.push([uy, ay, Object.keys(a.hayvan[uy]).length]); });
    Object.keys(a.grup).sort().forEach(function (g) { var q = g.split('|'); grup.push([q[0], ay, q[1], q[2], Object.keys(a.grup[g]).length]); });
    Object.keys(a.tuketim).sort().forEach(function (k) { var q = k.split('|'); tuketim.push([q[0], q[1], ay, Math.round(a.tuketim[k] * 1000) / 1000]); });
  });
  kmJsonYaz_(RT_DOSYA_, {
    surum: RT_SURUM_, imza: imza, tarih: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"),
    dosyalar: dosyalar.map(function (f) { return f.getName(); }), hatalar: hatalar,
    // [üretim yeri, "yyyy-MM", farklı hayvan sayısı]
    hayvan: hayvan,
    // [üretim yeri, "yyyy-MM", maliyet tipi, cins, farklı hayvan sayısı]
    grup: grup,
    // [üretim yeri, malzeme kodu, "yyyy-MM", toplam tüketim (temel ölçü biriminde)]
    tuketim: tuketim,
    malzeme: malzeme
  });
  return dosyalar.length + ' dosya okundu: ' + Object.keys(aylar).length + ' ay, ' + hayvan.length + ' üretim yeri-ay.' +
    (hatalar.length ? ' Okunamayan: ' + hatalar.join('; ') : '');
}
