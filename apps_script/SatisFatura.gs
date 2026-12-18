// SatisFatura.gs — Çiftlik satış faturaları (e-fatura PDF) → aylık satış miktarı ve fiyat.
//
// Kaynak: "ÇİFTLİKLER SATIŞ › <yıl> › <ÜRÜN> SATIŞI" klasörleri ve alt klasörleri (alıcı / ay). PDF'ler yazı tanımayla metne çevrilir,
// metin saklanmaz. Faturadan yalnızca fatura no, fatura tarihi, işletme (Fethiye / Erentepe şube), irsaliye (teslim) günleri,
// miktar, birim fiyat ve tutar alınır. KVKK: alıcı unvanı, adresi, vergi / T.C. kimlik numarası okunmaz ve yazılmaz.
//
// Süt faturaları iki türdür:
//  • Teslim faturası: haftalık; irsaliye tarihleri teslim günleridir, fatura bu günlerin ayına yazılır.
//  • Fiyat farkı faturası: ay sonunda; irsaliyesizdir, birim fiyatı düşüktür (ör. 1,25 ₺ / 6,00 ₺), miktarı ayın toplamıdır.
// Aylık fiyat: teslim faturaları ayın her gününü kapsıyorsa (teslim + fark tutarı) / teslim litresi (kesin); kapsamıyorsa
// teslim ortalaması + fark birim fiyatı (tahmini; ör. Kasım 2026: 31,00 + 6,00 = 37,00 ₺/L).
//
// Diğer ürünler (buğday, yonca, patates, hurda …): ürün × fatura ayı → miktar (kg), tutar, ortalama fiyat. Faturada tarla /
// işletme yazmadığı için ürün bazında toplanır. e-irsaliye ve banka dekontu gibi fiyatsız belgeler atlanır.

var SF_YIL_KLASOR_ = '1HUbmo58hdTfMsP8zU130pDcEFmC6W2I2';   // ÇİFTLİKLER SATIŞ › 2026
var SF_KAYIT_ = 'satis_fatura_kayit.json';                    // dosya kimliği → ayrıştırılmış fatura (metin yok)
var SF_SONUC_ = 'satis_fatura.json';                          // uygulamanın okuduğu aylık özet
var SF_PARTI_ = 40;                                           // bir çalışmada en çok okunacak yeni PDF
var SF_SURUM_ = 5;                                            // okuyucu sürümü: hata kaydı ya da süt dışı ürün kaydı eski sürümdense dosya yeniden okunur

/** Zamanlanmış iş: yeni / değişen PDF'leri okur, aylık özeti yazar. Okunacak dosya kalırsa 1 dakika sonra devam eder. */
function sfGuncelle_() {
  ScriptApp.getProjectTriggers().forEach(function (x) { if (x.getHandlerFunction() === 'sfDevam_') ScriptApp.deleteTrigger(x); });
  var kayit = kmJsonOku_(SF_KAYIT_, {}), dosyalar = sfPdfler_(), yeni = 0, hata = 0, kalan = 0, bas = Date.now();
  dosyalar.forEach(function (d) {
    var k = kayit[d.id];
    // Süt dışı ürün kayıtları sürüm 5'te yeniden okunur (nakliye faturası ayıklaması, 18.12.2026).
    if (k && k.g === d.g && (k.hata ? k.s === SF_SURUM_ : !k.u || k.s === SF_SURUM_)) return;
    if (yeni >= SF_PARTI_ || Date.now() - bas > 4 * 60 * 1000) { kalan++; return; }
    yeni++;
    try {
      var t = sfMetin_(d.dosya);
      kayit[d.id] = d.urun === 'SÜT' ? { g: d.g, f: sfAyristir_(t) } : { g: d.g, u: d.urun, s: SF_SURUM_, f: sfAyristirUrun_(t) };
    }
    catch (e) { kayit[d.id] = { g: d.g, s: SF_SURUM_, hata: String(e && e.message || e).slice(0, 200) }; hata++; }
  });
  var mevcut = {};
  dosyalar.forEach(function (d) { mevcut[d.id] = 1; });
  Object.keys(kayit).forEach(function (id) { if (!mevcut[id]) delete kayit[id]; });   // silinen / taşınan dosya
  kmJsonYaz_(SF_KAYIT_, kayit);
  var o = sfOzet_(kayit);
  kmJsonYaz_(SF_SONUC_, o);
  try { var sf = kmVeriDosyasi_(SF_SONUC_); if (sf) CacheService.getScriptCache().remove('dosya_satis_fatura_' + sf.getId() + '_n'); } catch (e) {}
  if (kalan) ScriptApp.newTrigger('sfDevam_').timeBased().after(60 * 1000).create();
  return dosyalar.length + ' satış belgesi; ' + yeni + ' yeni okundu' + (hata ? ', ' + hata + ' okunamadı' : '') +
    (kalan ? ', ' + kalan + ' dosya sonraki çalışmada' : '') + '. Süt: ' + o.aylar.length + ' işletme-ay; diğer ürünler: ' +
    o.urunler.length + ' ürün-ay.';
}
function sfDevam_() { sfGuncelle_(); }

/** <ÜRÜN> SATIŞI klasörlerindeki PDF'ler (bu yıl ve aynı üst klasördeki diğer yıl klasörleri); ürün adı klasör adından. */
function sfPdfler_() {
  var l = [], yillar = [];
  try {
    var kok = DriveApp.getFolderById(SF_YIL_KLASOR_).getParents();
    if (kok.hasNext()) { var it = kok.next().getFolders(); while (it.hasNext()) yillar.push(it.next()); }
  } catch (e) {}
  if (!yillar.length) yillar.push(DriveApp.getFolderById(SF_YIL_KLASOR_));
  yillar.forEach(function (y) {
    if (!/^\d{4}$/.test(y.getName().trim())) return;
    var s = y.getFolders();
    while (s.hasNext()) {
      var k = s.next(), m = /^(.+?)\s+SATI[ŞS]I\s*$/i.exec(k.getName());
      // SÜT SATIŞI klasörü güncel tutulmadığından okunmaz; süt satışı SAP satış raporundan (Mali.gs) alınır (18.12.2026 kararı).
      if (m && !/^S[ÜU]T$/i.test(m[1].trim().normalize('NFC'))) sfGez_(k, l, m[1].trim().normalize('NFC'));
    }
  });
  return l;
}
function sfGez_(k, l, urun) {
  var f = k.getFilesByType(MimeType.PDF);
  while (f.hasNext()) { var x = f.next(); l.push({ id: x.getId(), g: x.getLastUpdated().getTime(), dosya: x, urun: urun }); }
  var a = k.getFolders();
  while (a.hasNext()) sfGez_(a.next(), l, urun);
}

/** PDF → düz metin (geçici Google Dokümanı; iş bitince çöpe). */
function sfMetin_(f) {
  var gecici = null, kl = kmIcerikKlasoru_().getId(), ad = 'satış faturası (metin – geçici)';
  try {
    // Faturalar ortak drive'da: supportsAllDrives olmadan API "File not found" döner.
    try { gecici = Drive.Files.copy({ name: ad, mimeType: MimeType.GOOGLE_DOCS, parents: [kl] }, f.getId(), { ocrLanguage: 'tr', supportsAllDrives: true }); }
    catch (e) {
      gecici = Drive.Files.copy({ title: ad, mimeType: MimeType.GOOGLE_DOCS, parents: [{ id: kl }] }, f.getId(),
        { ocr: true, ocrLanguage: 'tr', convert: true, supportsAllDrives: true, supportsTeamDrives: true });
    }
    var r = UrlFetchApp.fetch('https://www.googleapis.com/drive/v3/files/' + gecici.id + '/export?mimeType=text%2Fplain',
      { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
    if (r.getResponseCode() !== 200) throw new Error('metne çevrilemedi (HTTP ' + r.getResponseCode() + ')');
    return r.getContentText('UTF-8');
  } finally {
    if (gecici) { try { DriveApp.getFileById(gecici.id).setTrashed(true); } catch (e) {} }
  }
}

function sfSayi_(s) { return Number(String(s).replace(/\./g, '').replace(',', '.')); }

/** E-fatura metni → { no, tarih, ciftlik, irsaliye[], miktar, fiyat, tutar, fark, tip }. Alıcı bilgisi alınmaz. */
function sfAyristir_(t) {
  t = String(t).replace(/\u00a0/g, ' ');
  var tm = /Fatura Tarihi:?\s*(\d{1,2})\s*[-.\/]\s*(\d{1,2})\s*[-.\/]\s*(\d{4})/i.exec(t);
  if (!tm) throw new Error('fatura tarihi bulunamadı');
  var tarih = tm[3] + '-' + ('0' + tm[2]).slice(-2) + '-' + ('0' + tm[1]).slice(-2);
  var no = (/Fatura No\s*([A-Z0-9]{10,20})/i.exec(t) || [])[1] || '';
  var ciftlik = /FETH[İI]YE\s*ŞUBE/i.test(t) ? 'Şekersüt' : /ERENTEPE\s*ŞUBE/i.test(t) ? 'Pan-Gev' : '';
  if (!ciftlik) throw new Error('işletme (Fethiye / Erentepe şube) bulunamadı');
  var irs = [], re = /İrsaliye Tarihi\s*(\d{1,2})\s*\.\s*(\d{1,2})\s*\.\s*(\d{4})/gi, m;
  while ((m = re.exec(t))) irs.push(m[3] + '-' + ('0' + m[2]).slice(-2) + '-' + ('0' + m[1]).slice(-2));
  // Kalemler: "<miktar>LT ... <fiyat>TL % ..." (bir faturada birden çok kalem olabilir)
  var kalem = [], rk = /([\d.]+(?:,\d+)?)\s*LT(?![A-Za-z])[\s\S]{0,40}?([\d.]+,\d{2})\s*TL\s*%/gi;
  while ((m = rk.exec(t))) kalem.push([sfSayi_(m[1]), sfSayi_(m[2])]);
  var ara0 = /Ara Toplam\s*(?:TL\s*)?([\d.]+,\d{2})/i.exec(t);
  if (!kalem.length && ara0) {
    // Yazı tanıma sütunları farklı sıraya dizdiyse: litre toplamı ve ara toplam yeterli (fiyat = tutar / litre).
    var rl = /([\d.]+,\d)\s*L\s*T(?![A-Za-z])/gi, lt = 0;
    while ((m = rl.exec(t))) lt += sfSayi_(m[1]);
    if (lt) { var at = sfSayi_(ara0[1]); kalem.push([lt, at / lt]); }
  }
  if (!kalem.length) {
    // Tanı için yalnızca ürün satırı (mal kodu 400669 sonrası) yazılır; alıcı bilgisi içermez.
    var i = t.indexOf('400669');
    throw new Error('miktar / fiyat bulunamadı' + (i >= 0 ? ' [' + t.substr(i, 90).replace(/\s+/g, ' ') + ']' : ''));
  }
  var miktar = 0, tutarK = 0;
  kalem.forEach(function (k) { miktar += k[0]; tutarK += k[0] * k[1]; });
  var ara = /Ara Toplam\s*([\d.]+,\d{2})\s*TL/i.exec(t), tutar = ara ? sfSayi_(ara[1]) : Math.round(tutarK * 100) / 100;
  var iade = /Fatura Tipi\s*[İI]ADE/i.test(t), isaret = iade ? -1 : 1;
  var fiyat = miktar ? tutar / miktar : 0;
  var fark = /fiyat fark/i.test(t) || (!irs.length && fiyat < 15);
  return { no: no, tarih: tarih, ciftlik: ciftlik, irsaliye: irs, miktar: isaret * miktar, fiyat: Math.round(fiyat * 10000) / 10000,
    tutar: isaret * tutar, fark: fark, iade: iade, tutarli: Math.abs(tutarK - tutar) <= Math.max(1, tutar * 0.005) };
}

/** Süt dışı ürün faturası → { no, tarih, miktar (kg), tutar, iade } ya da fiyatsız belge için { atla: true }. Alıcı bilgisi alınmaz. */
function sfAyristirUrun_(t) {
  t = String(t).replace(/\u00a0/g, ' ');
  var tm = /Fatura Tarihi:?\s*(\d{1,2})\s*[-.\/]\s*(\d{1,2})\s*[-.\/]\s*(\d{4})/i.exec(t);
  if (!tm) return { atla: true };   // e-irsaliye, banka dekontu vb.
  // Ürün klasörüne konan nakliye (taşıma) faturası ürün satışı değildir (ör. Ekim 2026 patates: 0,60 ₺/kg nakliye faturası).
  if (/NAKL[İI]YE|NAVLUN|TA[ŞS]IMA\s*(BEDEL|H[İI]ZMET|[ÜU]CRET)/i.test(t)) return { atla: true, nakliye: true };
  var tarih = tm[3] + '-' + ('0' + tm[2]).slice(-2) + '-' + ('0' + tm[1]).slice(-2);
  var no = (/Fatura No\s*([A-Z0-9]{10,20})/i.exec(t) || [])[1] || '';
  var ara = /Ara Toplam\s*(?:TL\s*)?([\d.]+,\d{2})/i.exec(t);
  var miktar = 0, tutarK = 0, m, rk = /([\d.]+(?:,\d+)?)\s*KG(?![A-Za-z])[\s\S]{0,40}?([\d.]+,\d{2})\s*TL\s*%/gi;
  while ((m = rk.exec(t))) { var q = sfSayi_(m[1]); miktar += q; tutarK += q * sfSayi_(m[2]); }
  if (!miktar) throw new Error('miktar / fiyat bulunamadı');
  var tutar = ara ? sfSayi_(ara[1]) : Math.round(tutarK * 100) / 100, isaret = /Fatura Tipi\s*[İI]ADE/i.test(t) ? -1 : 1;
  return { no: no, tarih: tarih, miktar: isaret * miktar, tutar: isaret * tutar };
}

/** Aylık özet: işletme × ay → teslim (litre, tutar, gün), fiyat farkı (litre, tutar), aylık fiyat. */
function sfOzet_(kayit) {
  var gorulen = {}, A = {}, tutarsiz = 0, okunamadi = 0;
  Object.keys(kayit).forEach(function (id) {
    var k = kayit[id];
    if (k.u) return;   // süt dışı ürün: aşağıda
    if (!k.f) { okunamadi++; return; }
    var f = k.f;
    if (f.no && gorulen[f.no]) return;   // aynı fatura iki klasörde
    if (f.no) gorulen[f.no] = 1;
    if (!f.tutarli) tutarsiz++;
    var ay;
    if (!f.fark && f.irsaliye.length) {
      var say = {};
      f.irsaliye.forEach(function (d) { var a = d.slice(0, 7); say[a] = (say[a] || 0) + 1; });
      ay = Object.keys(say).sort(function (a, b) { return say[b] - say[a] || (a < b ? 1 : -1); })[0];
    } else ay = f.tarih.slice(0, 7);
    var key = f.ciftlik + '|' + ay, o = A[key] || (A[key] = { tl: 0, tt: 0, fl: 0, ft: 0, gun: {}, n: 0 });
    o.n++;
    if (f.fark) { o.fl += f.miktar; o.ft += f.tutar; }
    else { o.tl += f.miktar; o.tt += f.tutar; f.irsaliye.forEach(function (d) { if (d.slice(0, 7) === ay) o.gun[d] = 1; }); }
  });
  var aylar = Object.keys(A).sort().map(function (key) {
    var p = key.split('|'), o = A[key], y = p[1].split('-');
    var gunSayisi = new Date(+y[0], +y[1], 0).getDate(), tam = Object.keys(o.gun).length >= gunSayisi;
    var baz = o.tl ? o.tt / o.tl : null, farkB = o.fl ? o.ft / o.fl : 0;
    // Teslim faturaları ayın tamamını kapsıyorsa fiyat = (teslim + fark tutarı) / teslim litresi (kesin);
    // kapsamıyorsa teslim ortalaması + fark birim fiyatı (tahmini; litre fark faturasından).
    var fiyat = baz === null ? null : tam ? (o.tt + o.ft) / o.tl : baz + farkB, litre = tam ? o.tl : Math.max(o.tl, o.fl);
    return { ciftlik: p[0], yil: +y[0], ay: +y[1], litre: Math.round(litre), teslimLitre: Math.round(o.tl), farkLitre: Math.round(o.fl),
      bazFiyat: baz === null ? null : Math.round(baz * 100) / 100, farkFiyat: Math.round(farkB * 100) / 100,
      fiyat: fiyat === null ? null : Math.round(fiyat * 100) / 100, tutar: fiyat === null ? null : Math.round(fiyat * litre),
      gun: Object.keys(o.gun).length, gunSayisi: gunSayisi, kesin: tam, fatura: o.n };
  });
  // Süt dışı ürünler: ürün × fatura ayı (aynı fatura iki klasörde ise bir kez).
  var U = {}, gorU = {}, okunamadiU = 0;
  Object.keys(kayit).forEach(function (id) {
    var k = kayit[id];
    if (!k.u) return;
    if (!k.f) { okunamadiU++; return; }
    if (k.f.atla) return;
    if (k.f.no && gorU[k.f.no]) return;
    if (k.f.no) gorU[k.f.no] = 1;
    var key = k.u + '|' + k.f.tarih.slice(0, 7), o = U[key] || (U[key] = { kg: 0, tl: 0, n: 0 });
    o.kg += k.f.miktar; o.tl += k.f.tutar; o.n++;
  });
  var urunler = Object.keys(U).sort().map(function (key) {
    var p = key.split('|'), o = U[key], y = p[1].split('-');
    return { urun: p[0], yil: +y[0], ay: +y[1], miktar: Math.round(o.kg), tutar: Math.round(o.tl * 100) / 100,
      fiyat: o.kg ? Math.round(o.tl / o.kg * 100) / 100 : null, fatura: o.n };
  });
  return { surum: 2, olusturma: Utilities.formatDate(new Date(), TZ_, "yyyy-MM-dd'T'HH:mm:ss"), urun: 'süt',
    kaynak: 'ÇİFTLİKLER SATIŞ › <ÜRÜN> SATIŞI (e-fatura PDF)', dosya: Object.keys(kayit).length, okunamadi: okunamadi, tutarsiz: tutarsiz,
    aylar: aylar, urunler: urunler, okunamadiUrun: okunamadiU };
}
