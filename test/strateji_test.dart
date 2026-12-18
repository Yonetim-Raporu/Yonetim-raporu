import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/gelisim.dart';
import 'package:yonetim_raporu/veri/model.dart';
import 'package:yonetim_raporu/veri/strateji.dart';

void main() {
  final bugun = DateTime(2026, 12, 18);
  final v = RaporVerisi(ozet: const [], gunluk: const [], tarim: const [], detay: [
    for (var g = 5; g <= 16; g++) ...[
      DetaySatir(DateTime(2026, 12, g), 'Fethiye Şube', 'LT', 'sagilan sut', 10000),
      DetaySatir(DateTime(2026, 12, g), 'Fethiye Şube', 'LT', 'antibiyot.sut', 850),
      DetaySatir(DateTime(2026, 12, g), 'Erentepe Şube', 'kg', 'sagilan sut', 3000),
      DetaySatir(DateTime(2026, 12, g), 'Erentepe Şube', 'kg', 'antibiyot.sut', 75),
    ],
  ]);

  test('Ölçümler şube raporlarından: günlük süt ve antibiyotikli süt oranı', () {
    final o = durumOlcumleri(v, tutarsiz: 12);
    double d(String a) => o.firstWhere((x) => x.anahtar == a).deger;
    expect(d('sut|Fethiye Şube'), 10000);
    expect(d('antibiyotik|Fethiye Şube'), closeTo(8.5, 1e-9));
    expect(d('antibiyotik|Erentepe Şube'), closeTo(2.5, 1e-9));
    expect(d('tutarsizlik'), 12);
  });

  test('Asistan önerileri: eşik üstü antibiyotikli süt ve tutarsızlık; kabul edilen öneri tekrar çıkmaz', () {
    final o = durumOlcumleri(v, tutarsiz: 12);
    final l = asistanOnerileri(o, const [], bugun);
    expect(l.map((x) => x.kod), ['antibiyotik|Fethiye Şube', 'tutarsizlik']);
    final a = l.first;
    expect(a.gerekce, contains('%8,5'));
    expect(a.etki, contains('16.500')); // (8,5 − 3) % × 10.000 L × 30 gün
    final kabul = GelisimKaydi(tarih: bugun, tur: stratejiHedef, konu: a.baslik, etiket: 'Öneri=${a.kod}; Kaynak=Asistan');
    expect(asistanOnerileri(o, [kabul], bugun).map((x) => x.kod), ['tutarsizlik']);
    // Reddedilen öneri 30 gün sonra yeniden değerlendirilir.
    final red = GelisimKaydi(tarih: DateTime(2026, 11, 1), tur: stratejiOneri, konu: 'x', durum: 'Reddedildi', etiket: 'Öneri=tutarsizlik');
    expect(asistanOnerileri(o, [kabul, red], bugun).map((x) => x.kod), ['tutarsizlik']);
  });

  test('Hedef durumu ve sapma önerisi', () {
    final o = durumOlcumleri(v);
    final h = GelisimKaydi(
        tarih: DateTime(2026, 9, 1), tur: stratejiHedef, konu: 'Fethiye %3', takip: DateTime(2026, 12, 1),
        etiket: 'Alan=Hayvancılık; Gösterge=antibiyotik|Fethiye Şube; Hedef=3; Öneri=antibiyotik|Fethiye Şube');
    final d = hedefDurumu(h, o)!;
    expect((d.gercek.toStringAsFixed(1), d.hedef, d.tuttu), ('8.5', 3.0, false));
    expect(asistanOnerileri(o, [h], bugun).map((x) => x.kod), ['sapma|Fethiye %3']);
  });
}
