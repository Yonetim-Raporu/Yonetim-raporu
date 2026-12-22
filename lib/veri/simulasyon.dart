import 'ciftlik_rapor.dart';
import 'esk_rapor.dart' show EskBirimler;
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

/// Boş çiftlik senaryosu (Aslım, ESK bakım modeli – Taşağıl'daki sözleşme yapısı). Taşağıl'ın ESK_Bilgi değerleri esas
/// alınır: güncel bakım ücreti (TL/baş/gün), aylık kira ve aylık sabit işletme gideri. Giderin büyük kısmı (işçilik,
/// amortisman) hayvan sayısıyla değişmediği için sabit kabul edilir; Taşağıl başabaş hesabıyla aynı yöntem.
class EskTaban {
  const EskTaban({required this.bakimUcreti, required this.kira, required this.sabitGider});
  final double bakimUcreti, kira, sabitGider;

  static EskTaban? olustur(EskBirimler b) {
    if (b.bakimUcreti == null || b.aylikGider == null) return null;
    return EskTaban(bakimUcreti: b.bakimUcreti!, kira: b.aylikKira ?? 0, sabitGider: b.aylikGider!);
  }

  /// Ayın sıfır sonuç verdiği ortalama baş (ay 30,4 gün).
  double get basabas => (sabitGider - kira) / (bakimUcreti * _ayGun);
}

const _ayGun = 30.4;

/// Aylık (30,4 gün) gelir (bakım + kira), sabit gider ve net sonuç.
(double gelir, double gider, double net) bosCiftlikAylik(EskTaban t, double bas) {
  final gelir = bas * _ayGun * t.bakimUcreti + t.kira;
  return (gelir, t.sabitGider, gelir - t.sabitGider);
}

/// Kendi besimiz (Şekersüt düzeni): kesim değerlendirmesindeki erkek besi net kazancı ve kesilen baş (Geçmiş Yıllar).
class BesiDonemi {
  const BesiDonemi(this.donem, this.net, this.bas, {this.maliyet});
  final String donem;
  final double net, bas;

  /// Kesilen hayvanların toplam maliyeti (hayvan, yem, bakım; kesim değerlendirmesi notundan).
  final double? maliyet;
  double get basBasi => net / bas;
  double? get maliyetBasi => maliyet == null ? null : maliyet! / bas;
}

/// Aslım'a konan [bas] hayvanın bir besi dönemindeki sonucu ve Aslım giderinin ne kadarını karşıladığı.
({double maliyet, double net, double? karsilananAy, double? basBasiGider}) kendiBesiSonucu(
    BesiDonemi d, double bas, double? aslimAylikGider) {
  final net = bas * d.basBasi;
  return (
    maliyet: bas * (d.maliyetBasi ?? 0),
    net: net,
    karsilananAy: aslimAylikGider == null || aslimAylikGider <= 0 ? null : net / aslimAylikGider,
    basBasiGider: aslimAylikGider == null || bas <= 0 ? null : aslimAylikGider * 12 / bas,
  );
}

/// [ciftlik] için "Erkek besi net kazanç" kayıtları (yeniden eskiye). Kesilen baş not alanından okunur.
List<BesiDonemi> besiDonemleri(List<GecmisVeri> gecmis, {String ciftlik = 'Şekersüt'}) {
  final l = <(int, BesiDonemi)>[];
  for (final g in gecmis) {
    if (g.alan != ciftlik || g.konu != 'Kesim' || g.gosterge != 'Erkek besi net kazanç' || g.sayi == null) continue;
    final m = RegExp(r'^\s*([\d.]+)\s*baş').firstMatch(g.not);
    final bas = m == null ? null : double.tryParse(m.group(1)!.replaceAll('.', ''));
    if (bas == null || bas <= 0) continue;
    final mm = RegExp(r'maliyet\s+([\d.]+)').firstMatch(g.not);
    final maliyet = mm == null ? null : double.tryParse(mm.group(1)!.replaceAll('.', ''));
    l.add((g.yilNo, BesiDonemi(g.ay.isEmpty ? g.yil : '${g.yil} ${g.ay}', g.sayi!, bas, maliyet: maliyet)));
  }
  l.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final x in l) x.$2];
}
