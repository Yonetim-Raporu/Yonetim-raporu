import 'ciftlik_rapor.dart';
import 'model.dart';

/// "Ne olur?" simülasyonunun başlangıç noktası: muhasebenin kapanmış dönemi (Ocak–son ay) ve şube raporları.
class SimTaban {
  const SimTaban({
    required this.donem,
    required this.ayAdedi,
    required this.sutL,
    required this.sutTl,
    required this.yemTl,
    required this.net,
    required this.ortSagmal,
    required this.gunSayisi,
    required this.antibiyotikOrani,
    this.sagmalDonemi = '',
  });

  /// Ortalama sağmalın hesaplandığı dönem (ör. "son 28 gün").
  final String sagmalDonemi;

  final String donem;
  final int ayAdedi;

  /// Dönemde satılan süt (L) ve satış tutarı (₺): Süt – Şekersüt + Süt – Pan-Gev (muhasebe).
  final double sutL, sutTl;

  /// Dönemde süt üretiminin yem (hammadde) maliyeti (₺, muhasebe).
  final double yemTl;

  /// Dönem konsolide net sonuç (₺, muhasebe).
  final double net;

  /// Dönemde ortalama sağmal (baş, şube raporları) ve dönemin gün sayısı.
  final double ortSagmal;
  final int gunSayisi;

  /// Son 28 günde antibiyotikli sütün sağılan süte oranı (%, şube raporları).
  final double? antibiyotikOrani;

  double get fiyat => sutL == 0 ? 0 : sutTl / sutL;

  /// [yil] yılı muhasebe ayları ve şube raporlarından taban. Veri yoksa null.
  static SimTaban? olustur({
    required int yil,
    required String donem,
    required List<BirimAy> birim,
    required double net,
    required List<GunlukSatir> gunluk,
    required List<DetaySatir> detay,
  }) {
    final sut = [for (final b in birim) if (b.yil == yil && b.urun.startsWith('Süt') && !b.tutarsiz) b];
    if (sut.isEmpty) return null;
    final ayNolar = {for (final b in sut) b.ayNo};
    final sonAy = ayNolar.reduce((a, b) => a > b ? a : b);
    final bas = DateTime(yil), son = DateTime(yil, sonAy + 1, 0);
    // Ortalama sağmal: dönemin günlük kayıtları; yoksa son 28 günün kayıtları; o da yoksa şube raporları.
    var gl = [for (final g in gunluk) if (!g.tarih.isBefore(bas) && !g.tarih.isAfter(son) && g.sagmal > 0) g];
    var sagmalDonemi = donem;
    double? sagmal = gl.isEmpty ? null : gl.fold<double>(0, (t, g) => t + g.sagmal) / gl.length;
    if (sagmal == null) {
      final tum = [for (final g in gunluk) if (g.sagmal > 0) g]..sort((a, b) => a.tarih.compareTo(b.tarih));
      if (tum.isNotEmpty) {
        final b28 = tum.last.tarih.subtract(const Duration(days: 27));
        gl = [for (final g in tum) if (!g.tarih.isBefore(b28)) g];
        sagmal = gl.fold<double>(0, (t, g) => t + g.sagmal) / gl.length;
        sagmalDonemi = 'son 28 gün';
      }
    }
    if (sagmal == null && detay.isNotEmpty) {
      final gunler = <DateTime, double>{};
      for (final d in detay) {
        if (d.gosterge.trim().toLowerCase() == 'sagilan hayvan sayisi') gunler[d.tarih] = (gunler[d.tarih] ?? 0) + d.deger;
      }
      if (gunler.isNotEmpty) {
        final g = gunler.keys.toList()..sort();
        final son28 = g.where((x) => !x.isBefore(g.last.subtract(const Duration(days: 27)))).toList();
        sagmal = son28.fold<double>(0, (t, x) => t + gunler[x]!) / son28.length;
        sagmalDonemi = 'son 28 gün, şube raporları';
      }
    }
    // Antibiyotik oranı: şube raporlarının son 28 günü.
    double? oran;
    if (detay.isNotEmpty) {
      final sonGun = detay.map((d) => d.tarih).reduce((a, b) => a.isAfter(b) ? a : b);
      final b28 = sonGun.subtract(const Duration(days: 27));
      var ant = 0.0, sag = 0.0;
      for (final d in detay) {
        if (d.tarih.isBefore(b28) || d.tarih.isAfter(sonGun)) continue;
        final g = d.gosterge.trim().toLowerCase(), b = d.bolum.trim().toLowerCase();
        if (b != 'kg' && b != 'lt') continue;
        if (g == 'antibiyot.sut') ant += d.deger;
        if (g == 'sagilan sut') sag += d.deger;
      }
      if (sag > 0) oran = ant / sag * 100;
    }
    return SimTaban(
      donem: donem,
      ayAdedi: ayNolar.length,
      sutL: sut.fold(0.0, (t, b) => t + b.satisMiktar),
      sutTl: sut.fold(0.0, (t, b) => t + b.satisTl),
      yemTl: sut.fold(0.0, (t, b) => t + (b.bilesen['Hammadde (yem)'] ?? 0)),
      net: net,
      ortSagmal: sagmal ?? 0,
      sagmalDonemi: sagmalDonemi,
      gunSayisi: son.difference(bas).inDays + 1,
      antibiyotikOrani: oran,
    );
  }
}

/// Senaryo sonucu: kalem bazında dönem etkisi (₺) ve yeni net sonuç.
class SimSonuc {
  const SimSonuc(this.kalemler, this.yeniNet);
  final List<(String, double)> kalemler;
  final double yeniNet;
}

/// Varsayımlar: fiyat tüm satılan süte uygulanır; antibiyotikli süt azalınca aynı süt satışa gider (ek maliyet yok);
/// verim artışı yem tüketimini değiştirmez; yem değişimi muhasebedeki süt yem maliyetine yüzde olarak uygulanır.
SimSonuc simule(SimTaban t, {double fiyatFarki = 0, double? antibiyotikHedef, double yemYuzde = 0, double verimFarki = 0}) {
  final fiyat = t.fiyat + fiyatFarki;
  final a0 = (t.antibiyotikOrani ?? 0) / 100;
  final a1 = antibiyotikHedef == null ? a0 : antibiyotikHedef / 100;
  final sagilan = a0 < 1 ? t.sutL / (1 - a0) : t.sutL;
  final kalemler = <(String, double)>[
    ('Süt satış fiyatı', fiyatFarki * t.sutL),
    ('Antibiyotikli süt oranı', sagilan * (a0 - a1) * fiyat),
    ('Yem maliyeti', -t.yemTl * yemYuzde / 100),
    ('Süt verimi', verimFarki * t.ortSagmal * t.gunSayisi * (1 - a1) * fiyat),
  ];
  return SimSonuc(kalemler, t.net + kalemler.fold(0.0, (s, k) => s + k.$2));
}

/// Boş çiftlik senaryosu (Aslım, ESK bakım modeli): Taşağıl'da gerçekleşen ESK aylarının birim değerleri.
/// Tahmini ve devam eden aylar dışarıda bırakılır. Kira (tesise özgü sabit tutar) birim değere katılmaz.
class EskTaban {
  const EskTaban({required this.ayAdedi, required this.hayvanGun, required this.bakim, required this.gider});
  final int ayAdedi;
  final double hayvanGun, bakim, gider;

  /// TL / baş / gün.
  double get bakimBasGun => bakim / hayvanGun;
  double get giderBasGun => gider / hayvanGun;

  static EskTaban? olustur(List<EskAy> aylar) {
    final k = [
      for (final a in aylar)
        if ((a.hayvanGun ?? 0) > 0 && (a.bakim ?? 0) > 0 && a.gider != null && !a.tahmini && !a.devamEdiyor) a
    ];
    if (k.isEmpty) return null;
    return EskTaban(
      ayAdedi: k.length,
      hayvanGun: k.fold(0.0, (t, a) => t + a.hayvanGun!),
      bakim: k.fold(0.0, (t, a) => t + a.bakim!),
      gider: k.fold(0.0, (t, a) => t + a.gider!),
    );
  }
}

/// Aylık (365/12 gün) gelir, gider ve net katkı.
(double gelir, double gider, double net) bosCiftlikAylik(EskTaban t, double bas) {
  const gun = 365 / 12;
  final gelir = bas * gun * t.bakimBasGun, gider = bas * gun * t.giderBasGun;
  return (gelir, gider, gelir - gider);
}
