// SurumTemizligi.gs — Dosya sürüm temizliği (15.12.2026 kararı).
// Bilgisayara indirilip Drive'a yeniden yüklenen dosyalar "Ad (7)", "Ad (8)" gibi yeni bir kopya olarak gelir. Aynı dosyanın
// yeni sürümü eklendiğinde en yeni sürüm tutulur, eskiler çöp kutusuna taşınır (Drive'da 30 gün geri alınabilir).
// • Yalnızca sahibi olunan E-Tablo / Excel / CSV dosyaları. Fotoğraf, tarama, PDF ve belgeler işlenmez.
// • Yalnızca "TARIM VE HAYVANCILIK <yıl>" ve "Yönetim Raporu – Uygulama ve Arşiv" klasörlerindeki eski sürümler silinir.
//   Paylaşılan (başkasına ait) dosyalara ve uygulamanın gizli veri klasörüne dokunulmaz.
// • Sürüm: adın sonundaki "(n)" ve uzantı çıkarılınca aynı kalan dosyalar. Ay ya da tarih içeren adlar ("… Ekim",
//   "… 30.09.2026") farklı ad sayılır; her ayın dosyası yerinde kalır. Aynı ad farklı yıl klasörlerindeyse sürüm sayılmaz.
// • Silmeden önce karşılaştırma: eski sürümün bütün sayfaları yeni sürümde bulunmalı ve yeni sürümün satır sayısı eskinin
//   en az %90'ı olmalı. Uymazsa eski dosya silinmez, "incelenmeli" olarak kaydedilir.
// • Yeni sürüm başka bir yere yüklendiyse eski sürümün klasörüne taşınır (uygulama klasörleri kimliğiyle okur).
// • Eski dosya Kaynak Ayarları'nda tanımlı bir kaynaksa ayar yeni sürüme çevrilir; kodda sabit kimlikle okunan başka bir
//   kaynaksa silinmez (Kaynak Ayarları'ndan yeni dosyanın seçilmesi gerekir).
// KVKK: Dosya içeriği okunmaz; yalnızca ad, tür, tarih, sayfa adları ve satır sayıları karşılaştırılır.

var ST_YONETILEN_ = /^(TARIM VE HAYVANCILIK 20\d\d|Yönetim Raporu – Uygulama ve Arşiv)$/;
var ST_KAYIT_ = 'surum_temizligi.json';
var ST_TUR_ = "(mimeType = 'application/vnd.google-apps.spreadsheet' or mimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'" +
  " or mimeType = 'application/vnd.ms-excel' or mimeType = 'application/vnd.ms-excel.sheet.macroEnabled.12' or mimeType = 'text/csv')";

function stUzantisiz_(ad) { return String(ad || '').replace(/\.(xlsx|xlsm|xls|csv)$/i, '').trim(); }
function stSurum_(ad) { var m = stUzantisiz_(ad).match(/\((\d{1,3})\)$/); return m ? +m[1] : 0; }
function stTaban_(ad) { return kmKucuk_(stUzantisiz_(ad).replace(/\s*\(\d{1,3}\)$/, '').replace(/\s+/g, ' ').trim()); }

/** Dosyanın bağlı olduğu yönetilen kök klasör adı ("TARIM VE HAYVANCILIK 2026"); yönetilen alanda değilse boş. */
function stKok_(k) {
  if (k.idler.indexOf(UYGULAMA_VERI_KLASOR_) >= 0) return '';
  return k.yol.split(' › ').map(function (a) { return a.trim(); }).filter(function (a) { return ST_YONETILEN_.test(a); })[0] || '';
}
function stYonetilen_(k) { return !!stKok_(k); }

/** Sayfa adı → satır sayısı. Excel geçici olarak E-Tabloya çevrilir, sonra geçici kopya silinir. */
function stSayfalar_(f) {
  var id = f.getId(), gecici = null;
  if (f.getMimeType() !== MimeType.GOOGLE_SHEETS) {
    if (typeof Drive === 'undefined') throw new Error('Drive API hizmeti ekli değil');
    var kl = UYGULAMA_VERI_KLASOR_, ad = 'Sürüm karşılaştırma (geçici)';
    try { gecici = Drive.Files.copy({ name: ad, mimeType: MimeType.GOOGLE_SHEETS, parents: [kl] }, id); }
    catch (e) { gecici = Drive.Files.copy({ title: ad, mimeType: MimeType.GOOGLE_SHEETS, parents: [{ id: kl }] }, id, { convert: true }); }
    id = gecici.id;
  }
  try {
    var o = {};
    SpreadsheetApp.openById(id).getSheets().forEach(function (s) { o[s.getName().trim().toLocaleUpperCase('tr-TR')] = s.getLastRow(); });
    return o;
  } finally {
    if (gecici) { try { DriveApp.getFileById(gecici.id).setTrashed(true); } catch (e) {} }
  }
}

/** Boş metin: yeni sürüm eskiyi kapsıyor. Değilse neden. */
function stKarsilastir_(eski, yeni) {
  var a = stSayfalar_(eski), b = stSayfalar_(yeni), eksik = Object.keys(a).filter(function (k) { return !(k in b); });
  if (eksik.length) return 'yeni sürümde bulunmayan sayfa: ' + eksik.slice(0, 5).join(', ');
  var sa = 0, sb = 0;
  Object.keys(a).forEach(function (k) { sa += a[k]; sb += b[k]; });
  if (sb < sa * 0.9) return 'yeni sürümün satır sayısı eskiden az (' + sb + ' / ' + sa + ')';
  return '';
}

/** Kodun sabit kimlikle okuduğu dosyalar: Kaynak Ayarları (yönlendirilebilir) ve Veri Kalitesi listesi. */
function stSabitKimlikler_() {
  kaynakAyarlariUygula_();
  var ka = {}, sabit = {}, g = globalThis;
  KA_KAYNAKLAR_.forEach(function (k) { if (k.tur !== 'klasor') ka[g[k.degisken[0]]] = k; });
  try { VERI_KAYNAKLARI_.forEach(function (v) { (v.kaynak || []).forEach(function (id) { if (!ka[id]) sabit[id] = v.ad; }); }); } catch (e) {}
  return { ka: ka, sabit: sabit };
}

function surumTemizle_() {
  var bas = Date.now(), gruplar = {}, sonuc = [], onbellek = {};
  var it = DriveApp.searchFiles("'me' in owners and trashed = false and " + ST_TUR_);
  while (it.hasNext()) {
    var f;
    try { f = it.next(); } catch (e) { continue; }
    var ad = f.getName();
    if (/\(kopya\)\s*$/i.test(stUzantisiz_(ad)) || KM_KVKK_DOSYA_.test(ad)) continue;
    (gruplar[stTaban_(ad)] = gruplar[stTaban_(ad)] || []).push(f);
  }
  var kimlik = stSabitKimlikler_(), pr = PropertiesService.getScriptProperties();
  Object.keys(gruplar).forEach(function (taban) {
    var l = gruplar[taban];
    if (l.length < 2 || Date.now() - bas > 300000) return;
    var uyeler = l.map(function (f) { return { f: f, s: stSurum_(f.getName()), t: f.getLastUpdated().getTime(), k: kmKlasorYolu_(f, onbellek) }; })
      .filter(function (x) { return x.k.idler.indexOf(UYGULAMA_VERI_KLASOR_) < 0; });
    if (uyeler.length < 2) return;
    // Aynı ad farklı yıl klasörlerinde olabilir (ör. adında yıl olmayan "SÜRÜ HAREKETLERİ"): o zaman sürüm sayılmaz, dokunulmaz.
    var koklar = {};
    uyeler.forEach(function (x) { var c = stKok_(x.k); if (c) koklar[c] = true; });
    if (Object.keys(koklar).length > 1) return;
    uyeler.sort(function (a, b) { return b.s - a.s || b.t - a.t; });
    var enSurum = uyeler[0].s, tur = {};
    // En yeni sürüm numarasında her türden (E-Tablo / Excel) en yeni dosya tutulur; gerisi eski sürümdür.
    var yeniler = uyeler.filter(function (x) {
      if (x.s !== enSurum || tur[x.f.getMimeType()]) return false;
      tur[x.f.getMimeType()] = true;
      return true;
    });
    var eskiler = uyeler.filter(function (x) { return yeniler.indexOf(x) < 0 && stYonetilen_(x.k); });
    if (!eskiler.length) return;
    var esas = yeniler.filter(function (x) { return x.f.getMimeType() === MimeType.GOOGLE_SHEETS; })[0] || yeniler[0];
    // Yeni sürüm yönetilen klasörlerin dışındaysa eski sürümün klasörüne taşınır.
    var hedef = DriveApp.getFolderById(eskiler[0].k.idler[0]);
    yeniler.forEach(function (y) {
      if (stYonetilen_(y.k)) return;
      try { y.f.moveTo(hedef); sonuc.push({ islem: 'taşındı', dosya: y.f.getName(), yer: eskiler[0].k.yol }); } catch (e) {}
    });
    eskiler.forEach(function (e) {
      var id = e.f.getId(), kayit = { dosya: e.f.getName(), yeni: esas.f.getName(), yer: e.k.yol };
      if (kimlik.sabit[id]) { kayit.islem = 'bekletildi'; kayit.neden = 'uygulama bu dosyayı kimliğiyle okuyor (' + kimlik.sabit[id] + '); Kaynak Ayarları\'ndan yeni dosya seçilmeli'; sonuc.push(kayit); return; }
      var neden;
      try { neden = stKarsilastir_(e.f, esas.f); } catch (err) { neden = 'karşılaştırılamadı: ' + err; }
      if (neden) { kayit.islem = 'bekletildi'; kayit.neden = neden; sonuc.push(kayit); return; }
      var ka = kimlik.ka[id];
      if (ka) {
        var uygun = yeniler.filter(function (y) { return ka.tur !== 'tablo' || y.f.getMimeType() === MimeType.GOOGLE_SHEETS; })[0];
        if (!uygun) { kayit.islem = 'bekletildi'; kayit.neden = ka.ad + ' için yeni sürüm E-Tablo değil'; sonuc.push(kayit); return; }
        pr.setProperty(KA_ONEK_ + ka.anahtar, uygun.f.getId());
        kaOnbellekTemizle_();
        kayit.kaynak = ka.ad + ' yeni sürüme çevrildi';
      }
      e.f.setTrashed(true);
      kayit.islem = 'çöp kutusuna taşındı';
      sonuc.push(kayit);
    });
  });
  var tarih = Utilities.formatDate(new Date(), 'Europe/Istanbul', "yyyy-MM-dd'T'HH:mm:ss");
  var eski = kmJsonOku_(ST_KAYIT_, { kayitlar: [] });
  var kayitlar = sonuc.map(function (x) { x.tarih = tarih; return x; }).concat(eski.kayitlar || []).slice(0, 200);
  kmJsonYaz_(ST_KAYIT_, { son: tarih, kayitlar: kayitlar });
  var silinen = sonuc.filter(function (x) { return x.islem === 'çöp kutusuna taşındı'; }).length;
  var bekleyen = sonuc.filter(function (x) { return x.islem === 'bekletildi'; });
  return (silinen ? silinen + ' eski sürüm çöp kutusuna taşındı. ' : 'Silinecek eski sürüm yok. ') +
    (bekleyen.length ? bekleyen.length + ' dosya incelenmeli: ' + bekleyen.map(function (x) { return x.dosya + ' (' + x.neden + ')'; }).join('; ') : '');
}
