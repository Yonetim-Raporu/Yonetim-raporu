// Mb51.gs — SAP malzeme listesi: MM60 (malzeme ana verisi) ve MB51 (malzeme hareketleri) dökümleri (15.12.2026 kararı).
// Satın alma dosyasındaki "SAP MALZEME" listesi (talep formundaki malzeme seçimi) bir formülle "SAP_HAM" sayfasından
// oluşur; formül yalnızca işletmenin üretim yerlerini alır. Bu yüzden iki iş de yalnızca SAP_HAM sayfasına yazar,
// SAP MALZEME sayfasına doğrudan yazılmaz (formül çıktısıyla çakışmasın).
//   MM60: En yeni MM60 dökümü (adında "mm60" geçer) okunur; SAP_HAM sayfası bu dökümle yenilenir. SAP'ta tanımlı
//     tüm malzemeler listeye gelir (hiç hareket görmemiş olanlar dahil).
//   MB51: En yeni MB51 dökümü (adında "mb51" geçer) okunur; hareket görmüş ama son MM60 dökümünde bulunmayan
//     malzemeler SAP_HAM sonuna eklenir. Bu ekler ayrıca saklanır; MM60 yenilendiğinde kaybolmaz, MM60'ta
//     görününce listeden kendiliğinden çıkar (tekrar etmez). (MIGO kontrolü kurulmadı: kullanıcı kararı.)
// Büyük MB51 dökümü (600 bin satır) birkaç turda okunur; tur süresi dolunca 1 dakika sonra kaldığı yerden devam eder.
// KVKK: Yalnızca malzeme kodu, kısa metin, üretim yeri ve ölçü birimi sütunları okunur. MB51'deki "Kullanıcının adı"
//   ve MM60'taki "Yaratan" sütunlarına hiç erişilmez. Kişisel veri saklanmaz ve gönderilmez.

var MB51_DURUM_DOSYA_ = 'mb51_durum.json';
var MB51_EKLER_DOSYA_ = 'mb51_ekler.json';
var MM60_DURUM_DOSYA_ = 'mm60_durum.json';
var MB51_SATIN_ALMA_ADI_ = 'Satın Alma Talep Takip – Tarım ve Hayvancılık';
var MB51_PARCA_ = 40000;
var MB51_SUTUNLAR_ = { kod: 'Malzeme', uy: 'Üretim yeri', birim: 'Giriş ölçü birimi', metin: 'Malzeme kısa metni' };
var MM60_SUTUNLAR_ = { kod: 'Malzeme', metin: 'Malzeme kısa metni', uy: 'ÜY', birim: 'TÖB' };
var SAP_HAM_ILK_ = 5;   // SAP_HAM: 4. satır başlık, veri 5. satırdan başlar (SAP MALZEME formülü A5:D okur)

/** Adında `anahtar` geçen en yeni döküm (E-Tablo; Excel ise E-Tablo kopyası). { f, tablo } ya da null. */
function sapDokum_(anahtar) {
  var en = null, it = DriveApp.searchFiles("title contains '" + anahtar + "' and trashed = false");
  while (it.hasNext()) {
    var f = it.next(), mt = f.getMimeType();
    if (mt !== MimeType.GOOGLE_SHEETS && !/spreadsheetml|ms-excel/.test(mt)) continue;
    if (/\(kopya\)/.test(f.getName())) continue;   // otomatik dönüştürme kopyaları
    if (!en || f.getLastUpdated() > en.getLastUpdated()) en = f;
  }
  if (!en) return null;
  var d = kaynakDonustur_(en);
  if (!d || d.hata) throw new Error(anahtar.toUpperCase() + ' dökümü E-Tabloya çevrilemedi: ' + (d && d.hata));
  return { f: en, tablo: SpreadsheetApp.openById(d.id) };
}

/** Satın alma dosyası › SAP_HAM sayfası. */
function sapHam_() {
  var it = DriveApp.searchFiles("title = '" + MB51_SATIN_ALMA_ADI_ + "' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
  if (!it.hasNext()) throw new Error('Satın alma dosyası bulunamadı.');
  var sh = SpreadsheetApp.open(it.next()).getSheetByName('SAP_HAM');
  if (!sh) throw new Error('Satın alma dosyasında SAP_HAM sayfası yok.');
  return sh;
}

function sapSayi_(x) { var s = String(x).trim(); return /^\d+$/.test(s) ? Number(s) : s; }

/** Başlık satırında istenen sütunların numaraları (1'den). Başlık ilk 10 satırda aranır. */
function sapSutunlar_(sh, istenen) {
  var lc = sh.getLastColumn(), ust = sh.getRange(1, 1, Math.min(10, sh.getLastRow()), lc).getValues();
  for (var r = 0; r < ust.length; r++) {
    var b = ust[r].map(function (x) { return String(x).trim(); }), sut = {}, tam = true;
    Object.keys(istenen).forEach(function (a) { var i = b.indexOf(istenen[a]); if (i < 0) tam = false; else sut[a] = i + 1; });
    if (tam) return { satir: r + 1, sut: sut };
  }
  throw new Error('Dökümde beklenen sütunlar bulunamadı: ' + Object.keys(istenen).map(function (a) { return istenen[a]; }).join(', ') + '.');
}

// ---------------------------------------------------------------------------------------------------------------
// MM60

function mm60Isle_(yeniden) {
  var k = sapDokum_('mm60');
  if (!k) return 'MM60 dökümü bulunamadı (adında "mm60" geçen tablo yok).';
  var imza = k.f.getId() + ':' + k.f.getLastUpdated().getTime();
  var dur = kmJsonOku_(MM60_DURUM_DOSYA_, null);
  if (!yeniden && dur && dur.imza === imza) return 'Güncel (' + k.f.getName() + ').';
  var sh = k.tablo.getSheets()[0], bs = sapSutunlar_(sh, MM60_SUTUNLAR_), son = sh.getLastRow();
  var n = son - bs.satir, v = {};
  if (n < 1) return k.f.getName() + ': veri satırı yok; SAP_HAM değiştirilmedi.';
  // Yalnızca gerekli sütunlar tek tek okunur ("Yaratan" sütununa erişilmez).
  Object.keys(bs.sut).forEach(function (a) { v[a] = sh.getRange(bs.satir + 1, bs.sut[a], n, 1).getValues(); });
  var satirlar = [], cift = {}, kodlar = {};
  for (var i = 0; i < n; i++) {
    var kod = String(v.kod[i][0]).trim();
    if (!/^\d+$/.test(kod)) continue;
    var uy = String(v.uy[i][0]).trim(), a = kod + '|' + uy;
    kodlar[kod] = true;
    if (cift[a]) continue;   // aynı malzemenin değerleme türü satırları tek satıra iner
    cift[a] = true;
    satirlar.push([Number(kod), String(v.metin[i][0]).trim(), sapSayi_(uy), String(v.birim[i][0]).trim()]);
  }
  var ham = sapHam_(), sonH = ham.getLastRow(), eskiKod = {};
  if (sonH >= SAP_HAM_ILK_) ham.getRange(SAP_HAM_ILK_, 1, sonH - SAP_HAM_ILK_ + 1, 1).getValues()
    .forEach(function (r) { var s = String(r[0]).trim(); if (s) eskiKod[s] = true; });
  var ekler = kmJsonOku_(MB51_EKLER_DOSYA_, {}), ekSay = 0;
  Object.keys(ekler).forEach(function (a) { delete eskiKod[a.split('|')[0]]; });   // karşılaştırma yalnızca MM60 satırlarıyla
  var yeniSay = Object.keys(kodlar).length, eskiSay = Object.keys(eskiKod).length;
  if (yeniSay < eskiSay * 0.9) {
    return k.f.getName() + ': ' + yeniSay + ' malzeme kodu var, mevcut listede ' + eskiSay + '. Döküm eksik görünüyor; SAP_HAM değiştirilmedi.';
  }
  // MB51 ekleri: MM60'ta henüz olmayanlar korunur, MM60'a girenler ek listesinden çıkar.
  Object.keys(ekler).forEach(function (a) {
    if (cift[a]) { delete ekler[a]; return; }
    var p = a.split('|');
    satirlar.push([Number(p[0]), ekler[a][0], sapSayi_(p[1]), ekler[a][1]]);
    ekSay++;
  });
  if (sonH >= SAP_HAM_ILK_) ham.getRange(SAP_HAM_ILK_, 1, sonH - SAP_HAM_ILK_ + 1, 4).clearContent();
  var gerek = SAP_HAM_ILK_ + satirlar.length - 1;
  if (ham.getMaxRows() < gerek) ham.insertRowsAfter(ham.getMaxRows(), gerek - ham.getMaxRows());
  for (var j = 0; j < satirlar.length; j += 20000) {
    var parca = satirlar.slice(j, j + 20000);
    ham.getRange(SAP_HAM_ILK_ + j, 1, parca.length, 4).setValues(parca);
  }
  SpreadsheetApp.flush();
  kmJsonYaz_(MB51_EKLER_DOSYA_, ekler);
  kmJsonYaz_(MM60_DURUM_DOSYA_, { imza: imza, dosya: k.f.getName(), kod: yeniSay,
    tarih: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss") });
  var fark = yeniSay - eskiSay;
  return k.f.getName() + ' okundu: ' + yeniSay + ' malzeme kodu (' + (fark >= 0 ? '+' : '') + fark + ')' +
    (ekSay ? ', MB51\'den ' + ekSay + ' ek satır korundu' : '') + '. SAP MALZEME listesi formülle güncellendi.';
}

// ---------------------------------------------------------------------------------------------------------------
// MB51

/** Bir tur okuma. Bitince SAP_HAM'a eksik malzemeleri ekler. Sonuç metni döner. */
function mb51Isle_(yeniden) {
  var bas = Date.now(), k = sapDokum_('mb51');
  if (!k) return 'MB51 dökümü bulunamadı (adında "mb51" geçen tablo yok).';
  var imza = k.f.getId() + ':' + k.f.getLastUpdated().getTime();
  var dur = kmJsonOku_(MB51_DURUM_DOSYA_, null);
  if (!yeniden && dur && dur.imza === imza && dur.bitti) return 'Güncel (' + k.f.getName() + ').';
  var sh = k.tablo.getSheets()[0], bs = sapSutunlar_(sh, MB51_SUTUNLAR_), son = sh.getLastRow();
  if (yeniden || !dur || dur.imza !== imza) dur = { imza: imza, dosya: k.f.getName(), satir: bs.satir + 1, malzeme: {}, bitti: false };
  while (dur.satir <= son) {
    if (Date.now() - bas > 240000) {
      kmJsonYaz_(MB51_DURUM_DOSYA_, dur);
      ScriptApp.newTrigger('mb51Devam_').timeBased().after(60 * 1000).create();
      return dur.dosya + ': ' + (dur.satir - bs.satir - 1) + ' / ' + (son - bs.satir) + ' satır okundu; okuma arka planda sürüyor.';
    }
    var n = Math.min(MB51_PARCA_, son - dur.satir + 1), v = {};
    // Yalnızca gerekli sütunlar tek tek okunur (kullanıcı adı sütununa hiç erişilmez).
    Object.keys(bs.sut).forEach(function (a) { v[a] = sh.getRange(dur.satir, bs.sut[a], n, 1).getValues(); });
    for (var i = 0; i < n; i++) {
      var kod = String(v.kod[i][0]).trim();
      if (kod && /^\d+$/.test(kod)) dur.malzeme[kod + '|' + String(v.uy[i][0]).trim()] = [String(v.metin[i][0]).trim(), String(v.birim[i][0]).trim()];
    }
    dur.satir += n;
  }
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'mb51Devam_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  var sonuc = mb51Ekle_(dur);
  dur.bitti = true;
  dur.malzeme = {};   // durum dosyası küçük tutulur (ekler ayrı dosyada)
  kmJsonYaz_(MB51_DURUM_DOSYA_, dur);
  return dur.dosya + ' okundu. ' + sonuc;
}
function mb51Devam_() {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'mb51Devam_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ziKayitEkle_('mb51', { zaman: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"), sure: 0, durum: 'tamam',
    mesaj: String(mb51Isle_(false)).slice(0, 300), elle: false });
}

/** SAP_HAM'da (malzeme + üretim yeri) olarak bulunmayanlar sona eklenir ve ek listesine kaydedilir. */
function mb51Ekle_(dur) {
  var ham = sapHam_(), sonH = ham.getLastRow(), var_ = {};
  if (sonH >= SAP_HAM_ILK_) ham.getRange(SAP_HAM_ILK_, 1, sonH - SAP_HAM_ILK_ + 1, 3).getValues()
    .forEach(function (r) { var_[String(r[0]).trim() + '|' + String(r[2]).trim()] = true; });
  var ekler = kmJsonOku_(MB51_EKLER_DOSYA_, {});
  var yeni = Object.keys(dur.malzeme).filter(function (a) { return !var_[a]; }).sort();
  if (yeni.length) {
    var satirlar = yeni.map(function (a) {
      var p = a.split('|'); ekler[a] = dur.malzeme[a];
      return [Number(p[0]), dur.malzeme[a][0], sapSayi_(p[1]), dur.malzeme[a][1]];
    });
    var ilk = Math.max(sonH + 1, SAP_HAM_ILK_), gerek = ilk + satirlar.length - 1;
    if (ham.getMaxRows() < gerek) ham.insertRowsAfter(ham.getMaxRows(), gerek - ham.getMaxRows());
    ham.getRange(ilk, 1, satirlar.length, 4).setValues(satirlar);
    kmJsonYaz_(MB51_EKLER_DOSYA_, ekler);
  }
  return 'MM60 listesinde olmayan ' + yeni.length + ' malzeme SAP_HAM\'a eklendi (SAP MALZEME listesine üretim yeri süzgeciyle geçer).';
}
