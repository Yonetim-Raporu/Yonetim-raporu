import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/esk_rapor.dart';
import 'package:yonetim_raporu/veri/maliyet_takip.dart';
import 'package:yonetim_raporu/veri/model.dart';
import 'package:yonetim_raporu/veri/simulasyon.dart';

void main() {
  const t = SimTaban(
    donem: 'Ocak–Ekim 2026', ayAdedi: 10, sutL: 1000000, sutTl: 25000000, yemTl: 10000000, net: 5000000,
    ortSagmal: 500, gunSayisi: 304, antibiyotikOrani: 5,
  );

  test('Değişiklik yoksa senaryo gerçekleşen net sonuca eşit', () {
    final s = simule(t);
    expect(s.yeniNet, 5000000);
    expect(s.kalemler.every((k) => k.$2 == 0), isTrue);
  });

  test('Kalem etkileri', () {
    final s = simule(t, fiyatFarki: 1, antibiyotikHedef: 3, yemYuzde: 10, verimFarki: 1);
    final k = {for (final x in s.kalemler) x.$1: x.$2};
    expect(k['Süt satış fiyatı'], 1000000); // 1 ₺/L × 1.000.000 L
    expect(k['Yem maliyeti'], -1000000); // %10 × 10 mn ₺
    // Sağılan = 1.000.000 / 0,95; %2 daha az antibiyotikli süt × 26 ₺/L
    expect(k['Antibiyotikli süt oranı']!.round(), (1000000 / 0.95 * 0.02 * 26).round());
    expect(k['Süt verimi']!.round(), (1 * 500 * 304 * 0.97 * 26).round());
  });

  test('boş çiftlik: Taşağıl sözleşmesi, sabit gider; başabaş', () {
    final t = EskTaban.olustur(const EskBirimler(bakimUcreti: 50, aylikKira: 900000, aylikGider: 5818960))!;
    final (g, d, n) = bosCiftlikAylik(t, 4000);
    expect(g, closeTo(4000 * 30.4 * 50 + 900000, 0.01));
    expect(d, 5818960);
    expect(n, closeTo(1161040, 0.01)); // ESK_Bilgi senaryosu: 4.000 baş/gün
    expect(t.basabas, closeTo(3236.16, 0.01));
    expect(EskTaban.olustur(const EskBirimler()), isNull);
  });

  test('Aslım kendi besi: sabit gider, yem ve karkas fiyatı Maliyet Takip ve kesim değerlendirmesinden', () {
    final mt = MaliyetTakip(
        kaynak: '',
        hayvan: const [
          MtHayvan('Aslım', 2026, 1, 1000000, 1500000, 1500000, 1000000, 5000000, 300),
          MtHayvan('Aslım', 2026, 2, 2000000, 2500000, 1500000, 1000000, 7000000, 100),
          MtHayvan('Aslım', 2026, 3, null, null, null, null, 0, 50), // tutarı olmayan ay hariç
          MtHayvan('Şekersüt', 2026, 1, 9, 9, 9, 9, 36, 9),
        ],
        ortak: const [],
        ekilis: const [],
        sut: const [],
        karkas: const [],
        canli: const [],
        yem: const [],
        yemGenel: const {},
        refHatalari: const [],
        ozetRef: 0,
        toplamPangevKopya: 0,
        tasagilKopya: false,
        sutTabloDisi: const [],
        yemToplamsiz: const []);
    final a = AslimBesiTaban.olustur(mt, const [
      GecmisVeri(yil: '2025', alan: 'Aslım', konu: 'Kesim', gosterge: 'Erkek besi net kazanç', sayi: 1,
          not: '1299 baş. ort. karkas 375.62 kg. maliyet 180.289.980 TL.'),
      GecmisVeri(yil: '2026', ay: 'Ocak–Ekim', alan: 'Aslım', konu: 'Kesim', gosterge: 'Erkek besi net kazanç', sayi: -22884409,
          not: '366 baş (15 zorunlu). ort. karkas 372.07 kg. maliyet 100.815.107 / satış 77.930.698 TL.'),
    ])!;
    expect(a.donem, '2026 Ocak–Şubat');
    expect(a.sabitAylik, 4500000); // (4 mn + 5 mn) / 2 ay
    expect(a.yemAylikBas, 7500); // 3 mn yem / 400 hayvan-ay
    expect(a.karkasFiyati, closeTo(77930698 / (366 * 372.07), 1e-6));
    expect(AslimBesiTaban.olustur(null, const []), isNull);

    final s = aslimBesiSonucu(a, bas: 300, girisKg: 300, alisFiyati: 500, karkasFiyati: 572, gunlukArtis: 0.9);
    expect(s.gun, closeTo(335 / 0.9, 1e-9));
    expect(s.alis, 150000);
    expect(s.yem, closeTo(7500 * s.gun / 30.4, 1e-6));
    expect(s.satis, closeTo(635 * 0.593 * 572, 1e-6));
    expect(s.katki, closeTo(300 * (s.satis - 150000 - s.yem), 1e-6));
    expect(s.sabitDonem, closeTo(4500000 * s.gun / 30.4, 1e-6));
    expect(s.basabasAlis, closeTo((s.satis - s.yem) / 300, 1e-9));
  });
}
