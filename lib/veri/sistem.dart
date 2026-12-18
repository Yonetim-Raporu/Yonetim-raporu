// Sistem Yönetimi: sunucuda zamanlanmış işler ve uygulamanın okuduğu kaynak dosya / klasör ayarları.
// KVKK: yalnızca iş adı, zaman, durum ve dosya/klasör bilgisi; kişisel veri yoktur.

String _s(Object? v) => v == null ? '' : '$v';

class IsKaydi {
  const IsKaydi({required this.zaman, required this.sure, required this.durum, required this.mesaj, required this.elle});
  IsKaydi.json(Map<String, dynamic> j)
      : zaman = DateTime.tryParse(_s(j['zaman'])),
        sure = (j['sure'] as num?)?.toInt() ?? 0,
        durum = _s(j['durum']),
        mesaj = _s(j['mesaj']),
        elle = j['elle'] == true;
  final DateTime? zaman;
  final int sure;
  final String durum, mesaj;
  final bool elle;
  bool get hata => durum == 'hata';
}

class ZamanliIs {
  ZamanliIs.json(Map<String, dynamic> j)
      : anahtar = _s(j['anahtar']),
        ad = _s(j['ad']),
        zaman = _s(j['zaman']),
        aciklama = _s(j['aciklama']),
        acik = j['acik'] == true,
        kuyrukta = j['kuyrukta'] == true,
        kayitlar = [for (final k in (j['kayitlar'] as List? ?? const [])) if (k is Map<String, dynamic>) IsKaydi.json(k)];
  final String anahtar, ad, zaman, aciklama;
  final bool acik, kuyrukta;
  final List<IsKaydi> kayitlar;
  IsKaydi? get son => kayitlar.isEmpty ? null : kayitlar.first;

  /// Açık iş son çalışmasında hata verdiyse ya da beklenen sürede çalışmadıysa uyarı gösterilir.
  bool uyari(DateTime simdi) {
    if (!acik) return false;
    final s = son;
    if (s == null) return false;
    if (s.hata) return true;
    final z = s.zaman;
    return z != null && simdi.difference(z).inHours > 26;
  }
}

class ClaudeIsi {
  ClaudeIsi.json(Map<String, dynamic> j)
      : ad = _s(j['ad']),
        zaman = _s(j['zaman']),
        ne = _s(j['ne']),
        durum = _s(j['durum']);
  final String ad, zaman, ne, durum;
}

class ZamanliIsler {
  ZamanliIsler.json(Map<String, dynamic> j)
      : saat = DateTime.tryParse(_s(j['saat'])) ?? DateTime.now(),
        isler = [for (final x in (j['isler'] as List? ?? const [])) if (x is Map<String, dynamic>) ZamanliIs.json(x)],
        claude = [for (final x in (j['claude'] as List? ?? const [])) if (x is Map<String, dynamic>) ClaudeIsi.json(x)];
  final DateTime saat;
  final List<ZamanliIs> isler;
  final List<ClaudeIsi> claude;
}

/// Hazır veri paketine girmeyen (kaynak verisi üretmeyen) işler; sunucudaki ZI_ZINCIR_DISI_ ile aynı.
const zincirDisiIsler = {'hazir', 'ozet', 'hafta', 'km', 'surum'};
final _degismedi = RegExp(r'güncel|atland|değişmedi|değişiklik yok', caseSensitive: false);

/// Uygulamadaki hazır veri paketinden ([hazirVeri]) sonra başarıyla biten kaynak işleri: bunların sonucu uygulamaya
/// henüz ulaşmamıştır. [sirada]: hazır veri yenilemesi sırada ya da bir iş sırada bekliyor.
({List<String> bekleyen, bool sirada}) veriBekleyenler(ZamanliIsler z, DateTime? hazirVeri) {
  final bekleyen = <String>[];
  for (final i in z.isler) {
    if (zincirDisiIsler.contains(i.anahtar)) continue;
    final t = [
      for (final k in i.kayitlar)
        if (k.durum == 'tamam' && k.zaman != null && !_degismedi.hasMatch(k.mesaj)) k.zaman!
    ];
    if (t.isNotEmpty && hazirVeri != null && t.first.isAfter(hazirVeri)) bekleyen.add(i.ad);
  }
  return (bekleyen: bekleyen, sirada: z.isler.any((i) => i.kuyrukta));
}

class KaynakAyari {
  KaynakAyari.json(Map<String, dynamic> j)
      : anahtar = _s(j['anahtar']),
        ad = _s(j['ad']),
        bolum = _s(j['bolum']),
        tur = _s(j['tur']),
        not = _s(j['not']),
        id = _s(j['id']),
        dosyaAdi = _s(j['dosyaAdi']),
        tarih = _s(j['tarih']),
        degisti = j['degisti'] == true,
        erisim = j['erisim'] == true,
        sorunlar = [for (final s in (j['sorunlar'] as List? ?? const [])) _s(s)];
  final String anahtar, ad, bolum, tur, not, id, dosyaAdi, tarih;
  final bool degisti, erisim;
  final List<String> sorunlar;
  bool get klasor => tur == 'klasor';
  bool get sorunlu => !erisim || sorunlar.isNotEmpty;
  String get turAdi => switch (tur) { 'klasor' => 'Klasör', 'excel' => 'Excel / E-Tablo', _ => 'Google E-Tablo' };
  String get baglanti =>
      klasor ? 'https://drive.google.com/drive/folders/$id' : 'https://drive.google.com/file/d/$id/view';
}

List<KaynakAyari> kaynakAyarlari(Map<String, dynamic> j) =>
    [for (final x in (j['kaynaklar'] as List? ?? const [])) if (x is Map<String, dynamic>) KaynakAyari.json(x)];
