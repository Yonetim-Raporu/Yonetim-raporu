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

  test('Buzağı başına süt: buzağıya verilen süt / süt emen buzağı (dişi + erkek), gün ortalaması', () {
    final d = [
      for (final g in [DateTime(2026, 12, 14), DateTime(2026, 12, 15)]) ...[
        DetaySatir(g, 'Erentepe Şube', 'disiler', 'sut emen buzagi', 15),
        DetaySatir(g, 'Erentepe Şube', 'erkekler', 'sut emen buzagi', 14),
        DetaySatir(g, 'Erentepe Şube', 'kg', 'buzag.ver.sut', 174),
      ],
    ];
    final l = buzagiBasinaSut(d, DateTime(2026, 12, 14), DateTime(2026, 12, 20));
    expect(l.single.$1, 'Erentepe');
    expect(l.single.$2, 'süt');
    expect(l.single.$5, 29);
    expect(l.single.$6, 6);
  });

  test('Buzağı sayıları: dönemin son rapor günü, dişi ve erkek ayrı', () {
    final d = [
      DetaySatir(DateTime(2026, 12, 14), 'Erentepe Şube', 'disiler', 'sut emen buzagi', 14),
      DetaySatir(DateTime(2026, 12, 20), 'Erentepe Şube', 'disiler', 'sut emen buzagi', 18),
      DetaySatir(DateTime(2026, 12, 20), 'Erentepe Şube', 'erkekler', 'sut emen buzagi', 11),
      DetaySatir(DateTime(2026, 12, 20), 'Erentepe Şube', 'disiler', 'sutten kesilen buzagi', 3),
    ];
    final l = buzagiSayilari(d, DateTime(2026, 12, 14), DateTime(2026, 12, 20));
    expect(l.single, ('Erentepe', DateTime(2026, 12, 20), 18.0, 11.0, 3.0, 0.0));
  });
}
