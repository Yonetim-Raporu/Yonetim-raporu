// Yönetim Değerlendirmesi: sapmaların kaynağına göre sınıflandırılması ile varsayım kaydı ve karar defteri.
// Sınıflandırma, uygulamanın kendi sapma listesinden yapılır; yeni rakam üretmez.
// KVKK: yalnızca çiftlik/kalem düzeyinde bilgi; kayıtlar yalnızca telefonda tutulur, kişi adı yazılmaz.

import 'dart:convert';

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

/// Kural: aynı çiftlik ve kalemde 3 veya daha fazla ayda tekrarlanan sapma kalıcıdır; aynı ayda aynı kalem
/// iki veya daha fazla çiftlikte görülüyorsa dönemsel / geneldir; diğerleri lokaldir.
List<(Sapma, SapmaTuru)> sapmaSiniflandir(List<Sapma> liste) {
  final aylar = <(String, String), Set<int>>{};
  final ciftlikler = <(String, int, int), Set<String>>{};
  for (final s in liste) {
    if (s.tekSeferlik) continue;
    aylar.putIfAbsent((s.ciftlik, s.baslik), () => {}).add(s.yil * 12 + s.ay);
    ciftlikler.putIfAbsent((s.baslik, s.yil, s.ay), () => {}).add(s.ciftlik);
  }
  return [
    for (final s in liste)
      (
        s,
        s.tekSeferlik
            ? SapmaTuru.tekSeferlik
            : aylar[(s.ciftlik, s.baslik)]!.length >= 3
                ? SapmaTuru.kalici
                : ciftlikler[(s.baslik, s.yil, s.ay)]!.length >= 2
                    ? SapmaTuru.donemsel
                    : SapmaTuru.lokal,
      ),
  ];
}

/// Karar defteri veya varsayım kaydı satırı: alan adı → metin.
class DegerlendirmeKaydi {
  DegerlendirmeKaydi(this.alanlar);
  final Map<String, String> alanlar;

  String operator [](String a) => alanlar[a] ?? '';

  static List<DegerlendirmeKaydi> listeOku(String? metin) {
    if (metin == null || metin.isEmpty) return [];
    try {
      return [
        for (final x in jsonDecode(metin) as List)
          DegerlendirmeKaydi({for (final e in (x as Map).entries) '${e.key}': '${e.value}'}),
      ];
    } catch (_) {
      return [];
    }
  }

  static String listeYaz(List<DegerlendirmeKaydi> l) => jsonEncode([for (final k in l) k.alanlar]);
}
