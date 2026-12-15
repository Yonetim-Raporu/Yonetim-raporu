import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/dogrulama.dart';
import 'package:yonetim_raporu/veri/dogrulama.dart';
import 'package:yonetim_raporu/veri/stok_suru.dart';
import 'package:yonetim_raporu/veri/suru_envanteri.dart';

Dogrulama _d(double u, double? m) => Dogrulama(
      olcu: 'Aylık yem tüketimi',
      donem: 'Deneme · Ekim 2030',
      uygulama: u,
      muhasebe: m,
      birim: 'kg',
      kaynak: 'Deneme Raporları (8)',
      kalemler: const [('Yonca', 1000, 1100), ('Saman', 500, null)],
    );

void main() {
  test('doğrulama: tolerans sınırları', () {
    expect(_d(1000, 1000).durum, DogrulamaDurumu.dogrulandi);
    expect(_d(1040, 1000).durum, DogrulamaDurumu.dogrulandi);
    expect(_d(1050, 1000).durum, DogrulamaDurumu.fark);
    expect(_d(860, 1000).durum, DogrulamaDurumu.fark);
    expect(_d(1150, 1000).durum, DogrulamaDurumu.buyukFark);
    expect(_d(1000, null).durum, DogrulamaDurumu.kesinlesmedi);
    expect(_d(1000, 0).durum, DogrulamaDurumu.kesinlesmedi);
    expect(_d(1100, 1000).oran, closeTo(10, 1e-9));
  });

  test('tarım doğrulaması: muhasebe satışı yoksa kesinleşmedi', () {
    expect(tarimDogrulama(urun: 'Şeker pancarı', yil: 2030, teslimKg: 1000, muhasebeKg: 980).durum, DogrulamaDurumu.dogrulandi);
    expect(tarimDogrulama(urun: 'Şeker pancarı', yil: 2030, teslimKg: 1000, muhasebeKg: 0).durum, DogrulamaDurumu.kesinlesmedi);
    expect(tarimDogrulama(urun: 'Şeker pancarı', yil: 2030, teslimKg: 1000, muhasebeKg: null).donem, 'Şeker pancarı · 2030 hasadı');
  });

  test('süt doğrulaması: ay eksikse muhasebeyle karşılaştırılmaz', () {
    final l = sutDogrulama(const [], null, 2030, 2);
    expect(l.length, 2);
    expect(l.every((d) => d.durum == DogrulamaDurumu.kesinlesmedi), isTrue);
    expect(l.first.donem, contains('0/28 gün kayıtlı'));
  });

  test('sürü doğrulaması: SAP dökümü olan son ay', () {
    final ay = List<double?>.filled(12, null)..[8] = 1000..[9] = 1040;
    final s = SuruHareketleri(veri: {'Deneme': {2030: {'TÜM SÜRÜ': ay}}});
    final sap = SuruEnvanteri.json({
      'dokumler': [
        {'ad': 'deneme eylül envanter', 'ciftlik': 'Deneme', 'tarih': '2030-09-30', 'toplam': 1010},
      ],
    });
    final d = suruDogrulama(s, sap, 'Deneme', 2030)!;
    expect(d.uygulama, 1000);
    expect(d.muhasebe, 1010);
    expect(d.karsi, 'SAP');
    expect(d.durum, DogrulamaDurumu.dogrulandi);
    final yok = suruDogrulama(s, null, 'Deneme', 2030)!;
    expect(yok.durum, DogrulamaDurumu.kesinlesmedi);
    expect(yok.donem, contains('Ekim 2030'));
  });

  testWidgets('doğrulama rozeti: durum yazısı ve kalem ayrıntısı', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: DogrulamaRozeti(_d(1150000, 1000000)))));
    expect(find.text('Muhasebe ile büyük fark'), findsOneWidget);
    expect(find.textContaining('muhasebe 1.000,0 ton'), findsOneWidget);
    await t.tap(find.byType(DogrulamaRozeti));
    await t.pumpAndSettle();
    expect(find.text('Yonca'), findsOneWidget);
    expect(find.text('Muhasebe kaynağı: Deneme Raporları (8)'), findsOneWidget);

    await t.pumpWidget(MaterialApp(home: Scaffold(body: DogrulamaRozeti(_d(1000, null)))));
    expect(find.text('Muhasebe kesinleşmedi'), findsOneWidget);

    const sap = Dogrulama(olcu: 'Toplam hayvan', donem: 'Deneme · Eylül 2030', uygulama: 1200, muhasebe: 1000, birim: 'baş', karsi: 'SAP');
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: DogrulamaRozeti(sap))));
    expect(find.text('SAP ile büyük fark'), findsOneWidget);
    expect(find.textContaining('SAP 1.000 baş'), findsOneWidget);
  });
}
