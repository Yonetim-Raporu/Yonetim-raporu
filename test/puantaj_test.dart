import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/puantaj.dart';

void main() {
  final g = PuantajGunu.json({
    'satir': 89,
    'tarih': '2026-11-26',
    'durum': 'Çalıştı',
    'tur': 'Saatlik izin (0110), Ücretsiz saatlik izin (0290)',
    'bas': '08:30, 09:30',
    'bit': '09:30, 10:30',
    'eba': 'Açıldı',
  })!;

  test('izinler sırayla saatlerle eşleşir', () {
    expect(g.izinler.length, 2);
    expect(g.izinler[1].tur, 'Ücretsiz saatlik izin (0290)');
    expect((g.izinler[1].bas, g.izinler[1].bit), ('09:30', '10:30'));
    expect(g.ebaBekliyor, isFalse);
  });

  test('izin yoksa saatler ve EBA boş gider', () {
    final a = puantajAlanlari(g, durum: 'Çalıştı', izinler: const [], eba: 'Açıldı', not: '');
    expect((a['izinTuru'], a['bas'], a['bit'], a['eba']), ('', '', '', ''));
    expect(a['tarih'], '2026-11-26');
  });

  test('tam gün izinde EBA korunur; izin varken boş durum Çalıştı olur', () {
    expect(puantajAlanlari(g, durum: 'İzin', izinler: const [], eba: 'İK düzeltecek', not: '')['eba'], 'İK düzeltecek');
    final a = puantajAlanlari(g,
        durum: '', izinler: const [IzinParcasi('Ücretsiz saatlik izin (0290)', '08:30', '10:00')], eba: '', not: 'x');
    expect(a['durum'], 'Çalıştı');
    expect((a['izinTuru'], a['bas'], a['bit']), ('Ücretsiz saatlik izin (0290)', '08:30', '10:00'));
  });

  test('saat listesi dosyadaki ile aynı', () {
    expect(puantajSaatleri.first, '08:00');
    expect(puantajSaatleri.last, '19:00');
    expect(puantajSaatleri.length, 45);
  });
}
