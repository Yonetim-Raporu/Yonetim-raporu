// SayimTutanagi.gs — aylık canlı hayvan sayım tutanakları (Google Dokümanı, adı "SAYIM TUTANAK …").
// Yalnızca özet tutanaktaki "… canlı hayvan sayımı toplam inek sayısı N adet baş, … Toplam gg.aa.yyyy tarihinde N adet baş
// hayvan …" cümlesi okunur. Grup tutanakları (küpe listeleri) bu cümleyi içermediği için atlanır.
// 16.12.2026: metin Drive dışa aktarımıyla alınır (DocumentApp ek izin istiyor); hatalı belge bir sonraki okumada yeniden denenir.
// KVKK: belge metni saklanmaz; imzalayan personelin adları ve küpe numaraları alınmaz. Yalnızca tarih, çiftlik,
// grup adı ve baş sayıları kaydedilir. Dosyalara hiçbir şey yazılmaz.

var ST_DOSYA_ = 'sayim_tutanagi.json';
var ST_SURUM_ = 1;

/** Ortak Drive'lar dahil "SAYIM TUTANAK" adlı Google Dokümanları: [[id, ad]]. */
function stDosyalar_() {
  var l = [], gorulen = {}, tok = null, n = 0;
  var q = "mimeType = 'application/vnd.google-apps.document' and trashed = false and ";
  do {
    var r, fl, p = { corpora: 'allDrives', includeItemsFromAllDrives: true, supportsAllDrives: true, pageToken: tok };
    try {
      p.q = q + "name contains 'SAYIM TUTANAK'"; p.pageSize = 500; p.fields = 'nextPageToken,files(id,name)';
      r = Drive.Files.list(p);
      if (!r.files) throw new Error('v2');
      fl = r.files.map(function (x) { return [x.id, x.name]; });
    } catch (e) {
      delete p.pageSize; delete p.fields;
      p.q = q + "title contains 'SAYIM TUTANAK'"; p.maxResults = 500;
      r = Drive.Files.list(p);
      fl = (r.items || []).map(function (x) { return [x.id, x.title]; });
    }
    fl.forEach(function (x) { if (!gorulen[x[0]]) { gorulen[x[0]] = true; l.push(x); } });
    tok = r.nextPageToken;
  } while (tok && ++n < 20);
  return l;
}

/** Belgenin düz metni (Drive dışa aktarımı; projede zaten verilmiş Drive izniyle, ek Dokümanlar izni gerekmez). */
function stMetin_(id) {
  var r = UrlFetchApp.fetch('https://www.googleapis.com/drive/v3/files/' + id + '/export?mimeType=text%2Fplain&supportsAllDrives=true',
    { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
  if (r.getResponseCode() !== 200) throw new Error('Belge metni alınamadı (HTTP ' + r.getResponseCode() + ')');
  return r.getContentText('UTF-8');
}

/** Tutanak metninden özet; özet cümlesi yoksa null. */
function stCoz_(metin) {
  var t = String(metin || '').replace(/\s+/g, ' ');
  var m = t.match(/say[ıi]m[ıi]\s+toplam\s+([\s\S]*?)tespit edil/i);
  var top = t.match(/toplam\s+(?:\d{1,2}\.\d{1,2}\.\d{4}\s+tarihinde\s+)?(\d[\d.]*)\s*adet\s*ba[sş]\s*hayvan/i);
  var tar = t.match(/(\d{1,2})\.(\d{1,2})\.(\d{4})/);
  if (!m || !top || !tar) return null;
  var k = kmKucuk_(t), ciftlik = /fethiye/.test(k) ? 'Şekersüt' : /erentepe|pan-?gev/.test(k) ? 'Pan-Gev' : /asl[ıi]m/.test(k) ? 'Aslım' : null;
  if (!ciftlik) return null;
  var gruplar = {}, parca = m[1].split(/adet\s*ba[sş]/i);
  parca.forEach(function (s) {
    var x = s.replace(/^[\s,;.]+/, '').replace(/^ve\s+/i, '').match(/^(.*?)\s*(?:say[ıi]s\S*)?\s*(\d[\d.]*)\s*$/i);
    if (!x || !x[1]) return;
    var ad = kmKucuk_(x[1]).trim();
    if (ad) gruplar[ad] = (gruplar[ad] || 0) + Number(x[2].replace(/\./g, ''));
  });
  var toplam = Number(top[1].replace(/\./g, '')), say = 0;
  Object.keys(gruplar).forEach(function (g) { say += gruplar[g]; });
  return { ciftlik: ciftlik, tarih: tar[3] + '-' + ('0' + tar[2]).slice(-2) + '-' + ('0' + tar[1]).slice(-2),
    toplam: toplam, gruplar: gruplar, grupToplami: say };
}

/** Bütün tutanaklar (değişmeyen belge yeniden açılmaz). Döner: { ciftlik: { 'yyyy-MM': { toplam, gun, <grup>: n } } }. */
function stOzet_() {
  var onb = kmJsonOku_(ST_DOSYA_, null) || {}, eski = onb.surum === ST_SURUM_ ? onb.belgeler || {} : {}, yeni = {};
  stDosyalar_().forEach(function (x) {
    var id = x[0], imza;
    try { imza = String(DriveApp.getFileById(id).getLastUpdated().getTime()); } catch (e) { return; }
    if (eski[id] && eski[id].imza === imza && !eski[id].hata) { yeni[id] = eski[id]; return; }
    var o;
    try { o = stCoz_(stMetin_(id)) || { ozetDegil: true }; }
    catch (e) { o = { hata: String(e && e.message || e).slice(0, 200) }; }
    o.imza = imza; o.ad = x[1];
    yeni[id] = o;
  });
  kmJsonYaz_(ST_DOSYA_, { surum: ST_SURUM_, belgeler: yeni });
  var s = {};
  Object.keys(yeni).forEach(function (id) {
    var o = yeni[id];
    if (!o.ciftlik) return;
    var a = o.tarih.slice(0, 7), c = (s[o.ciftlik] = s[o.ciftlik] || {}), v = c[a];
    if (v && v.gun >= +o.tarih.slice(8)) return;   // aynı ayda birden fazla tutanak: en son tarihli
    var r = { toplam: o.toplam, gun: +o.tarih.slice(8) };
    if (o.grupToplami !== o.toplam) r.grupFarki = o.toplam - o.grupToplami;
    Object.keys(o.gruplar).forEach(function (g) { r[g] = o.gruplar[g]; });
    c[a] = r;
  });
  return s;
}
