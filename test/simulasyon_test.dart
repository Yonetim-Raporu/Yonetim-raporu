import 'package:flutter_test/flutter_test.dart';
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

  test('boş çiftlik: Taşağıl birim değerleri, tahmini ay hariç', () {
    final t = EskTaban.olustur(const [
      EskAy(ay: 'Ocak 2030', hayvanGun: 1000, bakim: 100000, gider: 60000),
      EskAy(ay: 'Şubat 2030', hayvanGun: 1000, bakim: 100000, gider: 40000),
      EskAy(ay: 'Mart 2030', hayvanGun: 1000, bakim: 999999, gider: 0, durum: 'tahmini'),
    ])!;
    expect(t.ayAdedi, 2);
    expect(t.bakimBasGun, 100);
    expect(t.giderBasGun, 50);
    final (g, d, n) = bosCiftlikAylik(t, 120);
    expect(g, closeTo(120 * 365 / 12 * 100, 0.01));
    expect(n, closeTo(g - d, 0.01));
    expect(EskTaban.olustur(const []), isNull);
  });
}
