// Yönetim Değerlendirmesi: sapmaların kaynağına göre sınıflandırılması ve sapmaya bağlı kararlar.
// Sınıflandırma, uygulamanın kendi sapma listesinden yapılır; yeni rakam üretmez.
// KVKK: yalnızca çiftlik/kalem düzeyinde bilgi; kararlar sunucuda (yonetim_kararlari.json) tutulur, kişi adı yazılmaz.

import 'karne_sapma.dart';

enum SapmaTuru { kalici, donemsel, lokal, tekSeferlik }

const sapmaTuruAdi = {
  SapmaTuru.kalici: 'Kalıcı eğilim',
  SapmaTuru.donemsel: 'Dönemsel / genel',
  SapmaTuru.lokal: 'Lokal',
  SapmaTuru.tekSeferlik: 'Tek seferlik',
};

const sapmaTuruMudahale = {
  SapmaTuru.kalici: 'Yapısal karar gerekir.',
  SapmaTuru.donemsel: 'Zamanlama ve finansal tampon gerekir.',
  SapmaTuru.lokal: 'Operasyonel müdahale yeterlidir; yapı değişmez.',
  SapmaTuru.tekSeferlik: 'Eğilimi bozmaz; izlenir.',
};

/// Kalem: sapmanın gösterge türü (ör. süt maliyeti); yoksa başlık. Başlık rakam içerdiğinden tek başına
/// aylar arasında eşleşmez (18.12.2026 düzeltmesi).
String _kalem(Sapma s) => s.gosterge.isEmpty ? s.baslik : s.gosterge;

/// Kural: aynı çiftlik ve kalemde 3 veya daha fazla ayda tekrarlanan sapma kalıcıdır; aynı ayda aynı kalem
/// iki veya daha fazla çiftlikte görülüyorsa dönemsel / geneldir; diğerleri lokaldir.
List<(Sapma, SapmaTuru)> sapmaSiniflandir(List<Sapma> liste) {
  final aylar = <(String, String), Set<int>>{};
  final ciftlikler = <(String, int, int), Set<String>>{};
  for (final s in liste) {
    if (s.tekSeferlik) continue;
    aylar.putIfAbsent((s.ciftlik, _kalem(s)), () => {}).add(s.yil * 12 + s.ay);
    ciftlikler.putIfAbsent((_kalem(s), s.yil, s.ay), () => {}).add(s.ciftlik);
  }
  return [
    for (final s in liste)
      (
        s,
        s.tekSeferlik
            ? SapmaTuru.tekSeferlik
            : aylar[(s.ciftlik, _kalem(s))]!.length >= 3
                ? SapmaTuru.kalici
                : ciftlikler[(_kalem(s), s.yil, s.ay)]!.length >= 2
                    ? SapmaTuru.donemsel
                    : SapmaTuru.lokal,
      ),
  ];
}

/// Sapmaya bağlı yönetim kararı: sapmanın çiftliği, göstergesi, dönemi ve değeri ile alınan karar ve kontrol tarihi.
class YonetimKarari {
  const YonetimKarari({
    required this.id,
    required this.ciftlik,
    required this.gosterge,
    required this.yil,
    required this.ay,
    required this.baslik,
    required this.karar,
    required this.kontrol,
    this.deger,
  });
  final String id, ciftlik, gosterge, baslik, karar;
  final int yil, ay;
  final double? deger;
  final DateTime kontrol;

  /// Aynı sapmaya (çiftlik, gösterge, dönem) ait mi?
  bool sapmaya(Sapma s) => s.ciftlik == ciftlik && _kalem(s) == gosterge && s.yil == yil && s.ay == ay;

  static List<YonetimKarari> liste(Object? j) => [
        for (final x in j is List ? j : const [])
          if (x is Map && DateTime.tryParse('${x['kontrol']}') != null)
            YonetimKarari(
              id: '${x['id'] ?? ''}',
              ciftlik: '${x['ciftlik'] ?? ''}',
              gosterge: '${x['gosterge'] ?? ''}',
              yil: x['yil'] is num ? (x['yil'] as num).toInt() : 0,
              ay: x['ay'] is num ? (x['ay'] as num).toInt() : 0,
              baslik: '${x['baslik'] ?? ''}',
              karar: '${x['karar'] ?? ''}',
              kontrol: DateTime.parse('${x['kontrol']}'),
              deger: x['deger'] is num ? (x['deger'] as num).toDouble() : null,
            ),
      ];
}
