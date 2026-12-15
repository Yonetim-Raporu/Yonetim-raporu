// SaglikArsivi.gs — Hastalık Dağılımı ve Sürü Sağlığı ve Üreme arşivlerinin sunucuda üretilmesi.
// araclar/hastalik/olustur.py ve araclar/hastalik/uygulamalar.py betiklerinin birebir karşılığıdır (kurallar aynen
// taşındı; sonuçlar sentetik verilerle iki tarafta karşılaştırılarak doğrulandı). Önceden Claude'un "Drive dosyalarını
// uygulamaya eşitle" görevi bu betikleri her gün çalıştırıyordu; artık "Sağlık arşivleri" zamanlanmış işi üretir.
//
// Kaynak: Drive › SAĞLIK RAPORLARI klasöründeki (ve Taşağıl ESK ithal ölüm/kesim listeleri) Şekersüt revir-fresh, buzağılık tedavi, doğan ve ölen buzağılar,
// Panagro kesim listeleri, Fethiye / Pangev / Aslım veteriner uygulama dosyaları ve Şekersüt tohumlama bilgisi.
// Yeni yıl dosyaları klasörde adından bulunur.
// KVKK: Kaynak dosyalar yalnızca sunucuda okunur, hiçbir yere gönderilmez. Küpe / tasma numaraları yalnızca aynı vakayı
//   iki kez saymamak için bellekte kullanılır; çıktıda yalnızca tarih, çiftlik, hayvan grubu, hastalık / sonuç ve adet
//   bulunur. Personel, veteriner hekim, eksper, alıcı/satıcı ve plaka sütunları okunmaz.

var SA_KLASOR_ = '15YlEGRi1LYMeqQEx25MgG0XcuxrhEsH7';   // SAĞLIK RAPORLARI
var SA_KAYNAK_ = {
  sek_revir_2022: '1nPwfDxOlj1duzZwTxDDyMRDhpN6cOcf4zrSd0H8QHI4', sek_revir_2023: '1yn0TzNLFawuYGur8oe8G1pmPmYkpZ8nHkxcxR1z4QFw',
  sek_revir_2024: '1TjVwbqUNsQEDfyvwGODnw7jFro4KIOawdYy-difVJZs', sek_revir_2025: '13U47BtcvxCHiO5SazQc3ULpe4vh3P-xFGZZ0SItAkco',
  sek_revir_2026: '1ImwCcCc8tDmkJYkFfDmwdoWGxDEre3OkUX3_e-4it1E', sek_buz_2022: '1QbgufQaofVpYfqlmYLpVTuUykLJ0FAq9uqE1w3Xz4AY',
  sek_buz_2023: '1VdA8AsA9xSy3H0OmdZ2f2R3OQ3pU_5c8ezhv1t9ANwo', sek_buz_2025: '1shXVDhzFkrNWfs98kNVKPJVXmjTZMfebPNgB9mqckoM',
  sek_buz_2026: '11m9fjCU5zAJWsMmD6u4O-yqTa6kJszTBjgr0pPOHVHs', sek_dogol_2022: '1fiVyp10obZK3eNuo4t64ne5b2fuCHZK3s_mp9fNSdcI',
  sek_dogol_2023: '1-615G2FMt2BP1IKti6wMu2Hdn99JiESWokGwXN_kNX8', sek_dogol_2024: '1SB_CEPRY9KIkToaLBWIDVG4asD81u6s23YdoOfAneMs',
  sek_kesim_2022_11: '1xL1gDep75h5NNVDH2ZAyVTLPUCp2vZkifjhr-x7C8Kw', sek_kesim_2022_12: '1IN5Ms6mmDE_X0pO1aDfFtZZCspuN-ML7mqaxHwW5sJI',
  sek_kesim_2023_01: '1EhCOU9AscLTuTtHbTy-hxOf4uVoIFKABcWh6BDoI0kY', sek_kesim_2023_02: '1kLCzK5L05RLQrOzhAxlN29fhBkJ2mL3jqAa8Xf1KZHg',
  sek_kesim_2023_03: '16TOJcxqWb76fyR5SpZWNbUwSx1AU18lP2a-8bO_U6Qk', fethiye_2026: '1jlkJMBMoTAREyZ3Ce-Jci5bdqzJNzO7eQqbiJb0Yr68',
  aslim_2022: '19rXj7KFWgxN4yISPos7p9IR4CMcX-_ABF13iVdI9Q2Q', aslim_2023: '1lGz22SoNx5n6G8cnPeMcD-YHe2cpNxFU1Wf3rLEFyQM',
  aslim_2024: '1LD1vfZLirRcvbzPBZMGuNBLXnGQdAZoLCEJ_fc_QIdU', aslim_2025: '1F5cSZHPsUYxPjvkkJR2b6dZnKOucuKjDzMP9Vl0m_vw',
  aslim_2026: '1YVDeUdA25CuVX-PLMRNMTCGAspolsZTPRx2Oocy9TNc', pangev_2022: '1NYTHZOEOUFslDcO7843r2FTgnE0FaO5AkiZbO7TQhBo',
  pangev_2025: '17SqZRIHc1xwFVIbfz4LNt5MnlYyBu57CX6areNbjeT4', pangev_2026: '1MG649z9qYo0gbNpD2noUpQYRD9eUMzWCw6VMKisjb_M',
  toh_2024: '1m4iwqW_R0KzRav1DXxADv0teaHhkOJxGBX36ox881_Y', toh_2025: '1UgrIrB-0qTjBwn0qIUfVOlBidjpHSz42cWnWaUailG4',
  toh_2026: '1pZ_Y3uIgyweMGxULlCtvX1eitW-cwvH3ByX9qAmdcI4'
};
// Yeni yıl dosyalarının adları (klasörde ve alt klasörlerinde aranır; kısayolların hedefleri dahil).
var SA_AD_KURALI_ = [
  [/^ŞEKERSÜT (20\d\d) REV[İI]R/, 'sek_revir_'], [/^(?:ŞEKERSÜT )?(?:(20\d\d) )?BUZAĞILIK TEDAV[İI] ?(20\d\d)?/, 'sek_buz_'],
  [/^ŞEKERSÜT (20\d\d) DOĞAN VE ÖLEN/, 'sek_dogol_'], [/^(20\d\d) YILI FETH[İI]YE .*VETER[İI]NER/, 'fethiye_'],
  [/^ASLIM VETER[İI]NER(?:L[İI]K)? UYGULAMASI (20\d\d)/, 'aslim_'], [/^(20\d\d)(?: YILI|-) ?PANGEV.*VETER[İI]NER/, 'pangev_'],
  [/^ŞEKERSÜT İŞLETMES[İI] (20\d\d) YILI TOHUMLAMA/, 'toh_']
];

// ------------------------------------------------------------------------------------------------ Python uyumluluğu
var SA_W_ = '\\p{L}\\p{N}_';
/** Python 're' desenini JS'e çevirir: \b ve \w Unicode harfleri kapsar (Python davranışı). */
function saRe_(d, b) {
  var s = d.split('\\b').join('(?:(?<=[' + SA_W_ + '])(?![' + SA_W_ + '])|(?<![' + SA_W_ + '])(?=[' + SA_W_ + ']))')
    .split('\\w').join('[' + SA_W_ + ']');
  return new RegExp(s, 'u' + (b || ''));
}
/** Python str() karşılığı (boş hücre None'dır). */
function saStr_(v) {
  if (v === null || v === undefined) return 'None';
  if (v === true) return 'True';
  if (v === false) return 'False';
  if (v instanceof Date) return saGun_(v) + ' 00:00:00';
  if (typeof v === 'number') return Number.isInteger(v) ? String(v) : String(v);
  return String(v);
}
function saBuyuk_(s) {
  var t = s === null || s === undefined || s === '' || s === 0 || s === false ? '' : saStr_(s);
  return t.replace(/i/g, 'İ').replace(/ı/g, 'I').toUpperCase().trim();
}
function saGun_(d) { return Utilities.formatDate(d, TZ_, 'yyyy-MM-dd'); }
function saBugun_() { return saGun_(new Date()); }
function saYil_(t) { return +t.slice(0, 4); }
function saAy_(t) { return +t.slice(5, 7); }
function saGunNo_(t) { return +t.slice(8, 10); }
/** Tarih → 'yyyy-MM-dd' ya da null (Python tarih()). */
function saTarih_(v) {
  if (v instanceof Date) return saGun_(v);
  var m = /^(\d{1,2})[./](\d{1,2})[./](\d{4})/.exec(String(v === null || v === undefined ? '' : v).trim());
  if (!m) return null;
  var y = +m[3], a = +m[2], g = +m[1];
  if (a < 1 || a > 12 || g < 1 || g > new Date(Date.UTC(y, a, 0)).getUTCDate() || y < 1) return null;
  return ('000' + y).slice(-4) + '-' + ('0' + a).slice(-2) + '-' + ('0' + g).slice(-2);
}
function saHucre_(r, i) { return i !== null && i !== undefined && i < r.length ? r[i] : null; }
function saBos_(v) { return v === null || v === undefined || v === ''; }
/** Python round(): yarıda çifte yuvarlar. */
function saRound_(v, n) {
  var k = Math.pow(10, n || 0), x = v * k, f = Math.floor(x), fark = x - f;
  var r = Math.abs(fark - 0.5) < 1e-9 ? (f % 2 === 0 ? f : f + 1) : Math.round(x);
  return r / k;
}
function saCap_(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1).toLowerCase() : s; }
/** Python demet karşılaştırması (sayı ya da metin). */
function saKarsilastir_(a, b) {
  for (var i = 0; i < Math.min(a.length, b.length); i++) {
    if (a[i] === b[i]) continue;
    return a[i] < b[i] ? -1 : 1;
  }
  return a.length - b.length;
}
var SA_AYIRAC_ = '\u0001';

var SA_AYLAR_ = ['OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN', 'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK'];
var SA_AY_KISA_ = { 'AĞUTOS': 8 };

var SA_KURALLAR_ = [
  ['Anafilaktik şok (aşı sonrası)', 'ANAF[İI]LAK|AŞI SONRASI'],
  ['TB şüphesi', '\\bTB\\b|TÜBERK|TUBERK|TBC'],
  ['Kan paraziti', 'THE[İI]?LER|BABES|ANAPLAS|KAN PARAZ'],
  ['Abomasum deplasmanı', 'DEPLAS|DEPLES|ABOMAS|\\bLDA\\b|\\bRDA\\b|ŞİRDEN'],
  ['Süt humması/hipokalsemi', 'HUMMA|HİPO ?KALS|HIPOKALS|SÜT HUM|YATALAK'],
  ['Ketoz', 'KETOZ|KETOS|KETON'],
  ['Son atılmaması (retensiyo)', 'RETENS|SON ATIL|ATILMAYAN|SONU AT'],
  ['Prolapsus (sarkma)', 'PROLAP|SARKMA'],
  ['Ölü doğum', 'ÖLÜ DOĞ'],
  ['Abort', 'ABORT|YAVRU AT|ATIK|NEOSPORA'],
  ['Leptospirozis', 'LEPTOS'],
  ['Şap', '\\bŞAP\\b'],
  ['Güç doğum', 'GÜÇ DOĞ|DİSTO|DISTO|ZOR DOĞ|SEZARYEN'],
  ['Doğum travması/yırtık', 'YIRTIK|DOĞUM TRAV|VAJ.*YIR'],
  ['Son atılmaması (retensiyo)', 'UTERUS.*YAPIŞ'],
  ['Prolapsus (sarkma)', 'PROLAB'],
  ['Mastit', 'MAST[İI]T|MEME|KANLI|SAĞ ÖN|SOL ÖN|SAĞ ARKA|SOL ARKA|KÖR|GÖĞÜS|GÖGÜS|SUBKL|PEYNİR'],
  ['Metrit', 'METR[İI]T|METİR|MERİT|ENDOMET|AKINTI|P[İI]YOMET'],
  ['İnfertilite', 'İNFERT|INFERT|KİST|KIST|GEBE KAL|DÖL|ANÖSTR|ANOSTR|REPEAT|BOŞ KAL'],
  ['Solunum/pnömoni', 'PN[EÖOU]*M|PN\\w*MON|PNÖM|PNOM|PNEUM|SOLUNUM|HIRILTI|AKCİĞER|AKÇİĞER|AMF[İI]ZEM|BRONŞ|ÖKSÜR|NEFES'],
  ['İshal', 'İSHAL|ISHAL|D[İI]ARE|DEH[İI]DRAS'],
  ['Enterit/enterotoksemi', 'ENTER[İI]T|ENTEROTOK|ENTERETOK|GASTRO'],
  ['Göbek iltihabı', 'GÖBEK|OMFAL|OMFOL|OMPHAL'],
  ['Septisemi', 'SEPT[İI]'],
  ['Peritonit', 'PER[İI]TON'],
  ['Blat (şişkinlik)', 'TİMPAN|TIMPAN|BLAT|ŞİŞKİNLİK|GAZ'],
  ['İndigesyon', 'İNDİGES|INDIGES|KONS?T[İI]P|KABIZ|ASİDOZ|ASIDOZ'],
  ['Sindirim bozukluğu', 'SİNDİRİM|HAZIMSIZ|RUMEN'],
  ['Mide/bağırsak', 'MİDE|BAĞIRSAK|BARSAK|ATRES|İNVAJ|VOLVUL|TIKANIK|KOLİK|SEKUM|SECUM|OBST'],
  ['Topallık/ayak', 'TOPAL|AYAK|TIRNAK|ÖKÇE|DERMAT|PANARİ|LAMİNİT|YÜRÜY|HOOF|TABAN ÜLSER'],
  ['Eklem/artrit', 'ARTR[İI]T|ARTH|ART[İI]T[İI]S|EKLEM'],
  ['Kırık/travma', 'KIRIK|KIRIĞ|TRAVMA|SIKIŞ|ÇIKIK|LUX|LUKZ|KOPMA|EZİL|BURKUL|DARBE|DÜŞME|ATLAMA|ÇATI AYIR'],
  ['Yatma/kalkamama', 'YATT|YATMIŞ|YATI+\\b|KALKAMI|KALKMADA'],
  ['Felç', 'FELÇ|PARAL|PARAPL|SİNİRSEL'],
  ['Kalp yetmezliği', 'KALP'],
  ['Karaciğer yetmezliği/dejenerasyon', 'KARAC[İI]ĞER|KARAÇİĞER|KARACIĞER|HEPAT|DEJENER|DEJERENA'],
  ['İdrar yolu/taş', 'İDRAR|IDRAR|S[İI]ST[İI]T|ÜROL|TAŞ|ANÜRİ|NEFRİT'],
  ['Apse', 'APSE|ABSE'],
  ['Yara/pişik', 'YARA|PİŞİK|PIŞIK|KAŞINT|UYUZ|MANTAR'],
  ['Göz', 'GÖZ|KERAT|KONJ'],
  ['Kulak', 'KULAK'],
  ['Kanama', 'KANAMA|HEMOR|DAMAR'],
  ['Şişlik', 'ŞİŞ'],
  ['Ödem', 'ÖDEM'],
  ['Ateş', 'ATEŞ|ATES'],
  ['Durgunluk/iştahsızlık', 'DURGUN|İŞTAH|ISTAH|HALSİZ|YEM YEME|KAŞEKT|GELİŞİM BOZ|GENEL DURUM|TÜYÜ KARIŞIK'],
  ['Günsüz/zayıf doğum', 'GÜNSÜZ|ZAYIF|PREMAT|ERKEN DOĞ'],
  ['Doğumsal anomali', 'ANOMAL|KONJEN|SAKAT DOĞ|FREEMART'],
  ['Ani ölüm', 'AN[İI] ÖLÜM'],
  ['Şok', 'ŞOK'],
  ['Yaşlılık', 'YAŞLI'],
  ['Verim düşüklüğü', 'VER[İI]M|SÜTÜ? DÜŞÜK|SÜTÜ YOK|DAMIZLIK DEĞER|DAM\\. DEĞER']
];
var SA_DERLENMIS_ = null, SA_BOS_, SA_RUTIN_, SA_RUTIN_HARIC_;
function saDerle_() {
  if (SA_DERLENMIS_) return;
  SA_DERLENMIS_ = SA_KURALLAR_.map(function (k) { return [k[0], saRe_(k[1])]; });
  SA_BOS_ = saRe_('^(NONE|-+|\\.|0|TESP[İI]T ED[İI]LEMED[İI].*|HASTALIK TESP[İI]T.*)?$');
  SA_RUTIN_ = saRe_('^(HASTALIK|TEŞHİS|ZYLEX|HİPRA|DOĞUMHANE|DOGUMHANE|DOĞUM PROTOK|SÜT TAKİB|' +
    'SAĞIMHANEYE SIĞ|DOĞUM YAPTI|DOĞUM HAYVAN|KESİM|FRESH|KAN TEST|KURUYA AYRIL|' +
    'FATRO|BOYNUZ$|TEMİZ$|SÜTÜNE BAK|SÜTÜ ÖLÇ|EŞ AL|EŞ ATA|GEBE \\d|TOHUMLAMANIN|LOHUSA|DOHUMHANE|DOĞUM PROT|SAĞIM YAPILAMA|KURUYA AL|TR\\d{6,}|ŞEKERSÜT \\d+|[\\d.,\\s]+$)|KONTROL');
  SA_RUTIN_HARIC_ = saRe_('MAST|METR|PN|SOLUNUM|TOPAL|İSHAL');
}

function saGrup_(metin) {
  saDerle_();
  var m = saBuyuk_(metin);
  if (SA_BOS_.test(m)) return 'Belirtilmemiş';
  if (SA_RUTIN_.test(m) && !SA_RUTIN_HARIC_.test(m)) return 'Belirtilmemiş';
  for (var i = 0; i < SA_DERLENMIS_.length; i++) if (SA_DERLENMIS_[i][1].test(m)) return SA_DERLENMIS_[i][0];
  return 'Diğer';
}

function saSayfaAyi_(ad) {
  var a = saBuyuk_(ad);
  for (var k in SA_AY_KISA_) if (a.indexOf(k) === 0) return SA_AY_KISA_[k];
  for (var i = 0; i < SA_AYLAR_.length; i++) {
    var ay = SA_AYLAR_[i];
    if (a.indexOf(ay) === 0 || a.slice(-(ay.length + 1)) === ' ' + ay || (' ' + a + ' ').indexOf(' ' + ay + ' ') >= 0) return i + 1;
  }
  return null;
}

function saBaslikBul_(rows) {
  var gerekli = Array.prototype.slice.call(arguments, 1);
  for (var i = 0; i < Math.min(12, rows.length); i++) {
    var h = rows[i].map(saBuyuk_);
    if (gerekli.every(function (g) { return h.some(function (x) { return x.indexOf(g) >= 0; }); })) return [i, h];
  }
  return [null, null];
}

function saSutun_(h) {
  for (var a = 1; a < arguments.length; a++) {
    for (var i = 0; i < h.length; i++) if (h[i].indexOf(arguments[a]) >= 0) return i;
  }
  return null;
}

// ------------------------------------------------------------------------------------------------ HASTALIK ARŞİVİ
function SaHastalik_() { this.say = {}; this.gun = {}; this.vaka = {}; this.sayac = 0; }
SaHastalik_.prototype.ekle = function (yil, ay, ciftlik, cins, hastalik, sonuc, adet, anahtar, gun) {
  if (adet === undefined || adet === null) adet = 1;
  if (!yil || !ay || adet <= 0 || yil < 2015) return;
  if (anahtar !== undefined && anahtar !== null) {
    var kv = [yil, ay, ciftlik, hastalik, anahtar].join(SA_AYIRAC_);
    if (this.vaka[kv]) return;
    this.vaka[kv] = true;
  }
  var k = [yil, ay, ciftlik, cins, hastalik, sonuc].join(SA_AYIRAC_);
  this.say[k] = (this.say[k] || 0) + adet;
  var g = gun && saYil_(gun) === yil && saAy_(gun) === ay ? saGunNo_(gun) : 0;
  var kg = k + SA_AYIRAC_ + g;
  this.gun[kg] = (this.gun[kg] || 0) + adet;
};
SaHastalik_.prototype.tekil = function () { return 'satir#' + (++this.sayac); };

var SA_KURU_ = /KÖR|KURUYA|KURU ÇIK|KURUT/;

function saSekRevir_(a, kitap, yil) {
  kitap.forEach(function (ws) {
    var ay = saSayfaAyi_(ws.ad);
    if (!ay) return;
    var rows = ws.rows, b = saBaslikBul_(rows, 'TASMA', 'TEŞH'), bi = b[0], h = b[1];
    if (bi === null) return;
    var ct = saSutun_(h, 'TASMA'), ck = saSutun_(h, 'KÜPE'), cte = saSutun_(h, 'TEŞH');
    var gun = bi > 0 ? saTarih_(saHucre_(rows[bi - 1], 0)) : null;
    for (var i = bi + 1; i < rows.length; i++) {
      var r = rows[i], gb = saTarih_(saHucre_(r, 0));
      if (gb && saBos_(saHucre_(r, ct))) { gun = gb; continue; }
      var t = saHucre_(r, cte), kim = saHucre_(r, ct) || saHucre_(r, ck);
      if (saBos_(t) || saBos_(kim) || saBuyuk_(t) === 'TEŞHİS') continue;
      var g = saGrup_(t);
      if (g === 'Belirtilmemiş') continue;
      var sonuc = SA_KURU_.test(saBuyuk_(t)) ? 'Kuru' : 'Tedavi (kalım)';
      a.ekle(yil, ay, 'Şekersüt', 'İnek', g, sonuc, 1, 'revir' + SA_AYIRAC_ + saBuyuk_(kim), gun);
    }
  });
}

function saSekBuz_(a, kitap, yil) {
  kitap.forEach(function (ws) {
    var ay = saSayfaAyi_(ws.ad);
    if (!ay) return;
    var rows = ws.rows, b = saBaslikBul_(rows, 'KÜPE', 'HASTALIK'), bi = b[0], h = b[1];
    if (bi === null) return;
    var ck = saSutun_(h, 'KÜPE'), cku = saSutun_(h, 'KULUBE'), ch = saSutun_(h, 'HASTALIK'), gun = null;
    for (var i = bi + 1; i < rows.length; i++) {
      var r = rows[i], gb = saTarih_(saHucre_(r, 0));
      if (gb) gun = gb;
      var t = saHucre_(r, ch), kim = saHucre_(r, ck) || saHucre_(r, cku);
      if (saBos_(t) || saBos_(kim)) continue;
      var g = saGrup_(t);
      if (g === 'Belirtilmemiş') continue;
      a.ekle(yil, ay, 'Şekersüt', 'Buzağı', g, 'Tedavi (kalım)', 1, 'buz' + SA_AYIRAC_ + saBuyuk_(kim), gun);
    }
  });
}

function saSekDogolHastalik_(a, kitap) {
  kitap.forEach(function (ws) {
    if (!saSayfaAyi_(ws.ad)) return;
    var rows = ws.rows, b = saBaslikBul_(rows, 'ÖLÜM TAR', 'ÖLÜM SEB'), bi = b[0], h = b[1];
    if (bi === null) return;
    var cot = saSutun_(h, 'ÖLÜM TAR'), cos = saSutun_(h, 'ÖLÜM SEB'), ck = cot - 3;
    for (var i = bi + 1; i < rows.length; i++) {
      var r = rows[i], t = saTarih_(saHucre_(r, cot));
      if (!t || saBos_(saHucre_(r, ck))) continue;
      a.ekle(saYil_(t), saAy_(t), 'Şekersüt', 'Buzağı', saGrup_(saHucre_(r, cos)), 'Ölüm', 1, 'olum' + SA_AYIRAC_ + saBuyuk_(saHucre_(r, ck)), t);
    }
  });
}

function saCinsGrubu_(metin, varsayilan) {
  var m = saBuyuk_(metin);
  if (/BUZAĞI|BUZAGI|İGLO|IGLO|SÜTTEN KES|DOĞUMHANE BUZ/.test(m)) return 'Buzağı';
  if (m.indexOf('DÜVE') >= 0) return 'Düve';
  if (/DİŞİ DANA|DISI DANA/.test(m)) return 'Dişi dana';
  if (m.indexOf('DANA') >= 0) return 'Besi danası';
  if (/ERKEK|BOĞA/.test(m)) return 'Besi danası';
  if (/İNEK|SAĞMAL|KURU|FRESH|YÜKSEK|DÜŞÜK|ORTA|REVİR/.test(m)) return 'İnek';
  return varsayilan === undefined ? 'İnek' : varsayilan;
}
var SA_NORMAL_KESIM_ = /NORMAL|BES[İI] SONU|BESİ|EKONOM|MALİYET|SATIŞ|EMANET/;

function saFethiye_(a, kitap) {
  kitap.forEach(function (ws) {
    var ad = saBuyuk_(ws.ad), rows = ws.rows, b, bi, h, i, r, t;
    if (ad.indexOf('ÖLÜM') === 0) {
      b = saBaslikBul_(rows, 'ÖLÜM SEB'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct = saSutun_(h, 'ÖLÜM TAR'), cg = saSutun_(h, 'GRUB'), cs = saSutun_(h, 'ÖLÜM SEB'), ck = saSutun_(h, 'KÜPE');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct));
        if (!t) continue;
        a.ekle(saYil_(t), saAy_(t), 'Şekersüt', saCinsGrubu_(saHucre_(r, cg), 'Belirtilmemiş'), saGrup_(saHucre_(r, cs)), 'Ölüm', 1,
          'olum' + SA_AYIRAC_ + saBuyuk_(saHucre_(r, ck)), t);
      }
    } else if (ad.indexOf('REVİR') === 0) {
      b = saBaslikBul_(rows, 'TEŞH', 'BAŞLANGI'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var cte = saSutun_(h, 'TEŞH'), cb = saSutun_(h, 'BAŞLANGI');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, cb));
        var kim = saHucre_(r, 0), te = saHucre_(r, cte);
        if (!t || saBos_(kim) || saBos_(te)) continue;
        var g = saGrup_(te);
        if (g === 'Belirtilmemiş') continue;
        var sonuc = SA_KURU_.test(saBuyuk_(te)) ? 'Kuru' : 'Tedavi (kalım)';
        a.ekle(saYil_(t), saAy_(t), 'Şekersüt', 'İnek', g, sonuc, 1, 'revir' + SA_AYIRAC_ + saBuyuk_(kim), t);
      }
    } else if (ad.indexOf('BUZA') === 0) {
      b = saBaslikBul_(rows, 'KÜPE', 'HASTALIK'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ck2 = saSutun_(h, 'KÜPE'), cku = saSutun_(h, 'KULUBE'), ch = saSutun_(h, 'HASTALIK'), cb2 = saSutun_(h, 'BAŞLANGI');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, cb2));
        var te2 = saHucre_(r, ch), kim2 = saHucre_(r, ck2) || saHucre_(r, cku);
        if (!t || saBos_(te2) || saBos_(kim2)) continue;
        var g2 = saGrup_(te2);
        if (g2 === 'Belirtilmemiş') continue;
        a.ekle(saYil_(t), saAy_(t), 'Şekersüt', 'Buzağı', g2, 'Tedavi (kalım)', 1, 'buz' + SA_AYIRAC_ + saBuyuk_(kim2), t);
      }
    } else if (ad.indexOf('KESİM') === 0) {
      b = saBaslikBul_(rows, 'KESİM ŞEK', 'HASTALIK'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct3 = saSutun_(h, 'TARİH'), cg3 = saSutun_(h, 'GRUB'), chs = saSutun_(h, 'HASTALIK'), ck3 = saSutun_(h, 'KÜPE');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct3));
        var neden = saBuyuk_(saHucre_(r, chs));
        if (!t || !neden || SA_NORMAL_KESIM_.test(neden)) continue;
        a.ekle(saYil_(t), saAy_(t), 'Şekersüt', saCinsGrubu_(saHucre_(r, cg3)), saGrup_(neden), neden.indexOf('İMHA') >= 0 ? 'İmha' : 'Kesim', 1,
          'kesim' + SA_AYIRAC_ + saBuyuk_(saHucre_(r, ck3)), t);
      }
    }
  });
}

function saSekKesim_(a, kitap, yil, ay) {
  kitap.forEach(function (ws) {
    var t = saTarih_(ws.ad), rows = ws.rows, bi = 0;
    while (true) {
      var b = saBaslikBul_(rows.slice(bi), 'HASTALIK', 'DURUM');
      if (b[0] === null) break;
      bi += b[0];
      var h = b[1], ck = saSutun_(h, 'KÜPE'), chs = saSutun_(h, 'HASTALIK'), cd = saSutun_(h, 'DURUM');
      for (var i = bi + 1; i < rows.length; i++) {
        var r = rows[i];
        if (saBuyuk_(saHucre_(r, chs)) === 'HASTALIK') break;
        var neden = saHucre_(r, chs);
        if (saBos_(neden)) continue;
        var y = t ? saYil_(t) : yil, m = t ? saAy_(t) : ay;
        a.ekle(y, m, 'Şekersüt', saCinsGrubu_(saHucre_(r, cd)), saGrup_(neden), 'Kesim', 1,
          'kesim' + SA_AYIRAC_ + (saBuyuk_(saHucre_(r, ck)) || a.tekil()), t);
      }
      bi += 1;
    }
  });
}

function saAdetOku_(metin) {
  var m = /^\s*(\d{1,4})\s*(KÜPES[İI]Z\s*)?(DANA|BAŞ|HAYVAN|İTHAL|ITHAL|ERKEK|DÜVE)/.exec(saBuyuk_(metin));
  return m ? +m[1] : 1;
}

function saAslimHastalik_(a, kitap) {
  kitap.forEach(function (ws) {
    var ad = saBuyuk_(ws.ad), rows = ws.rows, ciftlik = ad.indexOf('TAŞAĞIL') >= 0 ? 'Taşağıl' : 'Aslım', b, bi, h, i, r, t;
    if (ad.indexOf('ÖLÜM') >= 0) {
      b = saBaslikBul_(rows, 'ÖLÜM TAR'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct = saSutun_(h, 'ÖLÜM TAR'), co = saSutun_(h, 'OTOPS'), ca = saSutun_(h, 'AÇIKLAMA');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct));
        if (!t) continue;
        a.ekle(saYil_(t), saAy_(t), ciftlik, 'Besi danası', saGrup_(saHucre_(r, co) || saHucre_(r, ca)), 'Ölüm', 1, null, t);
      }
    } else if (ad.indexOf('KESİM') === 0) {
      b = saBaslikBul_(rows, 'KESİM TAR'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct2 = saSutun_(h, 'KESİM TAR'), ch = saSutun_(h, 'HAYVAN B'), cd = saSutun_(h, 'KESİM DUR'), ctp = saSutun_(h, 'KESİM TİP'), ca2 = saSutun_(h, 'AÇIKLAMA');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct2));
        var tur = saBuyuk_(saHucre_(r, cd)) + ' ' + saBuyuk_(saHucre_(r, ctp));
        if (!t || !/ZOR|ACİL|ACIL|SİGORTA|SIGORTA|HASTA/.test(tur)) continue;
        a.ekle(saYil_(t), saAy_(t), ciftlik, 'Besi danası', saGrup_(saHucre_(r, ca2)), 'Kesim', saAdetOku_(saHucre_(r, ch)), null, t);
      }
    } else if (ad.indexOf('TEDAVİ') === 0) {
      b = saBaslikBul_(rows, 'TEŞH'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct3 = saSutun_(h, 'TARİH'), ck = saSutun_(h, 'KÜPE'), cte = saSutun_(h, 'TEŞH');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct3));
        if (!t) continue;
        var metin = saHucre_(r, cte);
        String(metin === null || metin === undefined || metin === '' ? '' : saStr_(metin)).split(/\s+-\s+|\/|\+/).forEach(function (parca) {
          var g = saGrup_(parca);
          if (g === 'Belirtilmemiş') return;
          a.ekle(saYil_(t), saAy_(t), ciftlik, 'Besi danası', g, 'Tedavi (kalım)', saAdetOku_(saHucre_(r, ck)), null, t);
        });
      }
    }
  });
}

function saPangevHastalik_(a, kitap) {
  kitap.forEach(function (ws) {
    var ad = saBuyuk_(ws.ad), rows = ws.rows, b, bi, h, i, r, t;
    if (ad.indexOf('TEDAVİ') >= 0) {
      b = saBaslikBul_(rows, 'TEŞH'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct = saSutun_(h, 'TARİH'), cte = saSutun_(h, 'TEŞH'), ckim = saSutun_(h, 'TASMA', 'HAYVAN NO', 'KÜPE'), cg = saSutun_(h, 'GRUP', 'KONUM');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct));
        var te = saHucre_(r, cte);
        if (!t || saBos_(te)) continue;
        var g = saGrup_(te);
        if (g === 'Belirtilmemiş') continue;
        var kim = saBuyuk_(saHucre_(r, ckim)), cins = saCinsGrubu_(saStr_(saHucre_(r, cg)) + ' ' + saBuyuk_(te));
        var toplu = saBuyuk_(te).indexOf('TOPLU') >= 0;
        a.ekle(saYil_(t), saAy_(t), 'Pangev', cins, g, 'Tedavi (kalım)', 1, 'ted' + SA_AYIRAC_ + kim + (toplu ? '|' + t : ''), t);
      }
    } else if (ad.indexOf('ABORT') >= 0 || ad.indexOf('ÖLÜ DOĞUM') === 0) {
      b = saBaslikBul_(rows, 'TARİH', 'AÇIKLAMA'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct2 = saSutun_(h, 'TARİH'), cg2 = saSutun_(h, 'GRUP'), ck = saSutun_(h, 'KÜPE'), ca = saSutun_(h, 'AÇIKLAMA');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct2));
        if (!t) continue;
        var aciklama = saBuyuk_(saHucre_(r, ca));
        if (aciklama.indexOf('ÖLÜ DOĞ') >= 0 || (ad.indexOf('ÖLÜ DOĞUM') === 0 && aciklama.indexOf('ABORT') < 0)) {
          a.ekle(saYil_(t), saAy_(t), 'Pangev', 'Buzağı', 'Ölü doğum', 'Ölüm', 1, ['oludogum', saBuyuk_(saHucre_(r, ck)), t].join(SA_AYIRAC_), t);
        } else {
          var cins2 = saBuyuk_(saHucre_(r, cg2)).indexOf('DÜVE') >= 0 ? 'Düve' : 'İnek';
          a.ekle(saYil_(t), saAy_(t), 'Pangev', cins2, 'Abort', 'Tedavi (kalım)', 1, ['abort', saBuyuk_(saHucre_(r, ck)), t].join(SA_AYIRAC_), t);
        }
      }
    } else if (ad.indexOf('ÖLÜM') === 0) {
      b = saBaslikBul_(rows, 'TARİH', 'AÇIKLAMA'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct3 = saSutun_(h, 'TARİH'), cc = saSutun_(h, 'CİNSİYET'), ck3 = saSutun_(h, 'KONUM'), ca3 = saSutun_(h, 'AÇIKLAMA');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct3));
        if (!t) continue;
        a.ekle(saYil_(t), saAy_(t), 'Pangev', saCinsGrubu_(saStr_(saHucre_(r, ck3)) + ' ' + saStr_(saHucre_(r, cc))), saGrup_(saHucre_(r, ca3)), 'Ölüm', 1, null, t);
      }
    } else if (ad.indexOf('KESİM') === 0) {
      b = saBaslikBul_(rows, 'TARİH', 'AÇIKLAMA'); bi = b[0]; h = b[1];
      if (bi === null) return;
      var ct4 = saSutun_(h, 'KESİM TAR', 'UYGULAMA TAR', 'TARİH'), ck4 = saSutun_(h, 'KONUM'), ca4 = saSutun_(h, 'AÇIKLAMA');
      for (i = bi + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct4));
        var neden = saBuyuk_(saHucre_(r, ca4));
        if (!t || (neden && SA_NORMAL_KESIM_.test(neden))) continue;
        a.ekle(saYil_(t), saAy_(t), 'Pangev', saCinsGrubu_(saHucre_(r, ck4)), saGrup_(neden), 'Kesim', 1, null, t);
      }
    }
  });
}

// ---- Taşağıl (ESK) ithal besi: aylık "TAŞAĞIL-ESK İTHAL ÖLÜM / KESİM <AY> <YIL>" dosyaları (yalnızca sunucuda; Python
//      betiklerinde yoktur). KESİM sayfasında besi sonu (normal) kesimler alınmaz; kalan (acil/zorunlu) kesimler ve
//      ÖLÜM sayfasındaki ölümler Taşağıl · Besi danası olarak sayılır. Kartela, plaka, şoför ve küpe sütunları okunmaz.
var SA_ESK_GENEL_ = /AHIR ?DA|PADOK(TA)?|ÖLDÜ|ÖLÜ BULUN|ÖLÜM|ACİL|ACIL|KES[İI]M|ZORUNLU|SEVK|YOLDA|NEDEN[İI]|BEL[İI]RS[İI]Z|[^A-ZÇĞİÖŞÜ]/g;
function saEskNeden_(v) {
  var m = saBuyuk_(v);
  if (!m.replace(SA_ESK_GENEL_, '')) return 'Belirtilmemiş';
  if (/KÖR/.test(m) && !/MEME/.test(m)) return 'Göz';   // besi danasında "kör" göz kaybıdır (meme değil)
  return saGrup_(v);
}
function saEskIthal_(a, kitap) {
  kitap.forEach(function (ws) {
    var ad = saBuyuk_(ws.ad), rows = ws.rows, b, h, i, r, t;
    if (ad === 'KESİM') {
      b = saBaslikBul_(rows, 'TARİH', 'KESİLEN'); h = b[1];
      if (b[0] === null) return;
      var ct = saSutun_(h, 'TARİH'), cn = saSutun_(h, 'KESİLEN'), cs = saSutun_(h, 'KESİM NEDEN');
      for (i = b[0] + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct));
        var adet = saSayi_(saHucre_(r, cn)), neden = saBuyuk_(saHucre_(r, cs));
        if (!t || !adet || adet <= 0 || SA_NORMAL_KESIM_.test(neden)) continue;
        a.ekle(saYil_(t), saAy_(t), 'Taşağıl', 'Besi danası', saEskNeden_(saHucre_(r, cs)), neden.indexOf('İMHA') >= 0 ? 'İmha' : 'Kesim', Math.round(adet), null, t);
      }
    } else if (ad === 'ÖLÜM') {
      b = saBaslikBul_(rows, 'TARİH', 'ÖLÜM NEDEN'); h = b[1];
      if (b[0] === null) return;
      var ct2 = saSutun_(h, 'TARİH'), cs2 = saSutun_(h, 'ÖLÜM NEDEN');
      for (i = b[0] + 1; i < rows.length; i++) {
        r = rows[i]; t = saTarih_(saHucre_(r, ct2));
        if (!t) continue;
        a.ekle(saYil_(t), saAy_(t), 'Taşağıl', 'Besi danası', saEskNeden_(saHucre_(r, cs2)), 'Ölüm', 1, null, t);
      }
    }
  });
}

/** kitaplar: {ad: [{ad, rows}]} (ad: sek_revir_2026 …). Python main() ile aynı sıra: fethiye en son. */
function saHastalikUret_(kitaplar, bugun) {
  var a = new SaHastalik_();
  Object.keys(kitaplar).sort(function (x, y) {
    return saKarsilastir_([x.indexOf('fethiye') === 0 ? 1 : 0, x], [y.indexOf('fethiye') === 0 ? 1 : 0, y]);
  }).forEach(function (ad) {
    var k = kitaplar[ad], yil = /\d{4}$/.test(ad) ? +ad.slice(-4) : null;
    if (ad.indexOf('sek_revir') === 0) saSekRevir_(a, k, yil);
    else if (ad.indexOf('sek_buz') === 0) saSekBuz_(a, k, yil);
    else if (ad.indexOf('sek_kesim') === 0) saSekKesim_(a, k, +ad.slice(10, 14), +ad.slice(15, 17));
    else if (ad.indexOf('sek_dogol') === 0) saSekDogolHastalik_(a, k);
    else if (ad.indexOf('fethiye') === 0) saFethiye_(a, k);
    else if (ad.indexOf('aslim') === 0) saAslimHastalik_(a, k);
    else if (ad.indexOf('pangev') === 0) saPangevHastalik_(a, k);
    else if (ad.indexOf('esk_ithal') === 0) saEskIthal_(a, k);
  });
  var bY = saYil_(bugun), bA = saAy_(bugun), say = {};
  Object.keys(a.say).forEach(function (k) {
    var p = k.split(SA_AYIRAC_);
    if (saKarsilastir_([+p[0], +p[1]], [bY, bA]) <= 0) say[k] = a.say[k];
  });
  function anahtar(k) { var p = k.split(SA_AYIRAC_); return [+p[0], +p[1], p[2], p[3], p[4], p[5]].concat(p.length > 6 ? [+p[6]] : []); }
  var listeler = {}, idx = {};
  [['ciftlik', 2], ['cins', 3], ['hastalik', 4], ['sonuc', 5]].forEach(function (x) {
    var s = {};
    Object.keys(say).forEach(function (k) { s[anahtar(k)[x[1]]] = true; });
    listeler[x[0]] = Object.keys(s).sort(function (p, q) { return p < q ? -1 : p > q ? 1 : 0; });
    idx[x[0]] = {};
    listeler[x[0]].forEach(function (v, n) { idx[x[0]][v] = n; });
  });
  function sirala(o) { return Object.keys(o).map(function (k) { return [anahtar(k), o[k]]; }).sort(function (p, q) { return saKarsilastir_(p[0], q[0]); }); }
  var kayit = sirala(say).map(function (x) {
    var k = x[0];
    return [k[0], k[1], idx.ciftlik[k[2]], idx.cins[k[3]], idx.hastalik[k[4]], idx.sonuc[k[5]], x[1]];
  });
  var gunluk = sirala(a.gun).filter(function (x) { return say[x[0].slice(0, 6).join(SA_AYIRAC_)] !== undefined; }).map(function (x) {
    var k = x[0];
    return [k[0], k[1], k[6], idx.ciftlik[k[2]], idx.cins[k[3]], idx.hastalik[k[4]], idx.sonuc[k[5]], x[1]];
  });
  return {
    ciftlik: listeler.ciftlik, cins: listeler.cins, hastalik: listeler.hastalik, sonuc: listeler.sonuc, kayit: kayit, gunluk: gunluk,
    kaynak: 'Drive › SAĞLIK RAPORLARI: Şekersüt revir-fresh, buzağılık tedavi, doğan ve ölen ' +
      'buzağılar, Panagro kesim listeleri (Kas 2022–Mar 2023), 2026 Fethiye revir/buzağılık tedavi ve ölüm/kesim listeleri; ' +
      'Aslım ve Pangev veteriner uygulamaları (Pangev abort/ölü doğum dahil); Taşağıl (ESK) ithal ölüm/kesim listeleri. Fethiye = Şekersüt, Erentepe = Pangev. ' +
      'Mesaj/sohbet kaynağı yok.',
    olusturma: bugun
  };
}

// ------------------------------------------------------------------------------------------------ SÜRÜ SAĞLIĞI VE ÜREME
var SA_SEKIL_ = ['Normal', 'Müdahale/güç doğum', 'Günsüz', 'Ölü doğum', 'Abort'];
var SA_GRUP_ = ['İnek', 'Düve', 'Belirtilmemiş'];
var SA_GEBELIK_ = ['Gebe', 'Boş', 'Boş (kist)', 'Diğer'];
var SA_YONTEM_ = ['Gözlem', 'Senkronizasyon', 'Belirtilmemiş'];

function saSayi_(v) {
  if (typeof v === 'number') return v;
  if (v === true) return 1;
  if (v === false) return 0;
  var s = (v === null || v === undefined || v === '' ? '' : saStr_(v)).trim().replace(/ /g, '');
  if (!s) return null;
  if (s.indexOf(',') >= 0 && s.indexOf('.') >= 0) s = s.replace(/\./g, '').replace(',', '.');
  else s = s.replace(/,/g, '.');
  if (!/^[+-]?(\d+\.?\d*(e[+-]?\d+)?|\.\d+(e[+-]?\d+)?|inf|infinity|nan)$/i.test(s)) return null;
  var x = Number(s);
  return isNaN(x) ? null : x;
}
function saGrupBul_(m) {
  m = saBuyuk_(m);
  if (m.indexOf('DÜVE') >= 0) return 1;
  if (/İNEK|SAĞMAL|KURU/.test(m)) return 0;
  return 2;
}
function saSekilBul_(m) {
  m = saBuyuk_(m);
  if (m.indexOf('ABORT') >= 0 || m.indexOf('YAVRU AT') >= 0 || m.indexOf('MUMUF') >= 0 || m.indexOf('MUMİF') >= 0) return 4;
  if (m.indexOf('ÖLÜ DOĞ') >= 0) return 3;
  if (/MÜDAHALE|GÜÇ|ZOR|TERS|SEZARYEN|DİSTOS/.test(m)) return 1;
  if (m.indexOf('GÜNSÜZ') >= 0) return 2;
  return 0;
}

function SaUreme_() {
  this.ciftlik = []; this.dogum = {}; this.dogumG = {}; this.toh = {}; this.tohG = {}; this.boga = {}; this.senk = {};
  this.geb = {}; this.gebG = {}; this.asi = {}; this.gelen = {}; this.satis = {}; this.satisG = {}; this.sut = {}; this.diger = {};
  this.suru = {}; this.sayac = 0;
}
SaUreme_.prototype.ci = function (ad) { if (this.ciftlik.indexOf(ad) < 0) this.ciftlik.push(ad); return ad; };
SaUreme_.prototype.tekil = function () { return 'satir#' + (++this.sayac); };

function saGecerli_(t, bugun) { return !!t && saYil_(t) >= 2010 && saYil_(t) <= saYil_(bugun) && t <= bugun; }
function saK_() { return Array.prototype.slice.call(arguments).join(SA_AYIRAC_); }

function saDogumEkle_(a, ci, t, grup, sekil, anahtar, bugun, ikiz, cins, olu, adet) {
  if (!saGecerli_(t, bugun)) return;
  if (anahtar !== null && anahtar !== undefined) {
    var k = saK_(ci, t, anahtar);
    if (a.dogumG[k]) return;
    a.dogumG[k] = true;
  }
  var kk = saK_(t, a.ci(ci), grup, sekil), d = a.dogum[kk] || (a.dogum[kk] = [0, 0, 0, 0, 0]);
  d[0] += adet === undefined ? 1 : adet;
  d[1] += ikiz ? 1 : 0;
  (cins || []).forEach(function (c) {
    c = saBuyuk_(c);
    if (c.indexOf('ÖL') >= 0) d[4] += 1;
    if (c.charAt(0) === 'D') d[2] += 1; else if (c.charAt(0) === 'E') d[3] += 1;
  });
  d[4] += olu || 0;
}

function saDogumSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'İKİZ', 'CİNSİYET'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ctl = [], cc = [];
  h.forEach(function (x, i) { if (x.indexOf('D.TAR') >= 0 || x === 'TARİH') ctl.push(i); if (x.indexOf('CİNSİYET') === 0) cc.push(i); });
  var cg = saSutun_(h, 'DÜVE /', 'GRUP'), cik = saSutun_(h, 'İKİZ'), ca = saSutun_(h, 'AÇIKLAMA'), ck = saSutun_(h, 'KÜPE NO', 'DOĞURAN', 'TASMA');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], ts = ctl.map(function (i) { return saTarih_(saHucre_(r, i)); }).filter(Boolean);
    if (!ts.length) continue;
    var t = ts.reduce(function (p, q) { return q > p ? q : p; }), anne = saBuyuk_(saHucre_(r, ck));
    if (!anne) continue;
    var acik = saBuyuk_(saHucre_(r, ca)) + ' ' + saBuyuk_(saHucre_(r, cik));
    var cins = cc.map(function (i) { return saHucre_(r, i); }).filter(function (c) { return !saBos_(c) && saStr_(c).trim().charAt(0) !== '-'; });
    var olu = acik.indexOf('ÖLDÜ') >= 0 && !cins.some(function (c) { return saBuyuk_(c).indexOf('ÖL') >= 0; }) ? 1 : 0;
    saDogumEkle_(a, ci, t, cg !== null ? saGrupBul_(saHucre_(r, cg)) : 2, saSekilBul_(acik), anne, bugun,
      saBuyuk_(saHucre_(r, cik)).indexOf('İKİZ') >= 0, cins, olu);
  }
}

function saAbortSayfasi_(a, ci, rows, varsayilan, bugun) {
  var b = saBaslikBul_(rows, 'TARİH', 'AÇIKLAMA'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'ABORT.TAR', 'D.TAR', 'TARİH'), cg = saSutun_(h, 'GRUP'), ck = saSutun_(h, 'KÜPE NO', 'DOĞURAN'), ca = saSutun_(h, 'AÇIKLAMA');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct)) || saTarih_(saHucre_(r, saSutun_(h, 'TARİH'))), anne = saBuyuk_(saHucre_(r, ck));
    if (!t || !anne) continue;
    var s = saSekilBul_(saHucre_(r, ca));
    saDogumEkle_(a, ci, t, saGrupBul_(saHucre_(r, cg)), s === 3 || s === 4 ? s : varsayilan, anne, bugun);
  }
}

function saSekDogolUreme_(a, kitap, bugun) {
  kitap.forEach(function (ws) {
    var rows = ws.rows, b = saBaslikBul_(rows, 'KULAK NO', 'CİNSİYET'), bi = b[0], h = b[1];
    if (bi === null) return;
    var ck = h.indexOf('KULAK NO'), cdt = h.indexOf('D.T.'), cc = h.indexOf('CİNSİYET');
    if (ck < 0 || cdt < 0 || cc < 0) throw new Error('Doğan ve ölen buzağılar sayfasında beklenen sütun yok: ' + ws.ad);
    var abortT = [];
    h.forEach(function (x, i) { if (x === 'TARİH') abortT.push(i); });
    var ca = saSutun_(h, 'GEBELİK GÜN'), cn = saSutun_(h, 'ANNE NO');
    for (var j = bi + 1; j < rows.length; j++) {
      var r = rows[j], t = saTarih_(saHucre_(r, cdt));
      if (t && !saBos_(saHucre_(r, ck))) saDogumEkle_(a, 'Şekersüt', t, 2, 0, saK_('buzagi', saBuyuk_(saHucre_(r, ck))), bugun, false, [saHucre_(r, cc) || '']);
      if (abortT.length && ca !== null) {
        var t2 = saTarih_(saHucre_(r, abortT[abortT.length - 1]));
        if (t2 && !saBos_(saHucre_(r, cn))) {
          var s = saSekilBul_(saHucre_(r, ca));
          saDogumEkle_(a, 'Şekersüt', t2, 2, s === 3 || s === 4 ? s : 4, saK_('abort', saBuyuk_(saHucre_(r, cn))), bugun);
        }
      }
    }
  });
}

function saAslimDogum_(a, rows, bugun) {
  var b = saBaslikBul_(rows, 'DOĞUM TAR', 'DOĞUM ŞEK'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'DOĞUM TAR'), cs = saSutun_(h, 'DOĞUM ŞEK'), cc = saSutun_(h, 'CİNSİYET'), ck = saSutun_(h, 'KULAK KÜPE', 'ANNE'), ca = saSutun_(h, 'AÇIKLAMA');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct));
    if (!t) continue;
    saDogumEkle_(a, 'Aslım', t, 2, saSekilBul_(saHucre_(r, cs)), saBuyuk_(saHucre_(r, ck)) || a.tekil(), bugun,
      saBuyuk_(saHucre_(r, ca)).indexOf('İKİZ') >= 0, [saHucre_(r, cc) || '']);
  }
}

function saTohumlamaSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'TARİH', 'TOHUM'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'TOH. TAR', 'TOHUMLAMA TAR', 'TARİH'), cg = saSutun_(h, 'DÜVE /', 'GRUP'), cs = saSutun_(h, 'TOH. SAY');
  var cb = saSutun_(h, 'BOĞA', 'TOHUM ADI'), cy = saSutun_(h, 'TESPİT', 'UYGULAMA');
  var ckl = [saSutun_(h, 'KÜPE'), saSutun_(h, 'TASMA'), saSutun_(h, 'HAYVAN BİLGİSİ')].filter(function (i) { return i !== null; });
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct)), kim = '';
    for (var q = 0; q < ckl.length; q++) { var x = saBuyuk_(saHucre_(r, ckl[q])); if (x) { kim = x; break; } }
    if (!saGecerli_(t, bugun) || !kim) continue;
    var k = saK_(ci, t, kim);
    if (a.tohG[k]) continue;
    a.tohG[k] = true;
    var n = saSayi_(saHucre_(r, cs)), sira = n === null ? 0 : n <= 1 ? 1 : n === 2 ? 2 : 3;
    var y = saBuyuk_(saHucre_(r, cy)), yontem = y.indexOf('SE') >= 0 && y.indexOf('RON') >= 0 ? 1 : y.indexOf('GÖZLEM') >= 0 ? 0 : 2;
    var key = saK_(t, a.ci(ci), cg !== null ? saGrupBul_(saHucre_(r, cg)) : 2, sira, yontem);
    a.toh[key] = (a.toh[key] || 0) + 1;
    var bo = saBuyuk_(saHucre_(r, cb));
    if (bo && bo.length > 1) { var kb = saK_(saYil_(t), saAy_(t), ci, bo); a.boga[kb] = (a.boga[kb] || 0) + 1; }
  }
}

var SA_HAYVAN_ = /^(HAZIR|AÇIK|TOHUMLANMAYA HAZIR)$/;
var SA_PROTOKOL_ = /GNRH|PGF|PRİD|PRID|TOHUMLAMA|OVAREL|PSG/;
function saSenkSayfasi_(a, ci, rows, bugun) {
  var blok = 0, tarihler = [], oncekiT = null;
  function kapat() {
    if (blok) {
      var t = tarihler.length ? tarihler.reduce(function (p, q) { return q < p ? q : p; }) : oncekiT;
      if (saGecerli_(t, bugun)) { var k = saK_(t, a.ci(ci)); a.senk[k] = (a.senk[k] || 0) + blok; }
    }
    blok = 0; tarihler = [];
  }
  rows.forEach(function (r) {
    var metin = r.filter(function (c) { return typeof c === 'string'; }).map(saBuyuk_);
    var ts = r.filter(function (c) { return c instanceof Date; }).map(saTarih_);
    var hayvan = metin.some(function (m) { return SA_HAYVAN_.test(m); });
    if (hayvan) {
      if (tarihler.length) kapat();
      blok += 1;
    } else if (blok && (ts.length || metin.some(function (m) { return SA_PROTOKOL_.test(m); }))) {
      tarihler = tarihler.concat(ts.filter(Boolean));
    } else if (ts.length && !blok) {
      oncekiT = ts[0];
    }
  });
  kapat();
}

function saGebelikSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'TARİH', 'GEBELİK');
  if (b[0] === null) b = saBaslikBul_(rows, 'TARİH', 'SONUÇ');
  var bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'TARİH', 'KONTROL TAR'), cs = saSutun_(h, 'SONUÇ', 'GEBELİK MUAYENES', 'GEBELİK DURUM'), cg = saSutun_(h, 'İNEK/DÜVE', 'DURUM');
  if (cg === cs) cg = null;
  var ck = saSutun_(h, 'KÜPE', 'TASMA', 'HAYVAN NO');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct)), s = saBuyuk_(saHucre_(r, cs)), kim = saBuyuk_(saHucre_(r, ck));
    if (!saGecerli_(t, bugun) || !s) continue;
    var k = saK_(ci, t, kim || a.tekil());
    if (a.gebG[k]) continue;
    a.gebG[k] = true;
    var sonuc = s.indexOf('KİST') >= 0 ? 2 : s.indexOf('BOŞ') === 0 ? 1 : s.indexOf('GEBE') === 0 ? 0 : 3;
    var key = saK_(t, a.ci(ci), cg !== null ? saGrupBul_(saHucre_(r, cg)) : 2, sonuc);
    a.geb[key] = (a.geb[key] || 0) + 1;
  }
}

function saAsiSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'TARİH', 'AŞI'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'UYGULAMA TAR', 'TARİH'), cad = saSutun_(h, 'YAPILAN AŞI', 'UYGULANAN AŞI', 'AŞI ADI'), ck = saSutun_(h, 'UYGULANAN GRUP', 'KONUM');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct)), ad = saBuyuk_(saHucre_(r, cad)).replace(/\s+/g, ' ');
    if (!saGecerli_(t, bugun) || !ad) continue;
    var key = saK_(t, a.ci(ci), ad, saBuyuk_(saHucre_(r, ck)).replace(/\s+/g, ' '));
    a.asi[key] = (a.asi[key] || 0) + 1;
  }
}

function saGelenSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'TARİH', 'ADET'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'TARİH'), cn = saSutun_(h, 'NEVİ'), cad = saSutun_(h, 'ADET'), cto = saSutun_(h, 'TONAJ');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct)), n = saSayi_(saHucre_(r, cad));
    if (!saGecerli_(t, bugun) || !n) continue;
    var key = saK_(t, a.ci(ci), saBuyuk_(saHucre_(r, cn)) || 'BELİRTİLMEMİŞ'), d = a.gelen[key] || (a.gelen[key] = [0, 0]);
    d[0] += Math.trunc(n);
    d[1] += saSayi_(saHucre_(r, cto)) || 0;
  }
}

function saSatisSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'DURUM KODU', 'TARİH'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'SATILDIĞI TAR');
  if (ct === null) { ct = null; h.forEach(function (x, i) { if (x === 'TARİH') ct = i; }); }
  if (ct === null) throw new Error('Hayvan satışı sayfasında tarih sütunu yok.');
  var ctur = saSutun_(h, 'DURUM KODU'), ckg = saSutun_(h, 'CANLI KG'), cf = saSutun_(h, 'SATIŞ FİYAT', 'TUTAR'), ck = saSutun_(h, 'KAYIT', 'HAYVAN NO');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct)), kim = saBuyuk_(saHucre_(r, ck));
    if (!saGecerli_(t, bugun) || !kim) continue;
    var k = saK_(ci, kim);
    if (a.satisG[k]) continue;
    a.satisG[k] = true;
    var tur = saBuyuk_(saHucre_(r, ctur));
    tur = tur.indexOf('ERKEK') >= 0 && (tur.indexOf('BUZ') >= 0 || tur.indexOf('BZ') >= 0) ? 'Erkek buzağı' : saCap_(tur) || 'Belirtilmemiş';
    var key = saK_(t, a.ci(ci), tur), d = a.satis[key] || (a.satis[key] = [0, 0, 0]);
    d[0] += 1;
    d[1] += saSayi_(saHucre_(r, cf)) || 0;
    d[2] += saSayi_(saHucre_(r, ckg)) || 0;
  }
}

var SA_SUT_ALAN_ = [['miktar', 'MİKTAR'], ['yag', 'YAĞ'], ['protein', 'PROTEİN'], ['ykm', 'YKM'], ['tkm', 'TKM'],
  ['tkm', 'KURU MADDE'], ['ph', 'PH'], ['laktik', 'LAKTİK'], ['shs', 'SOMATİK'], ['bakteri', 'BAKTERİ']];
function saSutSayfasi_(a, ci, rows, bugun) {
  var b = saBaslikBul_(rows, 'TARİH', 'YAĞ'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'TARİH');
  for (var j = bi + 1; j < rows.length; j++) {
    var r = rows[j], t = saTarih_(saHucre_(r, ct));
    if (!saGecerli_(t, bugun)) continue;
    var d = {}, dolu = false;
    SA_SUT_ALAN_.forEach(function (x) {
      var i = saSutun_(h, x[1]), v = i !== null ? saSayi_(saHucre_(r, i)) : null;
      if (v !== null && !(x[0] in d)) { d[x[0]] = saRound_(v, 4); dolu = true; }
    });
    if (dolu) a.sut[saK_(t, a.ci(ci))] = d;
  }
}

function saDigerSayfasi_(a, ci, rows, tur, bugun) {
  var b = saBaslikBul_(rows, 'TAR'), bi = b[0], h = b[1];
  if (bi === null) return;
  var ct = saSutun_(h, 'BAKIM TAR', 'UYGULAMA TAR', 'TARİH');
  for (var j = bi + 1; j < rows.length; j++) {
    var t = saTarih_(saHucre_(rows[j], ct));
    if (!saGecerli_(t, bugun)) continue;
    var k = saK_(t, a.ci(ci), tur);
    a.diger[k] = (a.diger[k] || 0) + 1;
  }
}

var SA_SURU_ = [['sagmal', 'SAĞMAL SAY'], ['bos_inek', 'BOŞ İNEK'], ['toh_inek', 'BUGÜN TOHUMLANAN İNE'],
  ['tohumlu_inek', 'TOHUMLU İNEK'], ['gebe_inek', 'TOPLAM GEBE İNEK'], ['kuru_gebe', 'KURU GEBE'],
  ['genc_duve', 'GENÇ DÜVE'], ['bos_duve', 'BOŞ DÜVE'], ['uygun_duve', 'TOHUMA UYGUN'],
  ['toh_duve', 'BUGÜN TOHUMLANAN DÜV'], ['tohumlu_duve', 'TOHUMLU DÜVE'], ['gebe_duve', 'TOPLAM GEBE DÜVE'],
  ['kizginlik', 'KIZGINLIK']];
function saTohBilgi_(a, kitap, bugun) {
  kitap.forEach(function (ws) {
    var rows = ws.rows, b = saBaslikBul_(rows, 'TARİH', 'SAĞMAL'), bi = b[0], h = b[1];
    if (bi === null) return;
    var idx = SA_SURU_.map(function (x) { return saSutun_(h, x[1]); });
    for (var j = bi + 1; j < rows.length; j++) {
      var r = rows[j], t = saTarih_(saHucre_(r, 0));
      if (!saGecerli_(t, bugun)) continue;
      var v = idx.map(function (i) { return i !== null ? saSayi_(saHucre_(r, i)) : null; });
      if (v[0] === null) continue;
      a.suru[t] = v.map(function (x) { return x === null ? null : Math.trunc(x); });
    }
  });
  a.ci('Şekersüt');
}

function saVeterinerDosyasi_(a, kitap, ci, bugun) {
  kitap.forEach(function (ws) {
    var ad = saBuyuk_(ws.ad), rows = ws.rows;
    if (ad.indexOf('DOĞUM') === 0) { if (ci === 'Aslım') saAslimDogum_(a, rows, bugun); else saDogumSayfasi_(a, ci, rows, bugun); }
    else if (ad.indexOf('ABORT') >= 0 || ad.indexOf('YAVRU AT') >= 0) saAbortSayfasi_(a, ci, rows, 4, bugun);
    else if (ad.indexOf('ÖLÜ DOĞUM') === 0) saAbortSayfasi_(a, ci, rows, 3, bugun);
    else if (ad.indexOf('TOHUMLAMA') === 0) saTohumlamaSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('SENKRON') === 0) saSenkSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('GEBELİK') === 0) saGebelikSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('AŞI') === 0) saAsiSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('GELEN') === 0) saGelenSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('SATIŞ') >= 0) saSatisSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('SÜT ANAL') === 0) saSutSayfasi_(a, ci, rows, bugun);
    else if (ad.indexOf('TIRNAK') === 0) saDigerSayfasi_(a, ci, rows, 'Tırnak bakımı', bugun);
    else if (ad.indexOf('MIKNATIS') === 0) saDigerSayfasi_(a, ci, rows, 'Mıknatıs uygulaması', bugun);
    else if (ad.indexOf('BOYNUZ') === 0) saDigerSayfasi_(a, ci, rows, 'Boynuz köreltme', bugun);
  });
}

function saUremeUret_(kitaplar, bugun) {
  var a = new SaUreme_();
  Object.keys(kitaplar).sort().forEach(function (ad) {
    var k = kitaplar[ad];
    if (ad.indexOf('fethiye') === 0) saVeterinerDosyasi_(a, k, 'Şekersüt', bugun);
    else if (ad.indexOf('pangev') === 0) saVeterinerDosyasi_(a, k, 'Pangev', bugun);
    else if (ad.indexOf('aslim') === 0) saVeterinerDosyasi_(a, k, 'Aslım', bugun);
    else if (ad.indexOf('sek_dogol') === 0) saSekDogolUreme_(a, k, bugun);
    else if (ad.indexOf('toh_') === 0) saTohBilgi_(a, k, bugun);
  });
  function metinSirala(l) { return l.slice().sort(function (p, q) { return p < q ? -1 : p > q ? 1 : 0; }); }
  var cf = metinSirala(a.ciftlik), ci = {};
  cf.forEach(function (c, i) { ci[c] = i; });
  // Anahtarın sayısal alanları (tarihten sonraki grup/şekil/sıra/yöntem/sonuç) sayıya çevrilerek sıralanır.
  function sirala(o, sayisal) {
    return Object.keys(o).map(function (k) {
      var p = k.split(SA_AYIRAC_);
      sayisal.forEach(function (i) { p[i] = +p[i]; });
      return [p, o[k]];
    }).sort(function (x, y) { return saKarsilastir_(x[0], y[0]); });
  }
  function gun(t) { return [saYil_(t), saAy_(t), saGunNo_(t)]; }
  var bogalar = metinSirala(Object.keys(Object.keys(a.boga).reduce(function (s, k) { s[k.split(SA_AYIRAC_)[3]] = true; return s; }, {})));
  var asilar = metinSirala(Object.keys(Object.keys(a.asi).reduce(function (s, k) { s[k.split(SA_AYIRAC_)[2]] = true; return s; }, {})));
  return {
    ciftlik: cf, sekil: SA_SEKIL_, grup: SA_GRUP_, gebelik: SA_GEBELIK_, yontem: SA_YONTEM_, bogalar: bogalar, asilar: asilar,
    dogum: sirala(a.dogum, [2, 3]).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[0][2], x[0][3]]).concat(x[1]); }),
    tohumlama: sirala(a.toh, [2, 3, 4]).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[0][2], x[0][3], x[0][4], x[1]]); }),
    boga: sirala(a.boga, [0, 1]).map(function (x) { return [x[0][0], x[0][1], ci[x[0][2]], bogalar.indexOf(x[0][3]), x[1]]; }),
    senk: sirala(a.senk, []).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[1]]); }),
    gebelikMuayene: sirala(a.geb, [2, 3]).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[0][2], x[0][3], x[1]]); }),
    asi: sirala(a.asi, []).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], asilar.indexOf(x[0][2]), saCap_(x[0][3]), x[1]]); }),
    gelen: sirala(a.gelen, []).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], saCap_(x[0][2]), x[1][0], saRound_(x[1][1])]); }),
    satis: sirala(a.satis, []).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[0][2], x[1][0], saRound_(x[1][1]), saRound_(x[1][2], 1)]); }),
    sut: sirala(a.sut, []).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[1]]); }),
    diger: sirala(a.diger, []).map(function (x) { return gun(x[0][0]).concat([ci[x[0][1]], x[0][2], x[1]]); }),
    suruAlan: SA_SURU_.map(function (x) { return x[0]; }),
    suru: Object.keys(a.suru).sort().map(function (t) { return gun(t).concat(a.suru[t]); }),
    kaynak: 'Drive › SAĞLIK RAPORLARI: Fethiye (Şekersüt), Pangev (Erentepe) ve Aslım veteriner uygulama dosyaları; ' +
      'Şekersüt doğan ve ölen buzağılar; Şekersüt tohumlama bilgisi. Kişi adı, küpe numarası ve plaka içermez.',
    olusturma: bugun
  };
}

// ------------------------------------------------------------------------------------------------ SUNUCU İŞİ
/** Kaynak listesi: sabit kimlikler + SAĞLIK RAPORLARI klasöründe adından bulunan yeni yıl dosyaları. */
function saKaynaklar_() {
  var l = {};
  Object.keys(SA_KAYNAK_).forEach(function (k) { l[k] = SA_KAYNAK_[k]; });
  var bilinen = {};
  Object.keys(l).forEach(function (k) { bilinen[l[k]] = true; });
  function gez(d, derin) {
    var it = d.getFiles();
    while (it.hasNext()) {
      var f = it.next(), id = f.getId(), mt = f.getMimeType();
      if (mt === MimeType.SHORTCUT) { try { id = f.getTargetId(); mt = DriveApp.getFileById(id).getMimeType(); } catch (e) { continue; } }
      if (mt !== MimeType.GOOGLE_SHEETS || bilinen[id]) continue;
      var ad = saBuyuk_(f.getName());
      for (var i = 0; i < SA_AD_KURALI_.length; i++) {
        var m = SA_AD_KURALI_[i][0].exec(ad);
        if (!m) continue;
        var yil = m[1] || m[2];
        if (!yil) break;
        var k = SA_AD_KURALI_[i][1] + yil;
        if (!l[k]) { l[k] = id; bilinen[id] = true; }
        break;
      }
    }
    if (derin > 2) return;
    var di = d.getFolders();
    while (di.hasNext()) gez(di.next(), derin + 1);
  }
  try { gez(DriveApp.getFolderById(SA_KLASOR_), 0); } catch (e) { /* klasör yoksa sabit liste */ }
  // Taşağıl (ESK) ithal ölüm / kesim aylık dosyaları (Kaynaklar.gs › ESK ek kaynaklarıyla aynı arama)
  try {
    eskTablolar_("title contains 'İTHAL ÖLÜM' and trashed = false",
        ['1yCcs1qxL2IpueOvtAAo-DNrDAnt3nPzg', '1XlmipOR_EVEUSFM5iRjLm5MyqUK5rN9u', '0AP3nZiFWLpVHUk9PVA'], /İTHAL ÖLÜM/i).forEach(function (f) {
      var ad = saBuyuk_(f.getName()), y = /(20\d\d)/.exec(ad), ay = SA_AYLAR_.filter(function (x) { return ad.indexOf(x) >= 0; })[0];
      if (!y || !ay) return;
      var k = 'esk_ithal_' + y[1] + '_' + ('0' + (SA_AYLAR_.indexOf(ay) + 1)).slice(-2);
      if (!l[k]) l[k] = f.getId();
    });
  } catch (e) { /* arama yapılamazsa atlanır */ }
  return l;
}

function saKitapOku_(id) {
  return SpreadsheetApp.openById(id).getSheets().map(function (s) {
    var son = s.getLastRow(), gen = s.getLastColumn();
    var rows = son && gen ? s.getRange(1, 1, son, gen).getValues() : [];
    // Boş hücre Python'daki gibi None (null) sayılır.
    return { ad: s.getName(), rows: rows.map(function (r) { return r.map(function (c) { return c === '' ? null : c; }); }) };
  });
}

function saToplam_(j, alan, sutun) { return (j && j[alan] || []).reduce(function (t, r) { return t + (+r[sutun] || 0); }, 0); }

/** Arşivleri yeniler. Kaynaklar arşivlerden yeni değilse atlanır; yeni sonuç öncekinden belirgin düşükse yazılmaz. */
function saglikArsivleri_(elle) {
  var kaynak = saKaynaklar_(), son = 0, eksik = [];
  Object.keys(kaynak).forEach(function (k) {
    try { son = Math.max(son, DriveApp.getFileById(kaynak[k]).getLastUpdated().getTime()); } catch (e) { eksik.push(k); }
  });
  var hId = vetArsivId_(), uId = uygulamalarId_(), hF = null, uF = null;
  try { hF = DriveApp.getFileById(hId); } catch (e) {}
  try { uF = DriveApp.getFileById(uId); } catch (e) {}
  var arsivZamani = Math.min(hF ? hF.getLastUpdated().getTime() : 0, uF ? uF.getLastUpdated().getTime() : 0);
  if (!elle && son && son <= arsivZamani) return 'Kaynaklarda değişiklik yok; arşivler güncel.';
  var kitaplar = {};
  Object.keys(kaynak).forEach(function (k) {
    try { kitaplar[k] = saKitapOku_(kaynak[k]); } catch (e) { if (eksik.indexOf(k) < 0) eksik.push(k); }
  });
  var bugun = saBugun_(), notlar = [];
  var hYeni = saHastalikUret_(kitaplar, bugun), uYeni = saUremeUret_(kitaplar, bugun);
  // Güvenlik: yeni sonuç mevcut arşivden %5'ten fazla düşükse (kaynak silinmiş / okunamamış olabilir) yazılmaz.
  var hEski = null, uEski = null;
  try { hEski = hF ? JSON.parse(hF.getBlob().getDataAsString('UTF-8')) : null; } catch (e) {}
  try { uEski = uF ? JSON.parse(uF.getBlob().getDataAsString('UTF-8')) : null; } catch (e) {}
  var hT = saToplam_(hYeni, 'kayit', 6), hTe = saToplam_(hEski, 'kayit', 6), gT = saToplam_(hYeni, 'gunluk', 7);
  var hYaz = !!hF && hT === gT && (!hTe || hT >= hTe * 0.95);
  if (!hYaz) notlar.push('Hastalık arşivi yazılmadı (' + hT + ' vaka; önceki ' + hTe + (hT !== gT ? '; günlük toplam tutmuyor' : '') + ').');
  var dus = ['dogum', 'tohumlama', 'gebelikMuayene'].filter(function (x) {
    var n = (uYeni[x] || []).length, e = uEski && uEski[x] ? uEski[x].length : 0;
    return e && n < e * 0.95;
  });
  var uYaz = !!uF && !dus.length;
  if (!uYaz) notlar.push('Sürü sağlığı arşivi yazılmadı' + (dus.length ? ' (azalan bölüm: ' + dus.join(', ') + ')' : '') + '.');
  var cache = CacheService.getScriptCache();
  if (hYaz) { hF.setContent(JSON.stringify(hYeni)); try { cache.remove('dosya_hastalik_' + hF.getId() + '_n'); } catch (e) {} }
  if (uYaz) { uF.setContent(JSON.stringify(uYeni)); try { cache.remove('dosya_uygulamalar_' + uF.getId() + '_n'); } catch (e) {} }
  if (eksik.length) notlar.push('Okunamayan kaynak: ' + eksik.join(', ') + '.');
  return 'Hastalık arşivi: ' + hT + ' vaka (önceki ' + hTe + ')' + (hYaz ? ', yazıldı' : '') +
    '. Sürü sağlığı: ' + (uYeni.dogum || []).length + ' doğum, ' + (uYeni.tohumlama || []).length + ' tohumlama satırı' + (uYaz ? ', yazıldı' : '') + '. ' +
    notlar.join(' ');
}
