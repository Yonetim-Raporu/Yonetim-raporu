/**
 * Yıl arşivi (14.12.2026 kararı): bir yılın 31 Aralık mutabakatı (Açılış_Devri'nde sonraki yılın satırları) onaylandıktan
 * sonra, uygulamadan "Yılı arşive al" ile o yılın bütün verisi bir kez dondurulur ve uygulamanın veri klasörüne yazılır.
 * Arşivlenen yıl uygulamada bu dosyadan gösterilir; o yıla ait kaynak dosyalar artık okunmaz (dosyalar Drive'da kalır,
 * silinmez). "Deneme arşivi" yalnızca karşılaştırma içindir: dosya yazılır, okuma durmaz.
 * "Arşivi yeniden aç" ile yıl tekrar canlı okunur (arşiv dosyası silinmez, bir sonraki arşivde güncellenir).
 * KVKK: arşiv, uygulamanın zaten aldığı (maskelenmiş, toplu) veridir; yeni kişisel veri toplanmaz.
 */
var YIL_ARSIV_ONEK_ = 'Yönetim Raporu – yıl arşivi ';

/** { "2026": { id, tarih, deneme } } */
function yilArsivleri_() {
  try { return JSON.parse(PropertiesService.getScriptProperties().getProperty('YIL_ARSIVLERI') || '{}') || {}; } catch (e) { return {}; }
}

/** Yıl arşive alınmış mı (deneme arşivi sayılmaz). */
function kapaliYil_(y) {
  var a = yilArsivleri_()[String(y)];
  return !!(a && !a.deneme);
}

/** Dosya adında geçen en büyük yıl ("2025-2026" → 2026) arşive alınmış mı. Adında yıl yoksa false (sürekli kaynak). */
function kapaliYilAdi_(ad) {
  var m = String(ad || '').match(/(^|[^0-9])(20[1-3][0-9])(?![0-9])/g);
  if (!m) return false;
  var y = Math.max.apply(null, m.map(function (x) { return +x.replace(/[^0-9]/g, ''); }));
  return kapaliYil_(y);
}

function yilArsivAdi_(yil, deneme) { return YIL_ARSIV_ONEK_ + yil + (deneme ? ' (deneme)' : '') + ' (silmeyin).json'; }

function yilArsivle_(g) {
  var yil = parseInt(g.yil, 10), deneme = String(g.deneme) === '1';
  if (!(yil >= 2026)) return { ok: false, hata: 'Geçersiz yıl.' };
  if (deneme && kapaliYil_(yil)) return { ok: false, hata: yil + ' yılı zaten arşivde; deneme arşivi gerekmez.' };
  if (!deneme && kapaliYil_(yil)) return { ok: false, hata: yil + ' yılı zaten arşivde. Yeniden arşivlemek için önce "Arşivi yeniden aç" ile açın.' };
  if (!deneme) {
    var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(ACILIS_SAYFA_), var_ = false;
    if (sh && sh.getLastRow() > 1) {
      sh.getRange(2, 1, sh.getLastRow() - 1, 1).getValues().forEach(function (r) { if (parseInt(r[0], 10) === yil + 1) var_ = true; });
    }
    if (!var_) return { ok: false, hata: 'Önce 31.12.' + yil + ' mutabakatını (' + (yil + 1) + ' açılış devri) onaylayın.' };
  }
  // Yılın 1 Ocak'ından bugüne bütün kayıtlar (hazır veri 400 günle sınırlı).
  var gun = Math.min(1500, Math.ceil((Date.now() - new Date(yil, 0, 1).getTime()) / 86400000) + 3);
  var v = veriTopla_(gun);
  var tarih = Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm');
  v.arsiv = { yil: yil, tarih: tarih, deneme: deneme };
  var metin = JSON.stringify(v), ad = yilArsivAdi_(yil, deneme), klasor = DriveApp.getFolderById(UYGULAMA_VERI_KLASOR_);
  var it = klasor.getFilesByName(ad), f = it.hasNext() ? it.next() : null;
  if (f) f.setContent(metin); else f = klasor.createFile(ad, metin, 'application/json');
  var a = yilArsivleri_();
  a[String(yil)] = { id: f.getId(), tarih: tarih, deneme: deneme };
  PropertiesService.getScriptProperties().setProperty('YIL_ARSIVLERI', JSON.stringify(a));
  try { CacheService.getScriptCache().removeAll(['icmalYillik_v5', 'sezonBasi_v1']); } catch (e) {}
  return { ok: true, tarih: tarih, boyut: metin.length,
    mesaj: deneme ? yil + ' deneme arşivi hazırlandı (' + tarih + '); kaynaklar okunmaya devam ediyor.'
                  : yil + ' yılı arşive alındı (' + tarih + '). Bu yılın kaynak dosyaları artık okunmayacak; dosyalar Drive\'da duruyor.' };
}

function yilArsivAc_(g) {
  var yil = String(parseInt(g.yil, 10)), a = yilArsivleri_();
  if (!a[yil]) return { ok: false, hata: yil + ' için arşiv yok.' };
  delete a[yil];
  PropertiesService.getScriptProperties().setProperty('YIL_ARSIVLERI', JSON.stringify(a));
  return { ok: true, mesaj: yil + ' arşivi yeniden açıldı; bu yılın kaynakları tekrar okunacak (arşiv dosyası Drive\'da duruyor).' };
}

/** Arşivin kendisi: { ok, veri } */
function yilArsiviOku_(g) {
  if (ARSIV_YILLARI_.indexOf(parseInt(g.yil, 10)) >= 0) return arsivYiliOku_(g);  // arşiv yılı: arşiv tablosu
  var a = yilArsivleri_()[String(parseInt(g.yil, 10))];
  if (!a) return { ok: false, hata: 'Bu yıl için arşiv yok.' };
  try { return { ok: true, veri: JSON.parse(DriveApp.getFileById(a.id).getBlob().getDataAsString('UTF-8')) }; }
  catch (e) { return { ok: false, hata: 'Arşiv dosyası okunamadı: ' + e }; }
}

/**
 * Arşiv yılı (15.12.2026 kararı): 2025, çalışma yılı değildir; "2025 – Tarım ve Hayvancılık Arşivi" tablosundan salt okunur
 * gösterilir. Tablonun bütün sayfaları aynı 9 sütunludur (Yıl, Ay, Alan / Çiftlik, Konu, Gösterge, Değer, Birim, Kaynak, Not).
 * Tablo adıyla bulunur (kodda dosya kimliği tutulmaz). Uygulama yalnızca yıl seçildiğinde "yilArsivi" isteğiyle ister.
 * KVKK: tablo yalnızca toplu göstergeler içerir (kişi adı, plaka, küpe numarası alınmamıştır); yeni kişisel veri toplanmaz.
 */
var ARSIV_YILLARI_ = [2025];

function arsivYiliOku_(g) {
  var yil = parseInt(g.yil, 10);
  if (ARSIV_YILLARI_.indexOf(yil) < 0) return { ok: false, hata: yil + ' bir arşiv yılı değil.' };
  var ad = yil + ' – Tarım ve Hayvancılık Arşivi', f = null;
  var it = DriveApp.getFilesByName(ad);
  while (it.hasNext()) {
    var x = it.next();
    if (!x.isTrashed() && x.getMimeType() === MimeType.GOOGLE_SHEETS) { f = x; break; }
  }
  if (!f) return { ok: false, hata: '"' + ad + '" tablosu bulunamadı.' };
  var ss = SpreadsheetApp.open(f), tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  var sayfalar = ss.getSheets().map(function (sh) {
    var son = sh.getLastRow();
    var l = son < 2 ? [] : sh.getRange(2, 1, son - 1, 9).getValues()
      .filter(function (r) { return String(r[2]).trim() !== '' && String(r[4]).trim() !== ''; })
      .map(function (r) {
        return r.map(function (v) { return v instanceof Date ? Utilities.formatDate(v, tz, 'dd.MM.yyyy') : (v === null || v === undefined ? '' : v); });
      });
    return { ad: sh.getName(), satirlar: l };
  });
  return { ok: true, yil: yil, sayfalar: sayfalar, tarih: Utilities.formatDate(f.getLastUpdated(), tz, 'dd.MM.yyyy HH:mm') };
}
