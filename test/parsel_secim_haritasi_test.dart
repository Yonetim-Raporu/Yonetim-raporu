import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/parsel_secim_haritasi.dart';
import 'package:yonetim_raporu/veri/tarla.dart';

void main() {
  testWidgets('Haritada parsele dokununca seçilir; seçilemeyen parsel tepki vermez', (t) async {
    const sol = TarlaParsel(ad: '1. parsel', tip: 'ekili', urunler: [('Buğday', 0)],
        koord: [(32.50, 37.50), (32.51, 37.50), (32.51, 37.51), (32.50, 37.51)]);
    const sag = TarlaParsel(ad: '2. parsel', tip: 'bos', urunler: [],
        koord: [(32.52, 37.50), (32.53, 37.50), (32.53, 37.51), (32.52, 37.51)]);
    final secilen = <String>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 400,
          child: ParselSecimHaritasi(
            parseller: const [sol, sag],
            secilebilir: const {'1. parsel'},
            secili: const {},
            degisti: secilen.add,
          ),
        ),
      ),
    ));
    final kutu = t.getRect(find.byType(CustomPaint).last);
    await t.tapAt(kutu.centerLeft + Offset(kutu.width * 0.2, 0));
    await t.tapAt(kutu.centerRight - Offset(kutu.width * 0.2, 0));
    expect(secilen, ['1. parsel']);
  });
}
