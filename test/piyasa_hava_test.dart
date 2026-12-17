import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/piyasa_hava.dart';
import 'package:yonetim_raporu/veri/dosyalar.dart';
import 'package:yonetim_raporu/veri/piyasa_hava.dart';

// Sunucunun (PiyasaHava.gs) ürettiği yapıda örnek veri. Rakamlar deneme amaçlıdır.
Map<String, dynamic> _ornek() => {
      'surum': 1,
      'zaman': '2030-01-10T20:15',
      'hatalar': [],
      'hava': [
        {'tarih': '11.01.2030', 'gun': '2030-01-11', 'bolge': 'Şekersüt', 'enDusuk': -12, 'enYuksek': 1, 'yagis': 0, 'olasilik': 10,
          'ruzgar': 8, 'hamle': 20, 'risk': 'Suluk ve su hatlarında donma riski.', 'kaynak': 'MGM'},
        {'tarih': '11.01.2030', 'gun': '2030-01-11', 'bolge': 'Aslım', 'enDusuk': -6, 'enYuksek': 3, 'yagis': 0, 'olasilik': 5,
          'ruzgar': 6, 'hamle': 15, 'risk': 'Önemli risk yok', 'kaynak': 'MGM'},
        {'tarih': '12.01.2030', 'gun': '2030-01-12', 'bolge': 'Aslım', 'enDusuk': -4, 'enYuksek': 4, 'yagis': 3.5, 'olasilik': 70,
          'ruzgar': 20, 'hamle': 45, 'risk': 'İlaçlama için uygun değil.', 'kaynak': 'MGM'},
        {'tarih': '09.01.2030', 'gun': '2030-01-09', 'bolge': 'Aslım', 'enDusuk': -20, 'enYuksek': 0, 'yagis': 0, 'olasilik': 0,
          'ruzgar': 0, 'hamle': 0, 'risk': 'Geçmiş gün', 'kaynak': 'MGM'},
      ],
      'borsa': [
        {'tarih': '10.01.2030', 'gun': '2030-01-10', 'borsa': 'Konya Ticaret Borsası', 'urun': '1. Grup arpa', 'enAz': 15.8, 'enCok': 16, 'ortalama': 16.5, 'miktar': null},
        {'tarih': '09.01.2030', 'gun': '2030-01-09', 'borsa': 'Konya Ticaret Borsası', 'urun': '1. Grup arpa', 'enAz': 14.9, 'enCok': 15.1, 'ortalama': 15, 'miktar': null},
      ],
      'hayvancilik': [
        {'tarih': '10.01.2030', 'gun': '2030-01-10', 'kalem': 'Çiğ süt tavsiye fiyatı', 'deger': 20, 'birim': 'TL/L', 'kurum': 'Ulusal Süt Konseyi', 'degisim': null, 'kaynak': ''},
        {'tarih': '01.12.2029', 'gun': '2029-12-01', 'kalem': 'Çiğ süt tavsiye fiyatı', 'deger': 16, 'birim': 'TL/L', 'kurum': 'Ulusal Süt Konseyi', 'degisim': null, 'kaynak': ''},
      ],
      'girdi': [],
      'duyurular': [
        {'tarih': '10.01.2030', 'gun': '2030-01-10', 'konu': 'Şap karantinası', 'kurum': 'Konya İl Tarım ve Orman Müdürlüğü', 'ozet': 'Deneme özeti.',
          'sonTarih': '', 'onem': 'Yüksek', 'baglanti': 'https://example.org'},
      ],
    };

void main() {
  setUp(() => UygulamaDosyalari.guncelle({'piyasa_hava': jsonEncode(_ornek())}));
  tearDown(UygulamaDosyalari.temizle);

  test('dosya okunur, bölümler ayrılır', () {
    final v = PiyasaHava.yukle()!;
    expect(v.zaman, '2030-01-10 20:15');
    expect(v.hava.length, 4);
    expect(v.borsa.first.ortalama, 16.5);
    expect(v.girdi, isEmpty);
    expect(v.duyurular.single.onem, 'Yüksek');
  });

  test('risk: "Önemli risk yok" uyarı sayılmaz; rozet yarın riskli konumları sayar', () {
    expect(riskVar('Önemli risk yok'), isFalse);
    expect(riskVar(''), isFalse);
    expect(riskVar('Donma riski'), isTrue);
    expect(havaRiskSayisi(DateTime(2030, 1, 10)), 1);
  });

  test('gruplama en yeni kaydı öne alır; yüzde değişim', () {
    final g = grupla<BorsaFiyati>(PiyasaHava.yukle()!.borsa, (b) => b.urun, (b) => b.gun);
    expect(g.single.$2.first.gun, '2030-01-10');
    expect(yuzdeDegisim(16.5, 15), closeTo(10, 0.001));
    expect(yuzdeDegisim(1, 0), isNull);
  });

  final ekranlar = <String, Widget>{
    'Hava Durumu': HavaDurumuEkran(simdi: DateTime(2030, 1, 10)),
    'Mevzuat ve Duyurular': const DuyurularEkran(),
    'Ürün Piyasası': const UrunPiyasasiEkran(),
    'Hayvancılık Piyasası': const HayvancilikPiyasasiEkran(),
    'Girdi Fiyatları': const GirdiFiyatlariEkran(),
  };
  for (final e in ekranlar.entries) {
    testWidgets('${e.key}: hatasız açılır', (t) async {
      await t.pumpWidget(MaterialApp(home: e.value));
      await t.pumpAndSettle();
      expect(find.text(e.key), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Hava Durumu: geçmiş gün gösterilmez, konumlar sabit sırada', (t) async {
    await t.pumpWidget(MaterialApp(home: HavaDurumuEkran(simdi: DateTime(2030, 1, 10))));
    await t.pumpAndSettle();
    expect(find.text('Geçmiş gün'), findsNothing);
    expect(find.text('Suluk ve su hatlarında donma riski.'), findsOneWidget);
    final aslim = t.getTopLeft(find.text('Aslım')).dy;
    final sekersut = t.getTopLeft(find.text('Şekersüt')).dy;
    expect(aslim < sekersut, isTrue);
  });

  testWidgets('Ürün Piyasası: önceki kayda göre değişim gösterilir', (t) async {
    await t.pumpWidget(const MaterialApp(home: UrunPiyasasiEkran()));
    await t.pumpAndSettle();
    expect(find.text('+10,0%'), findsOneWidget);
  });

  testWidgets('Hayvancılık Piyasası: değişim yoksa önceki değerden hesaplanır', (t) async {
    await t.pumpWidget(const MaterialApp(home: HayvancilikPiyasasiEkran()));
    await t.pumpAndSettle();
    expect(find.text('+25,0%'), findsOneWidget);
  });

  testWidgets('veri yoksa açıklama gösterilir', (t) async {
    UygulamaDosyalari.temizle();
    await t.pumpWidget(const MaterialApp(home: GirdiFiyatlariEkran()));
    await t.pumpAndSettle();
    expect(find.textContaining('henüz hazırlanmadı'), findsOneWidget);
  });
}
