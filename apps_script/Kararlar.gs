// Kararlar.gs — Yönetim Değerlendirmesi: sapmaya bağlı yönetim kararları (18.12.2026 kararı).
// Kayıt: çiftlik, gösterge, sapma dönemi ve değeri, alınan karar, kontrol tarihi. Kişi adı yazılmaz (KVKK);
// yalnızca uygulama veri klasöründeki yonetim_kararlari.json dosyasında tutulur.

var YK_DOSYA_ = 'yonetim_kararlari.json';

function kararYonet_(g) {
  var l = kmJsonOku_(YK_DOSYA_, []);
  if (g.tur === 'kararListe') return { ok: true, kararlar: l };
  if (g.tur === 'kararSil') {
    var kalan = l.filter(function (k) { return k.id !== String(g.id); });
    if (kalan.length === l.length) return { ok: false, hata: 'Karar bulunamadı.' };
    kmJsonYaz_(YK_DOSYA_, kalan);
    return { ok: true, mesaj: 'Karar silindi.', kararlar: kalan };
  }
  if (g.tur === 'kararEkle') {
    var karar = String(g.karar || '').trim(), kontrol = String(g.kontrol || '');
    if (!karar) return { ok: false, hata: 'Karar metni boş olamaz.' };
    if (!/^\d{4}-\d{2}-\d{2}$/.test(kontrol)) return { ok: false, hata: 'Kontrol tarihi geçersiz.' };
    var k = {
      id: Utilities.getUuid(),
      ciftlik: String(g.ciftlik || ''), gosterge: String(g.gosterge || ''),
      yil: Number(g.yil) || 0, ay: Number(g.ay) || 0,
      baslik: String(g.baslik || ''), deger: g.deger === '' || g.deger == null ? null : Number(g.deger),
      karar: karar, kontrol: kontrol,
      tarih: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'yyyy-MM-dd')
    };
    l.push(k);
    kmJsonYaz_(YK_DOSYA_, l);
    return { ok: true, mesaj: 'Karar kaydedildi.', kararlar: l };
  }
  return { ok: false, hata: 'Bilinmeyen karar işlemi.' };
}

// Birleşik Panel tutarsızlık listesi: panel uygulamada hesaplandığından, her hesaplamada liste buraya yazılır
// (panel_tutarsizlik.json). Yalnızca gösterge, çiftlik, dönem, kaynak adı ve sayılar; kişi verisi yoktur (18.12.2026 kararı).
var PT_DOSYA_ = 'panel_tutarsizlik.json';

function panelKaydet_(g) {
  var o;
  try { o = JSON.parse(String(g.liste || '')); } catch (e) { return { ok: false, hata: 'Liste okunamadı.' }; }
  o.kayit = Utilities.formatDate(new Date(), 'Europe/Istanbul', "yyyy-MM-dd'T'HH:mm:ss");
  kmJsonYaz_(PT_DOSYA_, o);
  return { ok: true };
}
