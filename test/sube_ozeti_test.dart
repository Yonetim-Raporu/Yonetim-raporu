import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/detay.dart';
import 'package:yonetim_raporu/veri/model.dart';

void main() {
  final g1 = DateTime(2026, 12, 15), g2 = DateTime(2026, 12, 17);
  List<DetaySatir> sube(DateTime t, {required double sagilan}) => [
        DetaySatir(t, 'Fethiye Şube', 'hayvan sayisi', 'toplam hayv.say.', 1840),
        DetaySatir(t, 'Fethiye Şube', 'hayvan sayisi', 'sagılan hay.say.', sagilan),
        DetaySatir(t, 'Fethiye Şube', 'disiler', 'sagilan hayvan sayisi', sagilan),
        DetaySatir(t, 'Fethiye Şube', 'sut (LT)', 'sagilan', 9878),
        DetaySatir(t, 'Fethiye Şube', 'suruden cikanlar', 'ölü dogum', 1),
        DetaySatir(t, 'Fethiye Şube', 'suruden cikanlar', 'toplam', 1),
        DetaySatir(t, 'Fethiye Şube', 'performans gostert', 'calisan pers.says.', 42),
        DetaySatir(t, 'Fethiye Şube', 'performans gostert', 'taşeron (tarım)', 2),
        DetaySatir(t, 'Fethiye Şube', 'disiler', 'bugun dogan buzagi', 2),
        DetaySatir(t, 'Fethiye Şube', '', 'genel toplam', 1840),
        DetaySatir(t, 'ESK-Taşağıl Çiftliği', 'HAYVAN SAYISI', 'İthal Besi Danası', 3843),
        DetaySatir(t, 'ESK-Taşağıl Çiftliği', 'SÜRÜDEN ÇIKANLAR', 'Kesilen İthal Besi Danası', 7),
        DetaySatir(t, 'ESK-Taşağıl Çiftliği', 'SÜRÜDEN ÇIKANLAR', 'Ölen ithal Besi Danası', 4),
        DetaySatir(t, 'ESK-Taşağıl Çiftliği', 'SÜRÜDEN ÇIKANLAR', 'Toplam', 4534),
      ];
  final v = RaporVerisi(
    ozet: [
      OzetSatir(tarih: g1, isletme: 'Fethiye Şube', personel: 40, taseron: 2,
          hayvan: 1045, sagilan: 425, sut: 10030, dogan: 2, yavruAtma: 1),
      OzetSatir(tarih: g1, isletme: 'Fethiye Şube Holstein Besi', hayvan: 796),
      OzetSatir(tarih: g1, isletme: eskBesi, hayvan: 3843, kesilenDana: 7, olenDana: 4),
    ],
    gunluk: const [],
    tarim: const [],
    detay: [...sube(g1, sagilan: 423), ...sube(g2, sagilan: 423)],
  );

  test('Özet yoksa şube raporlarından kurulur', () {
    final oz = gunlukHayvanOzeti(v, g2);
    expect(oz.subeRaporundan, isTrue);
    expect(oz.ozetGunu, isNotNull);
    final f = oz.bul('Fethiye Şube')!;
    expect(f.hayvan, 1840);
    expect(f.sagilan, 423);
    expect(f.sut, 9878);
    expect(f.dogan, 2);
    expect(f.yavruAtma, 1);
    expect(f.personel, 40);
    expect(f.taseron, 2);
    final esk = oz.bul(eskBesi)!;
    expect(esk.hayvan, 3843);
    expect(esk.kesilenDana, 7);
    expect(esk.olenDana, 4);
    expect(oz.toplam.hayvan, 1840); // ESK hariç

    final g = gunlukGostergeler(v, g2, ozet: oz);
    expect(g.toplamHayvan, 1840);
    expect(g.dogan, 2);
    expect(g.personel, isNull); // "Diğer" personel şube raporunda yok
  });

  test('Özet varsa özet kullanılır', () {
    final oz = gunlukHayvanOzeti(v, g1);
    expect(oz.subeRaporundan, isFalse);
    expect(oz.bul('Fethiye Şube')!.hayvan, 1045);
  });

  test('İki kaynak karşılaştırılır; yalnızca farklar listelenir', () {
    final f = ozetSubeFarklari(v, g1)!;
    expect(f.map((x) => '${x.isletme}|${x.gosterge}|${x.ozet}|${x.sube}'), [
      'Fethiye|Toplam hayvan|1841.0|1840.0',
      'Fethiye|Sağılan hayvan|425.0|423.0',
      'Fethiye|Süt üretimi|10030.0|9878.0',
    ]);
  });

  test('Kaynaklardan biri yoksa karşılaştırma yapılmaz', () {
    expect(ozetSubeFarklari(v, g2), isNull);
  });
}
