import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/esk_rapor.dart';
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

  test('kendi besimiz: Şekersüt kesim değerlendirmesi, yeniden eskiye', () {
    final l = besiDonemleri(const [
      GecmisVeri(yil: '2025', alan: 'Şekersüt', konu: 'Kesim', gosterge: 'Erkek besi net kazanç', sayi: 6732621,
          not: '441 baş (365 normal. 76 zorunlu). ort. karkas 349.95 kg.'),
      GecmisVeri(yil: '2026', ay: 'Ocak–Ekim', alan: 'Şekersüt', konu: 'Kesim', gosterge: 'Erkek besi net kazanç', sayi: -799996,
          not: '374 baş (40 zorunlu).'),
      GecmisVeri(yil: '2025', alan: 'Aslım', konu: 'Kesim', gosterge: 'Erkek besi net kazanç', sayi: 1, not: '1 baş'),
    ]);
    expect(l.map((d) => d.donem), ['2026 Ocak–Ekim', '2025']);
    expect(l.last.basBasi, closeTo(15266.7, 0.1));
    expect(l.first.basBasi, closeTo(-2139.0, 0.1));
  });

  test('kendi besimiz: 400 baş, maliyet ve Aslım giderine katkı', () {
    final d = besiDonemleri(const [
      GecmisVeri(yil: '2025', alan: 'Şekersüt', konu: 'Kesim', gosterge: 'Erkek besi net kazanç', sayi: 6732621,
          not: '441 baş (365 normal. 76 zorunlu). ort. karkas 349.95 kg. maliyet 53.257.888 TL. baş başı net 15.267 TL'),
    ]).single;
    expect(d.maliyetBasi, closeTo(120766.2, 0.1));
    final s = kendiBesiSonucu(d, 400, 1000000);
    expect(s.net, closeTo(400 * 6732621 / 441, 0.01));
    expect(s.karsilananAy, closeTo(s.net / 1000000, 1e-9));
    expect(s.basBasiGider, 30000);
  });
}
