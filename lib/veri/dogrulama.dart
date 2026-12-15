/// Muhasebe doğrulaması (15.12.2026 kararı): uygulamadaki plan / operasyon rakamı, muhasebenin kesinleşmiş kaydıyla
/// (Çiftlik Raporları) aynı çiftlik (üretim yeri) ve ay için karşılaştırılır. Muhasebe rakamı esas kabul edilir.
/// Fark %5'in altındaysa "doğrulandı", %5–15 "fark var", %15 ve üstü "büyük fark"; muhasebe kaydı yoksa "kesinleşmedi".
library;

import 'ciftlik_rapor_tam.dart';
import 'rasyon.dart';

const dogrulamaTolerans = 5.0;
const dogrulamaBuyukFark = 15.0;

enum DogrulamaDurumu { dogrulandi, fark, buyukFark, kesinlesmedi }

class Dogrulama {
  const Dogrulama({
    required this.olcu,
    required this.donem,
    required this.uygulama,
    required this.birim,
    this.muhasebe,
    this.kaynak = '',
    this.kalemler = const [],
  });

  /// Karşılaştırılan ölçü ("Aylık yem tüketimi").
  final String olcu;
  final String donem;
  final double uygulama;
  final double? muhasebe;
  final String birim;

  /// Muhasebe dosyasının adı (hangi sürümle doğrulandığı görünsün diye).
  final String kaynak;

  /// Ayrıntı: (kalem, uygulama, muhasebe).
  final List<(String, double, double?)> kalemler;

  /// Uygulamanın muhasebeden farkı (%; artı = uygulama fazla).
  double? get oran => muhasebe == null || muhasebe == 0 ? null : (uygulama - muhasebe!) / muhasebe! * 100;

  DogrulamaDurumu get durum {
    final o = oran;
    if (o == null) return DogrulamaDurumu.kesinlesmedi;
    if (o.abs() < dogrulamaTolerans) return DogrulamaDurumu.dogrulandi;
    if (o.abs() < dogrulamaBuyukFark) return DogrulamaDurumu.fark;
    return DogrulamaDurumu.buyukFark;
  }
}

String _kaynak(CiftlikRaporTam? m) => m == null || m.dosya.isEmpty ? '' : m.dosya;

/// Rasyon planı (aylık kg) ↔ muhasebe yem tüketimi (besi-düve + duran varlık, kg).
Dogrulama rasyonDogrulama(RsAy a, CiftlikRaporTam? muh) {
  final g = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
  return Dogrulama(
    olcu: 'Aylık yem tüketimi (rasyon planı)',
    donem: '${a.ciftlik} · ${a.donem}',
    uygulama: a.aylikKg,
    muhasebe: g?.kg,
    birim: 'kg',
    kaynak: _kaynak(muh),
    kalemler: g == null || muh == null
        ? const []
        : [for (final x in hammaddeMutabakati(a, muhasebeYemi(muh, a.ciftlik, a.yil, a.ay))) (x.$1, x.$2, x.$3)],
  );
}

/// Yem tüketim dosyası (sistem tüketimi, yoksa rasyon bloğu; aylık kg) ↔ muhasebe yem tüketimi (kg).
Dogrulama? yemTuketimDogrulama(YtAy a, CiftlikRaporTam? muh) {
  final esas = a.esas;
  if (esas == null) return null;
  final g = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
  final m = muh == null ? const <String, (double, double)>{} : yemTuketimMaliyeti(a, muh).muhasebe;
  final h = esas.hammaddeler;
  final anahtarlar = {...h.keys, ...m.keys}.toList()..sort();
  return Dogrulama(
    olcu: 'Aylık yem tüketimi (${a.sistem != null ? 'sistem tüketimi' : 'rasyon'})',
    donem: '${a.ciftlik} · ${a.donem}',
    uygulama: esas.aylikKg,
    muhasebe: g?.kg,
    birim: 'kg',
    kaynak: _kaynak(muh),
    kalemler: g == null ? const [] : [for (final k in anahtarlar) (h[k]?.$1 ?? k, h[k]?.$2 ?? 0, m[k]?.$1)],
  );
}
