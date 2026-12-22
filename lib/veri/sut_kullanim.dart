// Satılmayan süt kontrolü: Fethiye (Şekersüt) ve Erentepe (Pan-Gev) şube raporlarının aylık toplamları
// (sunucu: sutKullanimOku_). Satılmayan süt = sağılan − satılan = buzağıya verilen süt + antibiyotikli süt.
//
// KVKK: yalnızca süt miktarları ve süt emen buzağı sayısı; kişi, personel bilgisi yoktur.
import 'ciftlik_rapor.dart';
import 'koordinasyon.dart' show koordinasyonCiftligi;

class SutKullanimAy {
  const SutKullanimAy({
    required this.ciftlik,
    required this.yil,
    required this.ay,
    required this.gun,
    required this.sagilan,
    required this.satilan,
    required this.antibiyotik,
    required this.buzagiSut,
    required this.mama,
    required this.emenBuzagi,
  });

  final String ciftlik;
  final int yil, ay, gun;
  final double sagilan, satilan, antibiyotik, buzagiSut, mama, emenBuzagi;

  double get satilmayan => sagilan - satilan;

  /// Satılmayan sütün buzağıya verilen ve antibiyotikli süt ile açıklanamayan kısmı (litre).
  double get fark => satilmayan - buzagiSut - antibiyotik;
  bool get tutarli => fark.abs() <= 1;
  double? get buzagiBasinaGunluk => emenBuzagi > 0 && gun > 0 && buzagiSut > 0 ? buzagiSut / gun / emenBuzagi : null;
  double get antibiyotikOrani => sagilan == 0 ? 0 : antibiyotik / sagilan * 100;
  int get sira => yil * 12 + ay;

  static List<SutKullanimAy> oku(Object? j) {
    if (j is! List) return const [];
    double d(Object? v) => v is num ? v.toDouble() : 0;
    final l = <SutKullanimAy>[];
    for (final r in j) {
      if (r is! List || r.length < 9) continue;
      final c = koordinasyonCiftligi('${r[0]}');
      final m = RegExp(r'^(\d{4})-(\d{2})').firstMatch('${r[1]}');
      if (c == null || m == null) continue;
      l.add(SutKullanimAy(
        ciftlik: c,
        yil: int.parse(m.group(1)!),
        ay: int.parse(m.group(2)!),
        gun: d(r[2]).toInt(),
        sagilan: d(r[3]),
        satilan: d(r[4]),
        antibiyotik: d(r[5]),
        buzagiSut: d(r[6]),
        mama: d(r[7]),
        emenBuzagi: d(r[8]),
      ));
    }
    l.sort((a, b) => a.sira.compareTo(b.sira));
    return l;
  }
}

/// Çiftliğin ay için süt satış fiyatı (₺/L, muhasebe Çiftlik Raporları: satış tutarı ÷ satış miktarı).
/// O ayın fiyatı yoksa en yakın önceki ayınki kullanılır; ikinci değer kullanılan ayın (yıl, ay) bilgisidir.
(double, int, int)? sutFiyati(List<BirimAy> birim, String ciftlik, int yil, int ay) {
  (double, int, int)? en;
  for (final b in birim) {
    if (!b.urun.startsWith('Süt') || b.tutarsiz || koordinasyonCiftligi(b.urun) != ciftlik) continue;
    final f = b.fiyat;
    if (f == null || f <= 0) continue;
    final s = b.yil * 12 + b.ayNo;
    if (s > yil * 12 + ay) continue;
    if (en == null || s > en.$2 * 12 + en.$3) en = (f, b.yil, b.ayNo);
  }
  return en;
}
