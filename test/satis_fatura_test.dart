import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/dosyalar.dart';
import 'package:yonetim_raporu/veri/satis_fatura.dart';

void main() {
  test('süt satış faturaları özeti okunur, en yeni aylar önce gelir', () {
    UygulamaDosyalari.guncelle({
      'satis_fatura': jsonEncode({
        'aylar': [
          {'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 10, 'litre': 330947, 'fiyat': 31, 'bazFiyat': 29.84, 'farkFiyat': 1.25, 'gun': 31, 'gunSayisi': 31, 'kesin': true},
          {'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 11, 'litre': 298084, 'fiyat': 37, 'bazFiyat': 31, 'farkFiyat': 6, 'gun': 7, 'gunSayisi': 30, 'kesin': false},
          {'ciftlik': 'Pan-Gev', 'yil': 2026, 'ay': 10, 'litre': 97670, 'fiyat': null},
        ],
        'okunamadi': 1,
      }),
    });
    final s = SutSatisFaturalari.yukle()!;
    expect(s.aylar.length, 2);
    final l = s.sonAylar('Şekersüt');
    expect(l.first.ay, 11);
    expect(l.first.fiyat, 37);
    expect(l.first.kesin, false);
    expect(s.sonAylar('Pan-Gev'), isEmpty);
    expect(s.okunamadi, 1);
    UygulamaDosyalari.temizle();
  });

  test('süt dışı ürün satışları ürün bazında, en yeni aylar önce', () {
    UygulamaDosyalari.guncelle({
      'satis_fatura': jsonEncode({
        'aylar': [],
        'urunler': [
          {'urun': 'HURDA', 'yil': 2026, 'ay': 10, 'miktar': 66750, 'tutar': 941175, 'fiyat': 14.1},
          {'urun': 'BUĞDAY', 'yil': 2026, 'ay': 7, 'miktar': 1000, 'tutar': 16000, 'fiyat': 16},
          {'urun': 'BUĞDAY', 'yil': 2026, 'ay': 8, 'miktar': 29660, 'tutar': 496805, 'fiyat': 16.75},
        ],
        'okunamadiUrun': 2,
      }),
    });
    final s = SutSatisFaturalari.yukle()!;
    final u = s.sonUrunAylari();
    expect(u.keys.toList(), ['BUĞDAY', 'HURDA']);
    expect(u['BUĞDAY']!.first.ay, 8);
    expect(u['BUĞDAY']!.first.fiyat, 16.75);
    expect(s.okunamadiUrun, 2);
    UygulamaDosyalari.temizle();
  });
}
