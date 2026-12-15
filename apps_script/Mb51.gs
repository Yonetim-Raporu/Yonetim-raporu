// Mb51.gs — SAP MB51 (malzeme hareketleri) dökümünden malzeme listesi güncellemesi (15.12.2026 kararı).
// Her ay SAP'tan alınan MB51 dökümü Drive'a yüklenir (adında "mb51" geçer). Sunucu en yeni dökümü okur; dökümde geçip
// satın alma dosyasındaki "SAP MALZEME" sayfasında bulunmayan malzeme kodlarını (kod, kısa metin, ölçü birimi) listenin
// sonuna ekler; talep formunda seçilebilir olurlar. Mevcut satırlar değiştirilmez. (MIGO kontrolü kurulmadı: kullanıcı kararı.)
// Büyük döküm (600 bin satır) birkaç turda okunur; tur süresi dolunca 1 dakika sonra kaldığı yerden devam eder.
// KVKK: Yalnızca malzeme kodu, kısa metin ve ölçü birimi sütunları okunur. "Kullanıcının adı" sütununa hiç erişilmez.
//   Kişisel veri saklanmaz ve gönderilmez.

var MB51_DURUM_DOSYA_ = 'mb51_durum.json';
var MB51_SATIN_ALMA_ADI_ = 'Satın Alma Talep Takip – Tarım ve Hayvancılık';
var MB51_PARCA_ = 40000;
var MB51_SUTUNLAR_ = { kod: 'Malzeme', birim: 'Giriş ölçü birimi', metin: 'Malzeme kısa metni' };

/** En yeni MB51 dökümü (E-Tablo; Excel ise E-Tablo kopyası). { f, tablo } ya da null. */
function mb51Dosya_() {
  var en = null, it = DriveApp.searchFiles("title contains 'mb51' and trashed = false");
  while (it.hasNext()) {
    var f = it.next(), mt = f.getMimeType();
    if (mt !== MimeType.GOOGLE_SHEETS && !/spreadsheetml|ms-excel/.test(mt)) continue;
    if (!en || f.getLastUpdated() > en.getLastUpdated()) en = f;
  }
  if (!en) return null;
  var d = kaynakDonustur_(en);
  if (!d || d.hata) throw new Error('MB51 dökümü E-Tabloya çevrilemedi: ' + (d && d.hata));
  return { f: en, tablo: SpreadsheetApp.openById(d.id) };
}

/** Bir tur okuma. Bitince SAP MALZEME listesini günceller. Sonuç metni döner. */
function mb51Isle_(yeniden) {
  var bas = Date.now(), k = mb51Dosya_();
  if (!k) return 'MB51 dökümü bulunamadı (adında "mb51" geçen tablo yok).';
  var imza = k.f.getId() + ':' + k.f.getLastUpdated().getTime();
  var dur = kmJsonOku_(MB51_DURUM_DOSYA_, null);
  if (!yeniden && dur && dur.imza === imza && dur.bitti) return 'Güncel (' + k.f.getName() + ').';
  if (yeniden || !dur || dur.imza !== imza) dur = { imza: imza, dosya: k.f.getName(), satir: 2, malzeme: {}, bitti: false };
  var sh = k.tablo.getSheets()[0], son = sh.getLastRow();
  var bas1 = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0].map(function (x) { return String(x).trim(); }), sut = {};
  Object.keys(MB51_SUTUNLAR_).forEach(function (a) {
    var i = bas1.indexOf(MB51_SUTUNLAR_[a]);
    if (i < 0) throw new Error('MB51 dökümünde "' + MB51_SUTUNLAR_[a] + '" sütunu yok.');
    sut[a] = i + 1;
  });
  while (dur.satir <= son) {
    if (Date.now() - bas > 240000) {
      kmJsonYaz_(MB51_DURUM_DOSYA_, dur);
      ScriptApp.newTrigger('mb51Devam_').timeBased().after(60 * 1000).create();
      return dur.dosya + ': ' + (dur.satir - 2) + ' / ' + (son - 1) + ' satır okundu; okuma arka planda sürüyor.';
    }
    var n = Math.min(MB51_PARCA_, son - dur.satir + 1), v = {};
    // Yalnızca gerekli sütunlar tek tek okunur (kullanıcı adı sütununa hiç erişilmez).
    Object.keys(sut).forEach(function (a) { v[a] = sh.getRange(dur.satir, sut[a], n, 1).getValues(); });
    for (var i = 0; i < n; i++) {
      var kod = String(v.kod[i][0]).trim();
      if (kod && /^\d+$/.test(kod)) dur.malzeme[kod] = [String(v.metin[i][0]).trim(), String(v.birim[i][0]).trim()];
    }
    dur.satir += n;
  }
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'mb51Devam_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  var sonuc = mb51MalzemeGuncelle_(dur);
  dur.bitti = true;
  dur.malzeme = {};   // durum dosyası küçük tutulur (liste satın alma dosyasına yazıldı)
  kmJsonYaz_(MB51_DURUM_DOSYA_, dur);
  return dur.dosya + ' okundu. ' + sonuc;
}
function mb51Devam_() {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'mb51Devam_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ziKayitEkle_('mb51', { zaman: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"), sure: 0, durum: 'tamam',
    mesaj: String(mb51Isle_(false)).slice(0, 300), elle: false });
}

/** Satın alma dosyası › SAP MALZEME: listede olmayan kodlar sona eklenir (A kod, B kısa metin, C ölçü birimi). */
function mb51MalzemeGuncelle_(dur) {
  var it = DriveApp.searchFiles("title = '" + MB51_SATIN_ALMA_ADI_ + "' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
  if (!it.hasNext()) return 'Satın alma dosyası bulunamadı.';
  var ml = SpreadsheetApp.open(it.next()).getSheetByName('SAP MALZEME');
  if (!ml) return 'Satın alma dosyasında SAP MALZEME sayfası yok.';
  var sonM = ml.getLastRow(), var_ = {};
  if (sonM > 1) ml.getRange(2, 1, sonM - 1, 1).getValues().forEach(function (r) { var_[String(r[0]).trim()] = true; });
  var yeni = Object.keys(dur.malzeme).filter(function (kd) { return !var_[kd]; }).sort()
    .map(function (kd) { return [kd, dur.malzeme[kd][0], dur.malzeme[kd][1]]; });
  if (yeni.length) {
    if (ml.getMaxRows() < sonM + yeni.length) ml.insertRowsAfter(ml.getMaxRows(), sonM + yeni.length - ml.getMaxRows());
    ml.getRange(sonM + 1, 1, yeni.length, 3).setValues(yeni);
  }
  return 'SAP MALZEME listesine ' + yeni.length + ' yeni malzeme eklendi.';
}
