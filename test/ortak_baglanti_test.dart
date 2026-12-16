import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ortak_kaynaklar.dart';
import 'package:yonetim_raporu/veri/satis_fatura.dart';

void main() {
  test('Toprak analizi parsel anahtarı harita adıyla eşleşir', () {
    expect(ToprakAnalizi.parselAnahtari('PARSEL 4'), '4');
    expect(ToprakAnalizi.parselAnahtari('Parsel 4'), '4');
    expect(ToprakAnalizi.parselAnahtari('SOL 1'), 'SOL1');
    expect(ToprakAnalizi.parselAnahtari('Sol-1'), 'SOL1');
    expect(ToprakAnalizi.parselAnahtari('Pivot 4') == ToprakAnalizi.parselAnahtari('Parsel 4'), isFalse);
  });

  test('Ürün faturası yıllık toplamı ürün adını Ürün Takibi adına çevirir', () {
    const sf = SutSatisFaturalari([], urunler: [
      UrunSatisAy(urun: 'BUĞDAY', yil: 2026, ay: 7, miktar: 1000, tutar: 16750, fiyat: 16.75),
      UrunSatisAy(urun: 'BUĞDAY', yil: 2026, ay: 8, miktar: 500, tutar: 8500, fiyat: 17),
      UrunSatisAy(urun: 'BUĞDAY', yil: 2025, ay: 8, miktar: 9, tutar: 9, fiyat: 1),
      UrunSatisAy(urun: 'YONCA', yil: 2026, ay: 5, miktar: 10, tutar: 70, fiyat: 7),
    ]);
    final b = sf.urunYili('Buğday', 2026)!;
    expect(b.miktar, 1500);
    expect(b.tutar, 25250);
    expect(b.ilkAy, 7);
    expect(b.sonAy, 8);
    expect(b.fiyat!.toStringAsFixed(2), '16.83');
    expect(sf.urunYili('Patates', 2026), isNull);
  });
}
