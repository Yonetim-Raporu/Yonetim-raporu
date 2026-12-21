import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/kritik.dart';
import 'package:yonetim_raporu/veri/model.dart';

void main() {
  test('Satılamayan süt dağılımı şube raporlarından; şube başına kg bölümü esas, yoksa LT', () {
    final g = DateTime(2026, 12, 15);
    final d = [
      DetaySatir(g, 'Fethiye Şube', 'LT', 'antibiyot.sut', 700),
      DetaySatir(g, 'Fethiye Şube', 'LT', 'buzag.ver.mama', 50),
      DetaySatir(g, 'Erentepe Şube', 'kg', 'antibiyot.sut', 100),
      DetaySatir(g, 'Erentepe Şube', 'kg', 'buzag.ver.sut', 175),
      DetaySatir(g, 'Erentepe Şube', 'sut (kg)', 'antibiyotik', 100),
      DetaySatir(DateTime(2026, 12, 25), 'Erentepe Şube', 'kg', 'antibiyot.sut', 999),
    ];
    final l = satilamayanDagilimi(d, DateTime(2026, 12, 14), DateTime(2026, 12, 20));
    expect(l, [
      ('Fethiye', 'Antibiyotikli süt', 700.0),
      ('Erentepe', 'Buzağıya verilen süt', 175.0),
      ('Erentepe', 'Antibiyotikli süt', 100.0),
    ]);
  });
}
