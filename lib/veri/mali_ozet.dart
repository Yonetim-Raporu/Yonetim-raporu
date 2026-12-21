import 'ciftlik_rapor.dart';

/// Mali özet (Tarım › Mali ekranı ve Rapor Gönder › Mali PDF'i): muhasebenin Çiftlik Raporları'ndan dönem başından
/// son kapanan aya kadar gelir tablosu kalemleri, çiftlik bazında ve aylara göre konsolide net sonuç.
class MaliSonucOzeti {
  const MaliSonucOzeti(
      {required this.donem, required this.kaynak, required this.kalemler, required this.ciftlikNet, required this.aylikNet,
      this.yil, this.kayitlar = const []});

  final String donem, kaynak;
  final int? yil;

  /// Dönem yılının aylık çiftlik sonuçları (muhasebe).
  final List<AylikSonuc> kayitlar;

  /// Tüm çiftliklerin gelir tablosu kalemleri (kalem, TL).
  final List<(String, double)> kalemler;

  /// Çiftlik bazında net sonuç, büyükten küçüğe (çiftlik, TL).
  final List<(String, double)> ciftlikNet;

  /// Aylara göre konsolide net sonuç (ay no, TL).
  final List<(int, double)> aylikNet;

  double get toplamNet => aylikNet.fold(0, (t, x) => t + x.$2);

  /// Muhasebede kapanmış aylar (ay no, küçükten büyüğe).
  List<int> get aylar => [for (final x in aylikNet) x.$1];

  /// [ay] ayının çiftlik bazında (çiftlik, brüt kâr, net sonuç), net sonuca göre büyükten küçüğe.
  List<(String, double, double)> ayCiftlikleri(int ay) => [
        for (final x in kayitlar)
          if (x.ayNo == ay && !x.ciftlik.startsWith('Konsolide')) (x.ciftlik, x.brutKar, x.netKar)
      ]..sort((p, q) => q.$3.compareTo(p.$3));

  /// [ay] ayının konsolide (brüt kâr, net sonuç).
  (double, double)? ayKonsolide(int ay) {
    for (final x in kayitlar) {
      if (x.ayNo == ay && x.ciftlik.startsWith('Konsolide')) return (x.brutKar, x.netKar);
    }
    return null;
  }

  /// Ocak'tan [ay] ayına kadar konsolide net sonuç.
  double kumulatifNet(int ay) => aylikNet.where((x) => x.$1 <= ay).fold(0, (t, x) => t + x.$2);

  double? kalem(String ad) {
    for (final k in kalemler) {
      if (k.$1 == ad) return k.$2;
    }
    return null;
  }

  factory MaliSonucOzeti.olustur(CiftlikRaporu r) {
    final yil = int.tryParse(RegExp(r'(\d{4})\s*$').firstMatch(r.donem)?.group(1) ?? '');
    final c = <String, double>{}, a = <int, double>{};
    for (final x in r.aylik) {
      if (yil != null && x.yil != yil) continue;
      if (x.ciftlik.startsWith('Konsolide')) {
        a[x.ayNo] = (a[x.ayNo] ?? 0) + x.netKar;
      } else {
        c[x.ciftlik] = (c[x.ciftlik] ?? 0) + x.netKar;
      }
    }
    return MaliSonucOzeti(
      donem: r.donem,
      kaynak: r.kaynak,
      kalemler: [for (final g in r.gelir) if (g.ciftlik.startsWith('Konsolide')) (g.kalem, g.y2026)],
      ciftlikNet: c.entries.map((e) => (e.key, e.value)).toList()..sort((p, q) => q.$2.compareTo(p.$2)),
      aylikNet: a.entries.map((e) => (e.key, e.value)).toList()..sort((p, q) => p.$1.compareTo(q.$1)),
      yil: yil,
      kayitlar: [for (final x in r.aylik) if (yil == null || x.yil == yil) x],
    );
  }
}
