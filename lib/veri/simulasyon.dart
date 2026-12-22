import 'ciftlik_rapor.dart';
import 'esk_rapor.dart' show EskBirimler;
import 'maliyet_takip.dart';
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

/// Aslım'a kendi besimiz konursa: Aslım'ın sabit gideri (işçilik, amortisman, diğer) hayvan olsa da olmasa da oluşur;
/// her hayvan satıştan yalnızca kendi alış bedelini ve yemini düşer, kalanı sabit gideri karşılar.
/// Kaynak: ÇİFTLİKLER : MALİYET TAKİP (Aslım, tam aylar) ve Geçmiş Yıllar'daki Aslım kesim değerlendirmesi.
class AslimBesiTaban {
  const AslimBesiTaban({required this.donem, required this.sabitAylik, required this.yemAylikBas, this.karkasFiyati});
  final String donem;

  /// Aylık sabit gider (işçilik + amortisman + diğer), tam ayların ortalaması.
  final double sabitAylik;

  /// Hayvan başına aylık yem gideri (dönem yem toplamı ÷ hayvan-ay).
  final double yemAylikBas;

  /// Son Aslım kesim değerlendirmesinden karkas satış fiyatı (₺/kg); bulunamazsa null.
  final double? karkasFiyati;

  static AslimBesiTaban? olustur(MaliyetTakip? mt, List<GecmisVeri> gecmis, {int yil = 2026}) {
    if (mt == null) return null;
    final l = [for (final h in mt.hayvanAylar('Aslım', yil)) if ((h.toplam ?? 0) > 0) h];
    if (l.isEmpty) return null;
    double t(double? Function(MtHayvan) f) => l.fold(0.0, (s, h) => s + (f(h) ?? 0));
    final hayvanAy = t((h) => h.hayvan);
    if (hayvanAy <= 0) return null;
    return AslimBesiTaban(
      donem: '$yil ${_ayAdi(l.first.ay)}–${_ayAdi(l.last.ay)}',
      sabitAylik: (t((h) => h.iscilik) + t((h) => h.amortisman) + t((h) => h.diger)) / l.length,
      yemAylikBas: t((h) => h.yem) / hayvanAy,
      karkasFiyati: aslimKarkasFiyati(gecmis),
    );
  }
}

String _ayAdi(int a) => const ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'][a - 1];

/// En yeni Aslım "Erkek besi net kazanç" kaydından karkas satış fiyatı: satış ÷ (baş × ortalama karkas).
double? aslimKarkasFiyati(List<GecmisVeri> gecmis) {
  double? sayiOku(String? x) => x == null ? null : double.tryParse(x.replaceAll('.', '').replaceAll(',', '.'));
  (int, double)? en;
  for (final g in gecmis) {
    if (g.alan != 'Aslım' || g.konu != 'Kesim' || g.gosterge != 'Erkek besi net kazanç') continue;
    final bas = sayiOku(RegExp(r'^\s*([\d.]+)\s*baş').firstMatch(g.not)?.group(1));
    final karkas = RegExp(r'ort\. karkas\s+([\d]+)[.,](\d+)\s*kg').firstMatch(g.not);
    final satis = sayiOku(RegExp(r'satış\s+([\d.]+)').firstMatch(g.not)?.group(1));
    if (bas == null || karkas == null || satis == null || bas <= 0) continue;
    final kg = double.parse('${karkas.group(1)}.${karkas.group(2)}');
    if (kg <= 0) continue;
    if (en == null || g.yilNo > en.$1) en = (g.yilNo, satis / (bas * kg));
  }
  return en?.$2;
}

/// Aslım'ın son besi grubunun gerçekleşen değerleri (varsayılan; ekranda değiştirilebilir).
/// SAP geçmiş envanter (Aslım, Temmuz 2026): 18.12.2025 girişli 282 baş, ortalama giriş 390 kg, ortalama 271 gün;
/// kesim değerlendirmesi (aslimnormal toplamı): ortalama kesim canlı ağırlığı 635 kg, randıman %59,3.
const aslimGunlukArtis = 0.9, aslimKesimCanliKg = 635.0, aslimRandiman = 0.593;

/// [bas] hayvan, [girisKg] canlı ağırlıkta [alisFiyati] ₺/kg'dan alınıp [kesimKg]'a kadar beslenirse.
({double gun, double alis, double yem, double satis, double katkiBas, double katki, double sabitDonem, double? basabasAlis})
    aslimBesiSonucu(AslimBesiTaban t,
        {required double bas,
        required double girisKg,
        required double alisFiyati,
        required double karkasFiyati,
        double gunlukArtis = aslimGunlukArtis,
        double kesimKg = aslimKesimCanliKg,
        double randiman = aslimRandiman}) {
  final gun = gunlukArtis <= 0 || kesimKg <= girisKg ? 0.0 : (kesimKg - girisKg) / gunlukArtis;
  final ay = gun / _ayGun;
  final alis = girisKg * alisFiyati, yem = t.yemAylikBas * ay, satis = kesimKg * randiman * karkasFiyati;
  final katkiBas = satis - alis - yem;
  return (
    gun: gun,
    alis: alis,
    yem: yem,
    satis: satis,
    katkiBas: katkiBas,
    katki: bas * katkiBas,
    sabitDonem: t.sabitAylik * ay,
    basabasAlis: girisKg <= 0 ? null : (satis - yem) / girisKg,
  );
}
