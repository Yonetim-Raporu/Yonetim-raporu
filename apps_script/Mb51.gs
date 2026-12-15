// Mb51.gs — SAP MB51 (malzeme hareketleri) dökümü (15.12.2026 kararı). Her ay SAP'tan alınan MB51 dökümü Drive'a yüklenir
// (adında "mb51" geçer). Sunucu en yeni dökümü okur:
// • MIGO eşleştirmesi: 2025 ve sonrasındaki mal girişleri (hareket türü 101, belge no 5000……) satın alma dosyasındaki
//   gizli "SAP_MIGO" sayfasına yazılır; AKTARILANLAR sayfasındaki "SAP KONTROLÜ (MB51)" sütunu her talebin MIGO numarasını
//   bu listeyle karşılaştırır (SAP'ta var / üretim yeri farklı / MB51'de yok).
// • Malzeme listesi: MB51'de geçip satın alma dosyasındaki "SAP MALZEME" sayfasında bulunmayan malzeme kodları (kod, kısa
//   metin, ölçü birimi) listeye eklenir; talep formunda seçilebilir olur. Mevcut satırlar değiştirilmez.
// Büyük döküm (600 bin satır) birkaç turda okunur; tur süresi dolunca 1 dakika sonra kaldığı yerden devam eder.
// KVKK: Yalnızca malzeme, üretim yeri, hareket türü, belge no, kayıt tarihi, miktar birimi ve kısa metin sütunları okunur.
//   "Kullanıcının adı" sütunu hiç okunmaz. Kişisel veri saklanmaz ve gönderilmez.

var MB51_ILK_YIL_ = 2025;
var MB51_DURUM_DOSYA_ = 'mb51_durum.json';
var MB51_SATIN_ALMA_ADI_ = 'Satın Alma Talep Takip – Tarım ve Hayvancılık';
var MB51_PARCA_ = 40000;
var MB51_SUTUNLAR_ = { kod: 'Malzeme', uy: 'Üretim yeri', hareket: 'İşlem türü', belge: 'Malzeme belgesi', tarih: 'Kayıt tarihi',
  birim: 'Giriş ölçü birimi', metin: 'Malzeme kısa metni' };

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

function mb51Yil_(v) {
  if (v instanceof Date) return v.getFullYear();
  var s = String(v || ''), m = s.match(/(20\d\d)/);
  return m ? +m[1] : 0;
}
function mb51Tarih_(v) {
  if (v instanceof Date) return Utilities.formatDate(v, 'Europe/Istanbul', 'dd.MM.yyyy');
  var s = String(v || '').trim(), m = s.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/);  // SAP Excel: ay/gün/yıl
  return m ? ('0' + m[2]).slice(-2) + '.' + ('0' + m[1]).slice(-2) + '.' + m[3] : s;
}

/** Bir tur okuma. Bitince satın alma dosyasını günceller. Sonuç metni döner. */
function mb51Isle_(yeniden) {
  var bas = Date.now(), k = mb51Dosya_();
  if (!k) return 'MB51 dökümü bulunamadı (adında "mb51" geçen tablo yok).';
  var imza = k.f.getId() + ':' + k.f.getLastUpdated().getTime();
  var dur = kmJsonOku_(MB51_DURUM_DOSYA_, null);
  if (!yeniden && dur && dur.imza === imza && dur.bitti) return 'Güncel (' + k.f.getName() + ').';
  if (yeniden || !dur || dur.imza !== imza) dur = { imza: imza, dosya: k.f.getName(), satir: 2, migo: {}, malzeme: {}, sonTarih: '', bitti: false };
  var sh = k.tablo.getSheets()[0], son = sh.getLastRow(), bas1 = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0];
  var sut = {};
  Object.keys(MB51_SUTUNLAR_).forEach(function (a) {
    var i = bas1.map(function (x) { return String(x).trim(); }).indexOf(MB51_SUTUNLAR_[a]);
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
      var kod = String(v.kod[i][0]).trim(), uy = String(v.uy[i][0]).trim(), hr = String(v.hareket[i][0]).trim();
      var belge = String(v.belge[i][0]).trim(), yil = mb51Yil_(v.tarih[i][0]);
      if (kod && /^\d+$/.test(kod)) dur.malzeme[kod] = [String(v.metin[i][0]).trim(), String(v.birim[i][0]).trim()];
      if (yil >= MB51_ILK_YIL_ && hr === '101' && /^5\d{9}$/.test(belge)) {
        var t = mb51Tarih_(v.tarih[i][0]), x = dur.migo[belge];
        if (!x) dur.migo[belge] = [uy, t];
        else if (x[0].split('/').indexOf(uy) < 0) x[0] += '/' + uy;   // aynı belgede birden çok üretim yeri
        var sira = t.split('.').reverse().join('');
        if (sira > (dur.sonTarih || '').split('.').reverse().join('')) dur.sonTarih = t;
      }
    }
    dur.satir += n;
  }
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'mb51Devam_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  var sonuc = mb51SatinAlmaGuncelle_(dur);
  dur.bitti = true;
  dur.malzeme = {};   // durum dosyası küçük tutulur (liste satın alma dosyasına yazıldı)
  kmJsonYaz_(MB51_DURUM_DOSYA_, dur);
  return dur.dosya + ' okundu: ' + Object.keys(dur.migo).length + ' MIGO belgesi (2025 ve sonrası, son kayıt ' + dur.sonTarih + '). ' + sonuc;
}
function mb51Devam_() {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'mb51Devam_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ziKayitEkle_('mb51', { zaman: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"), sure: 0, durum: 'tamam',
    mesaj: String(mb51Isle_(false)).slice(0, 300), elle: false });
}

/** Satın alma dosyası: SAP_MIGO (gizli) sayfası, AKTARILANLAR'daki kontrol sütunu ve SAP MALZEME listesine yeni kodlar. */
function mb51SatinAlmaGuncelle_(dur) {
  var it = DriveApp.searchFiles("title = '" + MB51_SATIN_ALMA_ADI_ + "' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
  if (!it.hasNext()) return 'Satın alma dosyası bulunamadı.';
  var ss = SpreadsheetApp.open(it.next());
  // 1) SAP_MIGO: A MIGO no, B üretim yeri, C kayıt tarihi; E1 döküm son tarihi.
  var mg = ss.getSheetByName('SAP_MIGO') || ss.insertSheet('SAP_MIGO');
  mg.clear();
  var l = Object.keys(dur.migo).sort().map(function (b) { return [b, dur.migo[b][0], dur.migo[b][1]]; });
  mg.getRange(1, 1, 1, 5).setValues([['MIGO NO', 'ÜRETİM YERİ', 'KAYIT TARİHİ', '', dur.sonTarih]]);
  if (l.length) {
    if (mg.getMaxRows() < l.length + 1) mg.insertRowsAfter(mg.getMaxRows(), l.length + 1 - mg.getMaxRows());
    mg.getRange(2, 1, l.length, 3).setNumberFormat('@').setValues(l);
  }
  mg.hideSheet();
  // 2) AKTARILANLAR › AG: SAP KONTROLÜ (MB51). W = MIGO NO, Z = ÜRETİM YERİ (aktarım A–AF'ye yazar; AG'ye yazılmaz).
  var ars = ss.getSheetByName('AKTARILANLAR'), not = '';
  if (ars) {
    if (ars.getMaxColumns() < 33) ars.insertColumnsAfter(ars.getMaxColumns(), 33 - ars.getMaxColumns());
    ars.getRange('AG1').setValue('SAP KONTROLÜ (MB51)').setFontWeight('bold');
    ars.getRange('AG2').setFormula('=ARRAYFORMULA(IF(W2:W="","",IFERROR(IF(REGEXMATCH("/"&VLOOKUP(TO_TEXT(W2:W),SAP_MIGO!A:B,2,FALSE)&"/","/"&TO_TEXT(Z2:Z)&"/"),' +
      '"SAP\'ta var","SAP\'ta var – üretim yeri farklı ("&VLOOKUP(TO_TEXT(W2:W),SAP_MIGO!A:B,2,FALSE)&")"),"MB51\'de yok (döküm son kaydı: "&SAP_MIGO!E1&")")))');
    not = 'AKTARILANLAR › SAP KONTROLÜ güncel.';
  }
  // 3) SAP MALZEME: yeni kodlar sona eklenir.
  var ml = ss.getSheetByName('SAP MALZEME'), eklenen = 0;
  if (ml) {
    var sonM = ml.getLastRow(), var_ = {};
    if (sonM > 1) ml.getRange(2, 1, sonM - 1, 1).getValues().forEach(function (r) { var_[String(r[0]).trim()] = true; });
    var yeni = Object.keys(dur.malzeme).filter(function (kd) { return !var_[kd]; }).sort()
      .map(function (kd) { return [kd, dur.malzeme[kd][0], dur.malzeme[kd][1]]; });
    if (yeni.length) {
      if (ml.getMaxRows() < sonM + yeni.length) ml.insertRowsAfter(ml.getMaxRows(), sonM + yeni.length - ml.getMaxRows());
      ml.getRange(sonM + 1, 1, yeni.length, 3).setValues(yeni);
      eklenen = yeni.length;
    }
  }
  return not + ' SAP MALZEME listesine ' + eklenen + ' yeni malzeme eklendi.';
}
