import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/irk_rehberi.dart';
import 'package:yonetim_raporu/veri/irk_rehberi.dart';

void main() {
  test('ESK kaynağındaki 17 ırk', () {
    expect(irklar.length, 17);
    expect(irklar.where((i) => i.grup == IrkGrubu.etci).length, 10);
    expect(irklar.where((i) => i.grup == IrkGrubu.yerli).length, 4);
    expect(irklar.where((i) => i.grup == IrkGrubu.kombine).length, 3);
  });

  test('yaş tayini 1 aydan 5 yaşa', () {
    expect(yasTayini.map((y) => y.$1), containsAll(['3,5 yaş', '4 yaş', '4,5 yaş', '5 yaş']));
  });

  test('mevzuat: her madde açıklamalı ve Resmî Gazete bağlantılı', () {
    for (final m in mevzuatListesi) {
      expect(m.aciklama, isNotEmpty);
      expect(Uri.parse(m.baglanti).host, endsWith('resmigazete.gov.tr'));
    }
  });

  test('göğüs çevresi tablosu', () {
    expect(gogusCevresiAgirlik(65), (35, 35));
    expect(gogusCevresiAgirlik(105), (104, 104));
    expect(gogusCevresiAgirlik(145), (248, 248));
    expect(gogusCevresiAgirlik(146), (249, 268));
    expect(gogusCevresiAgirlik(190), (560, 607));
    expect(gogusCevresiAgirlik(232), (1000, 1080));
    expect(gogusCevresiAgirlik(233), isNull);
    expect(gogusCevresiAgirlik(64), isNull);
  });

  testWidgets('Irk Rehberi bölümleri açılır', (t) async {
    await t.pumpWidget(const MaterialApp(home: IrkRehberiEkran()));
    expect(find.text('Angus'), findsOneWidget);
    await t.tap(find.text('Besi'));
    await t.pumpAndSettle();
    expect(find.textContaining('1.400 g'), findsOneWidget);
    await t.tap(find.text('Yaş ve Kilo'));
    await t.pumpAndSettle();
    expect(find.text('3 yaş'), findsOneWidget);
    await t.enterText(find.byType(TextField), '150');
    await t.pump();
    expect(find.textContaining('normal 272 kg'), findsOneWidget);
    await t.tap(find.text('ESK Fiyatları'));
    await t.pumpAndSettle();
    expect(find.text('605,00'), findsNWidgets(2));
  });
}
