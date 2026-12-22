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

  testWidgets('Irk Rehberi bölümleri açılır', (t) async {
    await t.pumpWidget(const MaterialApp(home: IrkRehberiEkran()));
    expect(find.text('Angus'), findsOneWidget);
    await t.tap(find.text('Besi'));
    await t.pumpAndSettle();
    expect(find.textContaining('1.400 g'), findsOneWidget);
    await t.tap(find.text('Yaş Tayini'));
    await t.pumpAndSettle();
    expect(find.text('2 yaş'), findsOneWidget);
  });
}
