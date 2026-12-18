// SistemYonetimi.gs — Uygulama içinden sistem yönetimi: Zamanlanmış İşler ve Kaynak Ayarları.
//
// ZAMANLANMIŞ İŞLER: Sunucunun kendi zamanlayıcısıyla (Apps Script tetikleyicileri) çalışan işler uygulamadan izlenir,
//   açılıp kapatılır ve "Şimdi çalıştır" ile hemen başlatılır. Her iş "zi_<anahtar>" adlı bir sarmalayıcıyla çalışır:
//   sarmalayıcı önce Kaynak Ayarları'nı uygular, işi çalıştırır, sonucu (zaman, süre, durum, kısa mesaj) kaydeder.
//   Eski adlı tetikleyiciler (hazirVeriGuncelle, kmGunluk_ …) ilk açılışta aynı zamanlamayla sarmalayıcılara taşınır.
// KAYNAK AYARLARI: Uygulamanın sabit kimlikle okuduğu kaynak dosya ve klasörler uygulamadan değiştirilebilir
//   (ör. dosya yeniden oluşturulduğunda ya da başka klasöre taşındığında). Yeni kimlik açılıp tür ve sayfa yapısı
//   kontrol edildikten sonra kaydedilir; "Varsayılana dön" ile kod içindeki kimliğe geri dönülür.
// KVKK: Bu bölüm kişisel veri toplamaz ve saklamaz. Kayıtlarda yalnızca iş adı, zaman, süre, durum ve dosya/klasör
//   kimlikleri bulunur. Kaynak kontrolü yalnızca dosya adı, türü, değişiklik tarihi ve sayfa adlarını okur; içerik okunmaz.

// ---------------------------------------------------------------------------------------------------------------
// KAYNAK AYARLARI
// tur: 'tablo' (Google E-Tablo), 'excel' (.xlsx ya da E-Tablo), 'klasor'. degisken: kimliğin tutulduğu kod değişkenleri.
// yapi: dosyada bulunması gereken sayfa adları (yalnızca adlar kontrol edilir).
var KA_KAYNAKLAR_ = [
  { anahtar: 'tarimIcmal', ad: 'Tarım Günlük İcmal 2026', bolum: 'Ziraat', tur: 'tablo', degisken: ['TARIM_ICMAL_ID'],
    yapi: function () { return TARIM_SAYFALARI_.map(function (x) { return x[0]; }); },
    not: '2027 ve sonraki yılların dosyaları ("TARIM YÖNETİM DOSYASI <yıl>") adından otomatik bulunur.' },
  { anahtar: 'ekimPlani', ad: '2026-2027 Ekim Planı', bolum: 'Ziraat', tur: 'tablo', degisken: ['EKIM_PLANI_ID'] },
  { anahtar: 'tarimFaaliyet', ad: 'Tarımsal Faaliyet', bolum: 'Ziraat', tur: 'tablo', degisken: ['TARIM_FAALIYET_ID'],
    yapi: ['PARSEL', 'ÇİFTLİK BAZINDA'] },
  { anahtar: 'patatesFire', ad: 'Patates fire listesi', bolum: 'Ziraat', tur: 'tablo', degisken: ['PATATES_FIRE_ID'], yapi: ['LİSTE'] },
  { anahtar: 'formTablo', ad: 'Günlük Tarım Bildirimleri (form yanıtları)', bolum: 'Ziraat', tur: 'tablo', degisken: ['FORM_TABLO_ID'] },
  { anahtar: 'canliHayvan', ad: 'Canlı Hayvan Güncel Özet Raporu (yedek dosya)', bolum: 'Hayvancılık', tur: 'tablo',
    degisken: ['CANLI_HAYVAN_VARSAYILAN_ID'], yapi: ['ozet', 'isletme'],
    not: 'Ayın dosyası adından otomatik bulunur; bu dosya yalnızca ayın dosyası bulunamadığında kullanılır.' },
  { anahtar: 'suruHareketleri', ad: 'Sürü Hareketleri', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['SURU_HAREKETLERI_ID'] },
  { anahtar: 'suruEnvanteri', ad: 'Sürü Envanteri – SAP dökümleri klasörü', bolum: 'Hayvancılık', tur: 'klasor', degisken: ['SE_KLASOR_'] },
  { anahtar: 'maliyetTakip', ad: 'Çiftlikler Maliyet Takip 2026', bolum: 'Mali', tur: 'tablo', degisken: ['MALIYET_TAKIP_ID_'] },
  { anahtar: 'maliGider', ad: 'Aylık gider tablosu (muhasebe)', bolum: 'Mali', tur: 'excel', degisken: ['MALI_GIDER_ID_'] },
  { anahtar: 'maliGelir', ad: 'Aylık gelir satış tablosu (muhasebe)', bolum: 'Mali', tur: 'excel', degisken: ['MALI_GELIR_ID_'] },
  { anahtar: 'maliKlasor', ad: 'Mali Raporlar klasörü', bolum: 'Mali', tur: 'klasor', degisken: ['MALI_KLASOR_ID'] },
  { anahtar: 'sapMaliyet', ad: 'SAP Çiftlik Maliyet Raporu klasörü', bolum: 'Mali', tur: 'klasor', degisken: ['SM_KLASOR_'] },
  { anahtar: 'ciftlikRapor', ad: 'Çiftlikler Rapor klasörü', bolum: 'Mali', tur: 'klasor', degisken: ['CIFTLIK_RAPOR_KLASOR_'] },
  { anahtar: 'kabaYem', ad: 'Kaba Yem Alımı ve Üretim İcmali', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_KABA_YEM_ID_'] },
  { anahtar: 'kabaIhtiyac', ad: 'Çiftlikler Kaba Yem İhtiyaçları', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_KABA_IHTIYAC_ID_'] },
  { anahtar: 'kesimAlim', ad: 'Hayvan Kesim ve Alım Raporları', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_KESIM_ALIM_ID_'], yapi: ['BESİ ÖZET', 'KESİM SONUÇ'] },
  { anahtar: 'sapKesim', ad: 'SAP kesim dökümü (KESİM)', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_SAP_KESIM_ID_'] },
  { anahtar: 'kesimFiyat', ad: 'Haftalık Kesim Fiyat Tablosu', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_KESIM_FIYAT_ID_'] },
  { anahtar: 'tartimSk', ad: 'Şekersüt besi tartım', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_TARTIM_SK_ID_'] },
  { anahtar: 'tartimAslim', ad: 'Aslım tartım', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_TARTIM_ASLIM_ID_'] },
  { anahtar: 'sutUretim', ad: 'Günlük Üretilen Süt Bilgileri', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_SUT_ID_'] },
  { anahtar: 'dogumOlum', ad: 'Doğum - Ölüm Oranları', bolum: 'Hayvancılık', tur: 'tablo', degisken: ['OK_ORAN_ID_'], yapi: ['GENEL ORANLAR'] },
  { anahtar: 'tmoBugday', ad: "TMO'ya satılan buğdaylar", bolum: 'Mali', tur: 'tablo', degisken: ['OK_TMO_ID_'], yapi: ['Özet'] },
  { anahtar: 'butce', ad: 'Bütçe dosyası', bolum: 'Mali', tur: 'tablo', degisken: ['OK_BUTCE_ID_'] },
  { anahtar: 'motorin', ad: 'Motorin Kayıt Çiftlikler', bolum: 'Makine ve Bakım', tur: 'tablo', degisken: ['OK_MOTORIN_ID_'] },
  { anahtar: 'duranVarlik', ad: 'Duran Varlık klasörü', bolum: 'Makine ve Bakım', tur: 'klasor', degisken: ['OK_DURAN_VARLIK_KLASOR_'] },
  { anahtar: 'suAnaliz', ad: 'Su analizleri klasörü (ANALİZLER)', bolum: 'Ortak', tur: 'klasor', degisken: ['OK_SU_ANALIZ_KLASOR_'] },
  { anahtar: 'tarimAnaliz', ad: 'Toprak ve su analizleri klasörü (Çiftlikler Tarım)', bolum: 'Ortak', tur: 'klasor', degisken: ['OK_TARIM_ANALIZ_KLASOR_'] },
  { anahtar: 'bakimTablo', ad: 'Bakım Onarım Kayıtları', bolum: 'Makine ve Bakım', tur: 'tablo', degisken: ['BAKIM_TABLO_ID'] },
  { anahtar: 'bilgiBankasi', ad: 'Bilgi Bankası', bolum: 'Arşiv', tur: 'tablo', degisken: ['BILGI_BANKASI_ID'], yapi: ['Veriler'] },
  { anahtar: 'gelenDosyalar', ad: 'Gelen Dosyalar klasörü', bolum: 'Genel', tur: 'klasor', degisken: ['GELEN_DOSYALAR_KLASOR_ID'] },
  { anahtar: 'raporKlasor', ad: 'Günlük ve Haftalık Raporlar klasörü (kayıt yeri)', bolum: 'Raporlar', tur: 'klasor',
    degisken: ['RAPOR_KLASOR_ID', 'HAFTALIK_RAPOR_KLASOR_'] }
];
var KA_ONEK_ = 'KAYNAK_';
var KA_VARSAYILAN_ = null;   // kod içindeki kimlikler (ilk uygulamada saklanır)
var KA_UYGULANDI_ = false;

/** Kayıtlı kaynak ayarlarını kod değişkenlerine uygular (her çalışmada bir kez). Veri Kalitesi listesindeki
 *  aynı kimlikler de güncellenir. */
function kaynakAyarlariUygula_() {
  if (KA_UYGULANDI_) return;
  KA_UYGULANDI_ = true;
  var g = globalThis, p = {};
  try { p = PropertiesService.getScriptProperties().getProperties(); } catch (e) { return; }
  if (!KA_VARSAYILAN_) {
    KA_VARSAYILAN_ = {};
    KA_KAYNAKLAR_.forEach(function (k) { KA_VARSAYILAN_[k.anahtar] = g[k.degisken[0]]; });
  }
  KA_KAYNAKLAR_.forEach(function (k) {
    var yeni = p[KA_ONEK_ + k.anahtar], eski = KA_VARSAYILAN_[k.anahtar];
    if (!yeni || yeni === eski) return;
    k.degisken.forEach(function (d) { g[d] = yeni; });
    try {
      VERI_KAYNAKLARI_.forEach(function (v) { v.kaynak = (v.kaynak || []).map(function (id) { return id === eski ? yeni : id; }); });
    } catch (e) { /* liste yoksa atla */ }
  });
}

/** Drive bağlantısından ya da metinden kimliği ayıklar. */
function kaKimlik_(m) {
  var t = String(m || '').trim();
  var x = /\/d\/([A-Za-z0-9_-]{20,})/.exec(t) || /\/folders\/([A-Za-z0-9_-]{20,})/.exec(t) || /[?&]id=([A-Za-z0-9_-]{20,})/.exec(t);
  if (x) return x[1];
  return /^[A-Za-z0-9_-]{20,}$/.test(t) ? t : '';
}

/** Kaynağı açar; tür ve sayfa yapısını kontrol eder. Dosya içeriği okunmaz (yalnızca ad, tür, tarih, sayfa adları). */
function kaKontrol_(k, id) {
  var o = { id: id, ad: '', tarih: '', erisim: false, sorunlar: [] };
  try {
    if (k.tur === 'klasor') {
      var d = DriveApp.getFolderById(id);
      o.ad = d.getName();
      o.tarih = Utilities.formatDate(d.getLastUpdated(), TZ_, 'yyyy-MM-dd HH:mm');
      o.erisim = true;
      if (d.isTrashed()) o.sorunlar.push('Klasör çöp kutusunda.');
      return o;
    }
    var f = DriveApp.getFileById(id), mt = f.getMimeType();
    o.ad = f.getName();
    o.tarih = Utilities.formatDate(f.getLastUpdated(), TZ_, 'yyyy-MM-dd HH:mm');
    o.erisim = true;
    if (f.isTrashed()) o.sorunlar.push('Dosya çöp kutusunda.');
    var tablo = mt === MimeType.GOOGLE_SHEETS, excel = /spreadsheetml|ms-excel/.test(mt);
    if (k.tur === 'tablo' && !tablo) { o.sorunlar.push('Google E-Tablo olmalı (seçilen dosyanın türü: ' + mt + ').'); return o; }
    if (k.tur === 'excel' && !tablo && !excel) { o.sorunlar.push('Excel ya da Google E-Tablo olmalı (seçilen dosyanın türü: ' + mt + ').'); return o; }
    var yapi = typeof k.yapi === 'function' ? k.yapi() : (k.yapi || []);
    if (yapi.length && tablo) {
      var var_ = {};
      SpreadsheetApp.openById(id).getSheets().forEach(function (s) { var_[s.getName().trim().toLocaleUpperCase('tr-TR')] = true; });
      var eksik = yapi.filter(function (s) { return !var_[s.trim().toLocaleUpperCase('tr-TR')]; });
      if (eksik.length) o.sorunlar.push('Beklenen sayfa bulunamadı: ' + eksik.join(', ') + '.');
    }
  } catch (e) {
    o.sorunlar.push(k.tur === 'klasor' ? 'Klasör açılamadı (silinmiş ya da erişim yok).' : 'Dosya açılamadı (silinmiş ya da erişim yok).');
  }
  return o;
}

function kaynakListesiAyar_() {
  kaynakAyarlariUygula_();
  var p = PropertiesService.getScriptProperties().getProperties();
  return {
    ok: true,
    kaynaklar: KA_KAYNAKLAR_.map(function (k) {
      var ozel = p[KA_ONEK_ + k.anahtar] || '', id = ozel || KA_VARSAYILAN_[k.anahtar];
      var c = kaKontrol_(k, id);
      return { anahtar: k.anahtar, ad: k.ad, bolum: k.bolum, tur: k.tur, not: k.not || '', degisti: !!ozel && ozel !== KA_VARSAYILAN_[k.anahtar],
        id: id, dosyaAdi: c.ad, tarih: c.tarih, erisim: c.erisim, sorunlar: c.sorunlar };
    })
  };
}

function kaBul_(anahtar) {
  return KA_KAYNAKLAR_.filter(function (k) { return k.anahtar === anahtar; })[0];
}

/** Yeni kaynağı kontrol edip kaydeder. Erişilemeyen ya da türü uymayan kaynak kaydedilmez. */
function kaynakAyarla_(g) {
  kaynakAyarlariUygula_();
  var k = kaBul_(g.anahtar);
  if (!k) return { ok: false, hata: 'Kaynak bulunamadı.' };
  var id = kaKimlik_(g.deger);
  if (!id) return { ok: false, hata: 'Geçerli bir Drive bağlantısı ya da kimliği girin.' };
  var c = kaKontrol_(k, id);
  if (!c.erisim) return { ok: false, hata: c.sorunlar.join(' ') };
  var turSorunu = c.sorunlar.filter(function (s) { return /olmalı/.test(s); });
  if (turSorunu.length) return { ok: false, hata: turSorunu.join(' ') };
  if (c.sorunlar.length && String(g.onay) !== '1') return { ok: true, onayGerekli: true, mesaj: c.sorunlar.join(' ') + ' Yine de kaydedilsin mi?' };
  var pr = PropertiesService.getScriptProperties();
  if (id === KA_VARSAYILAN_[k.anahtar]) pr.deleteProperty(KA_ONEK_ + k.anahtar); else pr.setProperty(KA_ONEK_ + k.anahtar, id);
  kaOnbellekTemizle_();
  return { ok: true, mesaj: k.ad + ' için "' + c.ad + '" kaydedildi. Bölümler bir sonraki güncellemede bu kaynaktan okur.' };
}

function kaynakSifirla_(g) {
  kaynakAyarlariUygula_();
  var k = kaBul_(g.anahtar);
  if (!k) return { ok: false, hata: 'Kaynak bulunamadı.' };
  PropertiesService.getScriptProperties().deleteProperty(KA_ONEK_ + k.anahtar);
  kaOnbellekTemizle_();
  return { ok: true, mesaj: k.ad + ' varsayılan kaynağa döndürüldü.' };
}

/** Kaynak değişince önceki kaynaktan hazırlanmış özetler kullanılmasın. */
function kaOnbellekTemizle_() {
  try { CacheService.getScriptCache().removeAll(['ekimPlani', 'resmiParsel', 'veriKalitesi_v2']); } catch (e) {}
  try { PropertiesService.getScriptProperties().deleteProperty('maliUretim'); } catch (e) {}
}

// ---------------------------------------------------------------------------------------------------------------
// ZAMANLANMIŞ İŞLER
// fn(elle): işin kendisi; kısa sonuç metni döner. null dönerse çalışma saati dışında olduğu için atlanmıştır.
// eski: önceki sürümlerin doğrudan kurduğu tetikleyici adı (taşınır; kendiliğinden yeniden kurulursa temizlenir).
function ziSaat_() { return Number(Utilities.formatDate(new Date(), TZ_, 'H')); }

var ZI_ISLER_ = [
  { anahtar: 'hazir', ad: 'Kaynak eşitleme ve hazır veri', zaman: 'Saatte bir (06:00–22:00)', eski: 'hazirVeriGuncelle',
    aciklama: 'Canlı hayvan, işletme raporları, tarım icmali ve ekim planını rapor tablosuna aktarır; uygulamanın açılışta okuduğu veriyi hazırlar.',
    kur: [{ saat: 1 }],
    fn: function (elle) {
      var s = ziSaat_();
      if (!elle && (s < 6 || s > 22)) return null;
      var m;
      try {
        var r = esitle_(); m = (r && (r.mesaj || r.hata)) || '';
        // Kaynak dosya başlık tarihi uyarıları iş geçmişinde görünür.
        var u = ((r && r.notlar) || []).filter(function (n) { return /^Başlık tarihi uyarısı/.test(n); });
        if (u.length) m = u.join(' ') + ' ' + m;  // kayıt 300 karakterle sınırlı; uyarı önce
      } catch (e) { m = 'Eşitleme hatası: ' + e; }
      // Hazır veri ayrı çalışmada yazılır (6 dakika sınırı).
      ScriptApp.newTrigger('hazirVeriSonra_').timeBased().after(60 * 1000).create();
      return m + ' Hazır veri 1 dakika içinde yazılır.';
    } },
  { anahtar: 'ozet', ad: 'Canlı hayvan özet takibi', zaman: '5 dakikada bir (07:00–21:00)', eski: 'ozetTakip',
    aciklama: 'Günün canlı hayvan özeti girildiğinde en geç 5 dakika içinde rapor tablosuna aktarır.',
    kur: [{ dakika: 5 }],
    fn: function (elle) {
      var s = ziSaat_();
      if (!elle && (s < 7 || s >= 21)) return null;
      var kilit = LockService.getScriptLock();
      if (!kilit.tryLock(5000)) return 'Başka bir eşitleme sürüyordu; bir sonraki çalışmada denenecek.';
      try {
        var ss = SpreadsheetApp.getActiveSpreadsheet(), notlar = [];
        var n = ozetEsitle_(ss, canliHayvanDosyasi_(), ss.getSpreadsheetTimeZone() || TZ_, notlar);
        return (n ? n + ' özet satırı aktarıldı.' : 'Yeni özet yok.') + (notlar.length ? ' ' + notlar.join('; ') : '');
      } finally { kilit.releaseLock(); }
    } },
  { anahtar: 'hafta', ad: 'Haftalık rapor sayfası', zaman: 'Saatte bir (06:00–22:00)',
    aciklama: 'Yeni haftada önceki hafta sayfasını kopyalayarak "Hafta GG.AA-GG.AA" sayfasını açar; son haftanın ESK kesilen dana notunu ve son veri günü tarihini günceller.',
    kur: [{ saat: 1 }],
    fn: function (elle) {
      var s = ziSaat_();
      if (!elle && (s < 6 || s > 22)) return null;
      return haftaSayfasi_();
    } },
  { anahtar: 'envanter', ad: 'Mali Raporlar, Maliyet Takip, Çiftlik Raporları ve kaynak envanteri', zaman: 'Her gün 05:00',
    eski: 'kaynakEnvanteriHazirla',
    aciklama: 'Muhasebe gider/gelir tablolarından Mali Raporlar verisini, Maliyet Takip ve Çiftlik Raporları özetlerini günceller; kaynak envanterini yeniler.',
    kur: [{ gun: 5 }],
    fn: function () { kaynakEnvanteriHazirla(); return 'Tamamlandı.'; } },
  { anahtar: 'rasyon', ad: 'Rasyon ve yem tüketimi', zaman: 'Her gün 05:00, 12:00, 17:00', eski: 'rsGunluk_',
    aciklama: 'Rasyon ve yem tüketimi dosyalarından değişenleri okur, Rasyon ve Yem özetini hazırlar.',
    kur: [{ gun: 5 }, { gun: 12 }, { gun: 17 }],
    fn: function () {
      var r = rsListe_(false);
      if (r && r.eksik) { rsArkaBaslat_(false); return 'Okunmayan dosyalar arka planda okunuyor.'; }
      return 'Güncel.';
    } },
  { anahtar: 'suru', ad: 'Sürü Envanteri', zaman: 'Her gün 10:10', eski: 'seGunluk_',
    aciklama: 'SAP envanter ve ölüm raporlarından Sürü Envanteri özetini hazırlar.',
    kur: [{ gun: 10, dk: 10 }],   // şube günlük raporları 08:30–09:30 arasında doldurulur (18.12.2026 gözlemi)
    fn: function () { seListe_(false); return 'Tamamlandı.'; } },
  { anahtar: 'saglik', ad: 'Hastalık ve sürü sağlığı arşivleri', zaman: 'Her gün 06:00',
    aciklama: 'SAĞLIK RAPORLARI klasöründeki veteriner dosyalarından Hastalık Dağılımı ve Sürü Sağlığı ve Üreme arşivlerini yeniler. Kaynaklar değişmediyse atlanır; yeni sonuç öncekinden belirgin düşükse arşiv korunur.',
    kur: [{ gun: 6 }],
    fn: function (elle) { return saglikArsivleri_(elle); } },
  { anahtar: 'surum', ad: 'Dosya sürüm temizliği', zaman: 'Her gün 04:45 ve 13:00',
    aciklama: 'Aynı dosyanın yeni sürümü ("Ad (8)") eklendiğinde içeriği karşılaştırır; yeni sürüm eskisini kapsıyorsa eskisini çöp kutusuna taşır, yeni sürümü eskisinin klasörüne koyar. Aylık dosyalar ve fotoğraf / taramalar silinmez.',
    kur: [{ gun: 4, dk: 45 }, { gun: 13 }],
    fn: function () { return surumTemizle_(); } },
  { anahtar: 'mm60', ad: 'SAP malzeme listesi (MM60)', zaman: 'Her gün 05:45',
    aciklama: 'En yeni MM60 dökümüyle satın alma dosyasındaki SAP_HAM sayfasını yeniler; talep formundaki SAP MALZEME listesi formülle güncellenir. Döküm değişmediyse atlanır; döküm eksik görünürse liste değiştirilmez.',
    kur: [{ gun: 5, dk: 45 }],
    fn: function (elle) { return mm60Isle_(!!elle); } },
  { anahtar: 'mb51', ad: 'SAP malzeme listesi ek kodlar (MB51)', zaman: 'Her gün 06:15',
    aciklama: 'En yeni MB51 dökümünde hareket görmüş ama MM60 listesinde olmayan malzemeleri SAP_HAM sayfasına ekler. Döküm değişmediyse atlanır; büyük döküm birkaç turda okunur.',
    kur: [{ gun: 6, dk: 15 }],
    fn: function (elle) { return mb51Isle_(!!elle); } },
  { anahtar: 'rasyonsap', ad: 'SAP rasyon tüketimi', zaman: 'Her gün 06:20',
    aciklama: '"01 – Rasyon ve Yem" klasöründeki SAP Çiftlik Rasyon Tüketim Raporu dökümlerini okur; üretim yeri ve ay için rasyona tabi (besi, düve, buzağı) farklı hayvan sayısını ve malzeme bazında tüketim toplamını Birleşik Panel\'e yazar. Dosyalar değişmediyse atlanır. Hayvan partileri yalnızca sayılır; sipariş ve belge bilgisi okunmaz.',
    kur: [{ gun: 6, dk: 20 }],
    fn: function (elle) { return rasyonSapIsle_(!!elle); } },
  { anahtar: 'km', ad: 'Kaynak Merkezi dizini', zaman: 'Her gün 05:30', eski: 'kmGunluk_',
    aciklama: 'Drive dizinini yeniler; yeni ve güncellenen dosyaları Kaynak Merkezi\'nde gösterir.',
    kur: [{ gun: 5, dk: 30 }],
    fn: function () { var r = kmTara_(true); return (r && r.mesaj) || 'Tamamlandı.'; } },
  { anahtar: 'ortak', ad: 'Ortak drive kaynakları', zaman: 'Her gün 06:30',
    aciklama: 'Kaba yem icmali ve ihtiyaç planı, hayvan kesim ve alım raporu, SAP kesim dökümü, haftalık kesim fiyatları, besi tartımları, motorin kayıtları, duran varlık listeleri, günlük üretilen süt ve doğum-ölüm oranlarını okur; toprak / su analiz raporlarını yazı tanımayla okur; TMO buğday teslim tablosunu okur. Kişi adı, plaka, küpe, firma ve açıklama sütunları okunmaz.',
    kur: [{ gun: 6, dk: 30 }],
    fn: function () { return okGuncelle_(); } },
  { anahtar: 'kapanis', ad: 'Ay kapanışı (ESK ve işletmeler)', zaman: 'Her gün 10:30',
    aciklama: 'Kapanan ayın ESK_Aylık satırını (maliyet tablosu, ölüm listesi, sap balyası, Esk çalışma) yazar; Şekersüt ve Pangev şube raporlarının aylık özetini (sürü, süt, kesim, ölüm, doğum) Bilgi Bankası\'na işler. Kaynak değiştikçe günceller; gerçekleşen (resmi) ESK satırlarına dokunmaz.',
    kur: [{ gun: 10, dk: 30 }],
    fn: function () { return akEskKapanis_() + ' ' + akIsletmeKapanis_(); } },
  { anahtar: 'piyasa', ad: 'Piyasa, hava durumu ve duyurular', zaman: 'Her gün 20:15',
    aciklama: '"Piyasa ve Duyuru Takibi" tablosunu okur; Ortak › Piyasa ve Hava menüsünün (hava durumu, ürün, hayvancılık ve girdi fiyatları, kurum duyuruları) verisini hazırlar. Tabloyu Claude zamanlanmış görevleri doldurur; yalnızca kamuya açık fiyat, hava ve kurum duyurusu bilgisi içerir.',
    kur: [{ gun: 20, dk: 15 }],
    fn: function () { return phGuncelle_(); } }
];

// Uygulama sunucusunda değil, Claude hesabındaki zamanlanmış görevlerle yürüyen işler (bilgi amaçlı; uygulamadan kontrol edilmez).
var ZI_CLAUDE_ = [
  { ad: 'Akşam hava durumu uyarısı (çiftlikler ve araziler)', zaman: 'Her gün 19:37',
    ne: 'Aslım, Şekersüt, Taşağıl, Fidanlık ve Pangev konumları için sonraki üç günün hava tahminini "Piyasa ve Duyuru Takibi" tablosunun Hava Durumu sayfasına yazar; don, ilaçlama, hasat, fırtına ve sıcak stres riskini değerlendirir, risk varsa telefona bildirim gönderir.',
    durum: 'Tahmin web kaynaklarından okunduğu için Claude\'a bağlıdır. Uygulama veriyi her gün 20:15\'te "Piyasa, hava durumu ve duyurular" işiyle alır.' },
  { ad: 'Piyasa ve duyuru takibi', zaman: 'Hafta içi 17:43 (cuma: haftalık tarama)',
    ne: 'Konya Ticaret Borsası günlük bültenini her iş günü; TMO, süt tavsiye fiyatı, Et ve Süt Kurumu, yem, gübre, motorin ve sulama elektriği fiyatlarını ve Bakanlık, TKDK, il müdürlüğü, zirai mücadele, pancar, kuraklık ve TARSİM duyurularını cuma günleri tabloya işler.',
    durum: 'Web sayfalarının okunup yorumlanmasını gerektirdiğinden Claude\'a bağlıdır.' },
  { ad: 'Drive dosyalarını uygulamaya eşitle', zaman: 'Her gün 06:53 (gerektiğinde elle)',
    ne: 'Drive\'daki yeni ve değişen belgeleri (PDF faturalar, faaliyet raporları, ilk kez gelen dosyalar) inceleyip ESK_Bilgi, Bilgi Bankası\'ndaki diğer kapanan ay özetleri (Aslım, sürü hareketleri, stok sayımı) ve Dersler sayfasına işler; ESK_Aylık satırını faturayla teyit eder.',
    durum: 'Farklı yapıdaki belgelerin yorumlanmasını gerektirdiğinden Claude\'a bağlıdır. ESK_Aylık ay kapanışı uygulama sunucusundadır ("ESK ay kapanışı" işi). Elle çalıştırmak için Claude\'a "Drive eşitlemeyi şimdi çalıştır" yazılması yeterlidir.' }
];

var ZI_KAYIT_ONEK_ = 'ZI_KAYIT_';
var ZI_KAPALI_ONEK_ = 'ZI_KAPALI_';

function ziBul_(anahtar) { return ZI_ISLER_.filter(function (x) { return x.anahtar === anahtar; })[0]; }
function ziFonksiyon_(is) { return 'zi_' + is.anahtar; }

// Tetikleyicilerin çağırdığı sarmalayıcılar (adları değiştirilmez).
function zi_hazir(e) { ziCalistir_('hazir', e); }
function zi_ozet(e) { ziCalistir_('ozet', e); }
function zi_hafta(e) { ziCalistir_('hafta', e); }
function zi_envanter(e) { ziCalistir_('envanter', e); }
function zi_rasyon(e) { ziCalistir_('rasyon', e); }
function zi_suru(e) { ziCalistir_('suru', e); }
function zi_saglik(e) { ziCalistir_('saglik', e); }
function zi_km(e) { ziCalistir_('km', e); }
function zi_surum(e) { ziCalistir_('surum', e); }
function zi_mm60(e) { ziCalistir_('mm60', e); }
function zi_mb51(e) { ziCalistir_('mb51', e); }
function zi_rasyonsap(e) { ziCalistir_('rasyonsap', e); }
function zi_kapanis(e) { ziCalistir_('kapanis', e); }
function zi_ortak(e) { ziCalistir_('ortak', e); }
function zi_piyasa(e) { ziCalistir_('piyasa', e); }

/** İşi çalıştırır ve sonucunu kaydeder. Kapatılmış iş zamanlayıcıdan gelirse çalışmaz. */
// İş zinciri (18.12.2026): işler aynı anda çalışmaz; bir iş sürerken başlayan iş sıraya alınır. Kaynak verisini değiştiren
// bir iş bittiğinde uygulamanın okuduğu hazır veri paketi de sıraya alınır, böylece yeni veri uygulamaya gecikmeden ulaşır.
var ZI_CALISAN_ = 'ZI_CALISAN';
var ZI_ZINCIR_DISI_ = { hazir: 1, ozet: 1, hafta: 1, km: 1, surum: 1 };
var ZI_AZAMI_SURE_ = 7 * 60 * 1000;   // Apps Script çalışma sınırı 6 dk; daha eski kayıt yarıda kalmış sayılır.

/** İşi (yinelenmeden) "Şimdi çalıştır" sırasına ekler ve sıra tetikleyicisini kurar. */
function ziSirayaEkle_(k, gecikme) {
  var pr = PropertiesService.getScriptProperties();
  var l = (pr.getProperty('ZI_KUYRUK') || '').split(',').filter(String), sade = k.replace(/^z:/, '');
  if (l.some(function (x) { return x.replace(/^z:/, '') === sade; })) return;
  l.push(k);
  pr.setProperty('ZI_KUYRUK', l.join(','));
  if (!ScriptApp.getProjectTriggers().some(function (x) { return x.getHandlerFunction() === 'ziKuyruk_'; })) {
    ScriptApp.newTrigger('ziKuyruk_').timeBased().after(gecikme || 1000).create();
  }
}

/** Düzenleyiciden elle çalıştırılan hazırlık işlevlerinden sonra hazır veriyi yeniler. */
function ziHazirSirala_() { try { ziSirayaEkle_('z:hazir', 60 * 1000); } catch (e) {} }

// GÜNCELLEME İZLEME (18.12.2026): kaynak dosyaların son güncelleme saatleri her saat kaydedilir; hangi dosyanın hangi
// sıklıkta ve saatte güncellendiği, hangisinin uzun süredir güncellenmediği uygulamada gösterilir. Zamanlanmış işlerin
// saatleri bu düzene göre belirlenir. KVKK: yalnızca dosya adı ve saat; dosyayı kimin güncellediği alınmaz.
var GI_DOSYA_ = 'guncelleme_izleme.json';
function guncellemeIzle_() {
  var o = kmJsonOku_(GI_DOSYA_, null) || {}, sinir = Date.now() - 60 * 86400000;
  o.kaynaklar = o.kaynaklar || {};
  function ekle(anahtar, ad, bolum, f) {
    if (!f) return;
    var t = f.getLastUpdated().getTime(), k = o.kaynaklar[anahtar] = o.kaynaklar[anahtar] || { g: [] };
    k.ad = ad; k.bolum = bolum; k.son = t;
    if (k.g.indexOf(t) < 0) k.g.push(t);
    k.g = k.g.filter(function (x) { return x >= sinir; }).sort(function (a, b) { return a - b; });
  }
  kaynakAyarlariUygula_();
  var p = PropertiesService.getScriptProperties().getProperties();
  KA_KAYNAKLAR_.forEach(function (k) {
    if (k.tur === 'klasor' || k.anahtar === 'canliHayvan') return;   // canlı hayvan: ayın dosyası aşağıda
    var id = p[KA_ONEK_ + k.anahtar] || (KA_VARSAYILAN_ || {})[k.anahtar];
    try { if (id) ekle(k.anahtar, k.ad, k.bolum, DriveApp.getFileById(id)); } catch (e) {}
  });
  DETAY_DOSYALAR_.forEach(function (d) {
    try { var s = detayDosyasi_(d.ara); if (s) ekle('sube|' + d.isletme, d.isletme + ' günlük raporu', 'Hayvancılık', DriveApp.getFileById(s.getId())); } catch (e) {}
  });
  try { var ch = canliHayvanDosyasi_(); if (ch) ekle('canliOzet', 'Canlı Hayvan Güncel Özet Raporu', 'Hayvancılık', DriveApp.getFileById(ch.getId())); } catch (e) {}
  o.zaman = Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss");
  o.baslangic = o.baslangic || o.zaman;   // izlemenin başladığı an (düzen 7 günden sonra değerlendirilir)
  kmJsonYaz_(GI_DOSYA_, o);
  try { var gf = kmVeriDosyasi_(GI_DOSYA_); if (gf) CacheService.getScriptCache().remove('dosya_guncelleme_izleme_' + gf.getId() + '_n'); } catch (e) {}
}

function ziCalistir_(anahtar, e, elle) {
  var is = ziBul_(anahtar);
  if (!is) return;
  var pr = PropertiesService.getScriptProperties();
  if (!elle && pr.getProperty(ZI_KAPALI_ONEK_ + anahtar) === '1') { ziEskiTemizle_(); return; }
  // Aynı anda tek iş: başka bir iş sürüyorsa bu iş sıraya alınır (5 dakikalık özet takibi yalnızca atlanır).
  var kilit = LockService.getScriptLock(), calisan = null;
  if (!kilit.tryLock(20000)) { if (anahtar !== 'ozet') ziSirayaEkle_((elle ? '' : 'z:') + anahtar, 60 * 1000); return; }
  try {
    var c = (pr.getProperty(ZI_CALISAN_) || '').split('|');
    if (c[0] && Date.now() - Number(c[1] || 0) < ZI_AZAMI_SURE_) calisan = c[0];
    else pr.setProperty(ZI_CALISAN_, anahtar + '|' + Date.now());
  } finally { kilit.releaseLock(); }
  if (calisan) { if (anahtar !== 'ozet') ziSirayaEkle_((elle ? '' : 'z:') + anahtar, 60 * 1000); return; }
  kaynakAyarlariUygula_();
  var bas = Date.now(), durum = 'tamam', mesaj;
  try {
    mesaj = is.fn(!!elle);
  } catch (err) {
    durum = 'hata';
    mesaj = String(err && err.message || err);
  } finally {
    pr.deleteProperty(ZI_CALISAN_);
  }
  if (mesaj === null) return;   // çalışma saati dışında
  ziKayitEkle_(anahtar, { zaman: Utilities.formatDate(new Date(bas), TZ_, "yyyy-MM-dd'T'HH:mm:ss"), sure: Math.round((Date.now() - bas) / 1000),
    durum: durum, mesaj: String(mesaj || '').slice(0, 300), elle: !!elle });
  // Kaynak dosyaların güncellenme saatleri saatlik hazır veri çalışmasında izlenir.
  if (anahtar === 'hazir' && durum === 'tamam') { try { guncellemeIzle_(); } catch (e3) {} }
  // Zincir: kaynak verisini değiştiren iş bittiyse hazır veri sıraya alınır ("güncel / atlandı" sonuçlarında gerekmez).
  if (durum === 'tamam' && !ZI_ZINCIR_DISI_[anahtar] && !/güncel|atland|değişmedi|değişiklik yok/i.test(String(mesaj || ''))) {
    try { ziSirayaEkle_('z:hazir', 60 * 1000); } catch (e2) {}
  }
  ziEskiTemizle_();
}

/** İş başına son 10 çalışma tutulur. Dakikalık işte yalnızca durum değiştiğinde ya da saatte bir yeni satır eklenir. */
function ziKayitEkle_(anahtar, k) {
  var pr = PropertiesService.getScriptProperties(), l = [];
  try { l = JSON.parse(pr.getProperty(ZI_KAYIT_ONEK_ + anahtar) || '[]'); } catch (e) { l = []; }
  var son = l[0];
  if (anahtar === 'ozet' && son && !k.elle && son.durum === k.durum && String(son.zaman).slice(0, 13) === k.zaman.slice(0, 13)) l[0] = k;
  else l.unshift(k);
  pr.setProperty(ZI_KAYIT_ONEK_ + anahtar, JSON.stringify(l.slice(0, 10)));
}

/** Günlük (belirli saatte çalışan) iş mi? Bunlar ayrı tetikleyici kullanmaz; saatlik ziSaatlik_ tetikleyicisi sıraya alır. */
function ziGunluk_(is) { return is.kur.every(function (z) { return z.gun !== undefined; }); }

function ziTetikleyiciKur_(is) {
  if (ziGunluk_(is)) { ziSaatlikKur_(); return; }
  var f = ziFonksiyon_(is);
  is.kur.forEach(function (z) {
    var t = ScriptApp.newTrigger(f).timeBased();
    if (z.dakika) t.everyMinutes(z.dakika).create();
    else if (z.saat) t.everyHours(z.saat).create();
    else { t = t.everyDays(1).atHour(z.gun); if (z.dk) t = t.nearMinute(z.dk); t.create(); }
  });
}

/** Önceki sürümlerin kurduğu tetikleyicileri sarmalayıcılara taşır; kendiliğinden yeniden kurulanları kaldırır;
 *  yeni eklenen işleri ilk kez kurar. */
function ziEskiTemizle_() {
  var pr = PropertiesService.getScriptProperties();
  // Tetikleyici sınırı (20): günlük işlerin ayrı tetikleyicileri ve eski adlı tetikleyiciler kaldırılır, tek saatlik dağıtıcı kurulur.
  if (pr.getProperty('ZI_SAATLIK') !== '1') {
    var gunlukF = {};
    ZI_ISLER_.forEach(function (is) { if (ziGunluk_(is)) { gunlukF[ziFonksiyon_(is)] = 1; if (is.eski) gunlukF[is.eski] = 1; } });
    ScriptApp.getProjectTriggers().forEach(function (x) { if (gunlukF[x.getHandlerFunction()]) ScriptApp.deleteTrigger(x); });
    ZI_ISLER_.forEach(function (is) { if (ziGunluk_(is)) pr.setProperty('ZI_TASINDI_' + is.anahtar, '1'); });
    ziSaatlikKur_();
    pr.setProperty('ZI_SAATLIK', '1');
  }
  // 16.12.2026: canlı hayvan özet takibi dakikada bir yerine 5 dakikada bir çalışır (her çalışma 10–40 sn sürüyor, uygulamayı yavaşlatıyordu).
  if (pr.getProperty('ZI_OZET_5DK') !== '1') {
    var ozt = ScriptApp.getProjectTriggers().filter(function (x) { return x.getHandlerFunction() === 'zi_ozet'; });
    if (ozt.length) {
      ozt.forEach(function (x) { ScriptApp.deleteTrigger(x); });
      ScriptApp.newTrigger('zi_ozet').timeBased().everyMinutes(5).create();
    }
    pr.setProperty('ZI_OZET_5DK', '1');
  }
  // Çalışmış tek seferlik geçmiş yazımı tetikleyicisi kalmışsa kaldırılır.
  if (pr.getProperty('DETAY_BICIM') === '2') {
    ScriptApp.getProjectTriggers().forEach(function (x) { if (x.getHandlerFunction() === 'detayGecmisiAl') ScriptApp.deleteTrigger(x); });
  }
  var t = ScriptApp.getProjectTriggers();
  ZI_ISLER_.forEach(function (is) {
    if (ziGunluk_(is)) {   // günlük işler: eski / ayrı tetikleyici kalmışsa (ör. eski kod yeniden kurduysa) kaldırılır
      t.forEach(function (x) { if (x.getHandlerFunction() === ziFonksiyon_(is) || x.getHandlerFunction() === is.eski) ScriptApp.deleteTrigger(x); });
      pr.setProperty('ZI_TASINDI_' + is.anahtar, '1');
      return;
    }
    // Eski karşılığı olmayan yeni iş: ilk kez bir kez kurulur (kapatılmışsa kurulmaz).
    if (!is.eski) {
      if (pr.getProperty('ZI_TASINDI_' + is.anahtar) === '1' || pr.getProperty(ZI_KAPALI_ONEK_ + is.anahtar) === '1') return;
      if (!t.some(function (x) { return x.getHandlerFunction() === ziFonksiyon_(is); })) ziTetikleyiciKur_(is);
      pr.setProperty('ZI_TASINDI_' + is.anahtar, '1');
      return;
    }
    var eski = t.filter(function (x) { return x.getHandlerFunction() === is.eski; });
    if (!eski.length) return;
    var yeniVar = t.some(function (x) { return x.getHandlerFunction() === ziFonksiyon_(is); });
    // İlk taşıma: iş kapatılmamışsa aynı zamanlamayla sarmalayıcı kurulur.
    if (!yeniVar && pr.getProperty(ZI_KAPALI_ONEK_ + is.anahtar) !== '1' && pr.getProperty('ZI_TASINDI_' + is.anahtar) !== '1') ziTetikleyiciKur_(is);
    pr.setProperty('ZI_TASINDI_' + is.anahtar, '1');
    eski.forEach(function (x) { ScriptApp.deleteTrigger(x); });
  });
}

/** Uygulama: işler listesi. */
function ziListe_() {
  ziEskiTemizle_();
  var pr = PropertiesService.getScriptProperties(), p = pr.getProperties(), t = ScriptApp.getProjectTriggers();
  return {
    ok: true,
    saat: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"),
    isler: ZI_ISLER_.map(function (is) {
      var kayit = [];
      try { kayit = JSON.parse(p[ZI_KAYIT_ONEK_ + is.anahtar] || '[]'); } catch (e) {}
      var f = ziGunluk_(is) ? 'ziSaatlik_' : ziFonksiyon_(is);
      var acik = t.some(function (x) { return x.getHandlerFunction() === f; }) && p[ZI_KAPALI_ONEK_ + is.anahtar] !== '1';
      return { anahtar: is.anahtar, ad: is.ad, zaman: is.zaman, aciklama: is.aciklama, acik: acik,
        kuyrukta: (p.ZI_KUYRUK || '').split(',').some(function (k) { return k === is.anahtar || k === 'z:' + is.anahtar; }), kayitlar: kayit };
    }),
    claude: ZI_CLAUDE_
  };
}

/** Uygulama: işi açar ya da kapatır. */
function ziAcKapa_(g) {
  var is = ziBul_(g.anahtar);
  if (!is) return { ok: false, hata: 'İş bulunamadı.' };
  var acik = String(g.acik) === '1', pr = PropertiesService.getScriptProperties();
  if (!ziGunluk_(is)) ScriptApp.getProjectTriggers().forEach(function (x) {
    if (x.getHandlerFunction() === ziFonksiyon_(is) || x.getHandlerFunction() === is.eski) ScriptApp.deleteTrigger(x);
  });
  if (acik) { pr.deleteProperty(ZI_KAPALI_ONEK_ + is.anahtar); ziTetikleyiciKur_(is); }
  else pr.setProperty(ZI_KAPALI_ONEK_ + is.anahtar, '1');
  pr.setProperty('ZI_TASINDI_' + is.anahtar, '1');
  return { ok: true, mesaj: is.ad + (acik ? ' açıldı (' + is.zaman + ').' : ' kapatıldı; zamanlanmış olarak çalışmaz.') };
}

/** Uygulama: işi hemen (yaklaşık 1 dakika içinde) arka planda çalıştırır. Sonuç iş kaydında görünür. */
function ziSimdi_(g) {
  var is = ziBul_(g.anahtar);
  if (!is) return { ok: false, hata: 'İş bulunamadı.' };
  var pr = PropertiesService.getScriptProperties();
  var l = (pr.getProperty('ZI_KUYRUK') || '').split(',').filter(String);
  if (l.indexOf(is.anahtar) < 0) l.push(is.anahtar);
  pr.setProperty('ZI_KUYRUK', l.join(','));
  if (!ScriptApp.getProjectTriggers().some(function (x) { return x.getHandlerFunction() === 'ziKuyruk_'; })) {
    ScriptApp.newTrigger('ziKuyruk_').timeBased().after(1000).create();
  }
  return { ok: true, mesaj: is.ad + ' sıraya alındı; yaklaşık 1 dakika içinde başlar. Sonucu bu ekranı yenileyerek görebilirsiniz.' };
}

/** "Şimdi çalıştır" sırası: her çalışmada bir iş; sıra bitmediyse kendini yeniden kurar. */
function ziKuyruk_() {
  ScriptApp.getProjectTriggers().forEach(function (x) { if (x.getHandlerFunction() === 'ziKuyruk_') ScriptApp.deleteTrigger(x); });
  var pr = PropertiesService.getScriptProperties();
  var l = (pr.getProperty('ZI_KUYRUK') || '').split(',').filter(String);
  if (!l.length) return;
  var anahtar = l.shift(), zamanli = anahtar.indexOf('z:') === 0;
  if (zamanli) anahtar = anahtar.slice(2);
  pr.setProperty('ZI_KUYRUK', l.join(','));
  if (l.length) ScriptApp.newTrigger('ziKuyruk_').timeBased().after(60 * 1000).create();
  ziCalistir_(anahtar, null, !zamanli);
}

/** Saatlik dağıtıcı tetikleyiciyi (tek) kurar. */
function ziSaatlikKur_() {
  if (!ScriptApp.getProjectTriggers().some(function (x) { return x.getHandlerFunction() === 'ziSaatlik_'; })) {
    ScriptApp.newTrigger('ziSaatlik_').timeBased().everyHours(1).create();
  }
}

/** Saatte bir: saati gelen günlük işleri (kapatılmamış olanları) dakika sırasıyla "Şimdi çalıştır" sırasına ekler;
 *  her iş ayrı çalışmada (1 dakika arayla) yürür. */
function ziSaatlik_() {
  var pr = PropertiesService.getScriptProperties(), saat = Number(Utilities.formatDate(new Date(), TZ_, 'H'));
  var yeni = [];
  ZI_ISLER_.forEach(function (is) {
    if (!ziGunluk_(is) || pr.getProperty(ZI_KAPALI_ONEK_ + is.anahtar) === '1') return;
    is.kur.forEach(function (z) { if (z.gun === saat) yeni.push({ k: 'z:' + is.anahtar, dk: z.dk || 0 }); });
  });
  if (!yeni.length) return;
  yeni.sort(function (a, b) { return a.dk - b.dk; });
  var l = (pr.getProperty('ZI_KUYRUK') || '').split(',').filter(String);
  yeni.forEach(function (x) { if (l.indexOf(x.k) < 0) l.push(x.k); });
  pr.setProperty('ZI_KUYRUK', l.join(','));
  if (!ScriptApp.getProjectTriggers().some(function (x) { return x.getHandlerFunction() === 'ziKuyruk_'; })) {
    ScriptApp.newTrigger('ziKuyruk_').timeBased().after(1000).create();
  }
}

// ---------------------------------------------------------------------------------------------------------------
// HAFTALIK RAPOR SAYFASI: "Hafta GG.AA-GG.AA" sayfaları formüllüdür; yalnızca B3 (hafta başlangıcı) ve not hücreleri
// elle değişir. Yeni haftada en yeni sayfa kopyalanır, B3'e haftanın pazartesisi yazılır. Not 4 (ESK kesilen dana)
// Hayvan_Özet'ten yeniden yazılır; not 6'daki "son veri günü" tarihi güncellenir. Diğer notlara dokunulmaz.
// KVKK: yalnızca tarih ve adet kullanılır.
var HS_DESEN_ = /^Hafta (\d{2})\.(\d{2})-(\d{2})\.(\d{2})$/;
var HS_ESK_ = 'ESK-Taşağıl Çiftliği Besi Danası';

function hsGun_(k, ek) {   // 'yyyy-MM-dd' + gün → 'yyyy-MM-dd' (saat diliminden bağımsız)
  var d = new Date(Date.UTC(+k.slice(0, 4), +k.slice(5, 7) - 1, +k.slice(8, 10)) + (ek || 0) * 86400000);
  return d.toISOString().slice(0, 10);
}
function hsPazartesi_(k) {
  var gun = new Date(Date.UTC(+k.slice(0, 4), +k.slice(5, 7) - 1, +k.slice(8, 10))).getUTCDay();
  return hsGun_(k, -((gun + 6) % 7));
}
function hsKisa_(k) { return k.slice(8, 10) + '.' + k.slice(5, 7); }

function haftaSayfasi_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), en = null, enBas = '';
  ss.getSheets().forEach(function (sh) {
    if (!HS_DESEN_.test(sh.getName())) return;
    var b = tarihCoz_(sh.getRange('B3').getValue());
    if (b && b > enBas) { en = sh; enBas = b; }
  });
  if (!en) return 'Hafta sayfası bulunamadı; işlem yapılmadı.';
  var pzt = hsPazartesi_(bugun_()), mesaj = [];
  if (enBas < pzt) {
    var ad = 'Hafta ' + hsKisa_(pzt) + '-' + hsKisa_(hsGun_(pzt, 6));
    if (ss.getSheetByName(ad)) return '"' + ad + '" adlı sayfa var ama B3 tarihi farklı; elle kontrol edin.';
    var yeni = en.copyTo(ss).setName(ad);
    ss.setActiveSheet(yeni);
    ss.moveActiveSheet(en.getIndex());
    yeni.getRange('B3').setValue(yazTarih_(pzt));
    SpreadsheetApp.flush();
    mesaj.push('"' + ad + '" açıldı.');
    en = yeni; enBas = pzt;
  }
  // Hayvan_Özet: ESK günlük kesilen dana ve son veri günü
  var oz = ss.getSheetByName(SAYFALAR.ozet), son = sonSatirA_(oz), gunluk = {}, sonGun = '';
  if (son >= 2) {
    oz.getRange(2, 1, son - 1, 11).getValues().forEach(function (r) {
      var k = tarihCoz_(r[0]);
      if (!k) return;
      if (k > sonGun) sonGun = k;
      if (String(r[1]).trim() === HS_ESK_) gunluk[k] = r[10] === '' || r[10] === null ? 0 : sayi_(r[10]);
    });
  }
  function liste(bas) {
    var l = [];
    for (var i = 0; i < 7; i++) { var k = hsGun_(bas, i); if (k in gunluk) l.push(hsKisa_(k) + ': ' + gunluk[k]); }
    return l.length ? l.join(', ') : 'kayıt yok';
  }
  var notlar = en.getRange('A60:A80').getValues();
  for (var i = 0; i < notlar.length; i++) {
    var t = String(notlar[i][0]), y = t;
    if (/^4\. Kesilen dana/.test(t)) {
      y = '4. Kesilen dana: ESK-Taşağıl satırındaki değer haftalık toplamdır ve ESK-Taşağıl günlük kesilen dana kayıtlarından derlenir. ' +
        'Bu hafta: ' + liste(enBas) + '. Önceki hafta: ' + liste(hsGun_(enBas, -7)) + '. ESK-Taşağıl çiftlikler toplamına dahil değildir.';
    } else if (sonGun && /son veri günü \d{2}\.\d{2}\.\d{4}/.test(t)) {
      y = t.replace(/son veri günü \d{2}\.\d{2}\.\d{4}/, 'son veri günü ' + yazTarih_(sonGun));
    }
    if (y !== t) en.getRange(60 + i, 1).setValue(y);
  }
  mesaj.push('Son sayfa: ' + en.getName() + (sonGun ? '; son veri günü ' + yazTarih_(sonGun) + '.' : '.'));
  return mesaj.join(' ');
}

// ---------------------------------------------------------------------------------------------------------------
// KRİTİK GÖSTERGELER RAPORU: uygulama haftada bir (pazartesi ya da haftanın ilk açılışında) önceki haftanın raporunu
// Kritik Göstergeler ekranıyla aynı hesaptan PDF olarak hazırlar; sunucu yalnızca klasöre kaydeder. Aynı haftanın
// raporu (önceki dönemde Claude'un oluşturduğu doküman dahil) klasörde varsa yenisi yazılmaz.
// KVKK: rapor yalnızca çiftlik toplamlarını içerir; klasör paylaşılmaz.
var KRITIK_KLASOR_ = '1hBaRsrIf7UdADmT_HEs6-aaWj923yAHW';

function kritikRaporKaydet_(g) {
  var ad = String(g.ad || '');
  if (!/^Kritik Göstergeler Raporu – [0-9A-Za-zÇĞİÖŞÜçğıöşü\- ]{6,40}\.pdf$/.test(ad)) return { ok: false, hata: 'Geçersiz rapor adı.' };
  var bayt = Utilities.base64Decode(String(g.pdf || ''));
  if (bayt.length < 100 || bayt.length > 5 * 1024 * 1024) return { ok: false, hata: 'Rapor dosyası okunamadı.' };
  var klasor = DriveApp.getFolderById(KRITIK_KLASOR_), baslik = ad.replace(/\.pdf$/, ''), it = klasor.getFiles();
  while (it.hasNext()) {
    var f = it.next();
    if (!f.isTrashed() && f.getName().replace(/\.pdf$/, '') === baslik) return { ok: true, mevcut: true, mesaj: 'Bu haftanın raporu zaten kayıtlı: ' + baslik };
  }
  klasor.createFile(Utilities.newBlob(bayt, 'application/pdf', ad));
  return { ok: true, mesaj: 'Kritik Göstergeler raporu kaydedildi: ' + baslik };
}

/** doPost yönlendirmesi: Sistem Yönetimi işlemleri (yalnızca sahibi). */
function sistemYonetimi_(g) {
  switch (g.tur) {
    case 'ziListe': return ziListe_();
    case 'ziAcKapa': return ziAcKapa_(g);
    case 'ziSimdi': return ziSimdi_(g);
    case 'kaListe': return kaynakListesiAyar_();
    case 'kaAyarla': return kaynakAyarla_(g);
    case 'kaSifirla': return kaynakSifirla_(g);
    case 'ziKritikKaydet': return kritikRaporKaydet_(g);
  }
  return { ok: false, hata: 'Bilinmeyen işlem.' };
}

// Kaynak ayarları her çalışmada (zamanlanmış işler, arka plan devam işleri dahil) uygulanır. Bu dosya projedeki
// dosyaların en sonunda yer almalıdır; kimlik değişkenleri henüz tanımlı değilse burada uygulanmaz, doGet/doPost
// ve zamanlanmış işler çalışırken uygulanır.
(function () {
  try {
    var g = globalThis;
    var hazir = KA_KAYNAKLAR_.every(function (k) { return k.degisken.every(function (d) { return typeof g[d] === 'string'; }); });
    if (hazir) kaynakAyarlariUygula_();
  } catch (e) { /* yetkisiz çalışma (basit tetikleyici) */ }
})();
