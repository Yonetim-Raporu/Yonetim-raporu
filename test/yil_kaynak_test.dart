import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/kaynak_envanteri.dart';
import 'package:yonetim_raporu/veri/kaynak_merkezi.dart';

void main() {
  test('Dosya yılı adından, klasöründen ya da son değişiklikten belirlenir', () {
    expect(adYili('TARIM YÖNETİM DOSYASI 2027'), 2027);
    expect(adYili('2025-2026 Ekim Planı'), 2026);
    expect(adYili('Parsel 2066 tapu'), isNull);
    expect(adYili('Puantaj Kasım', 'Çiftlikler/2026'), 2026);
    KmDosya d(String ad, String durum, DateTime g) =>
        KmDosya(id: '1', ad: ad, tur: 'x', klasor: '', durum: durum, guncelleme: g);
    expect(d('Ana tablo', 'kullaniliyor', DateTime(2026, 5)).yil, isNull);
    expect(d('Sayım listesi', 'dahil', DateTime(2026, 5)).yil, 2026);
  });

  test('Seçili yılda görünürlük', () {
    final bugun = DateTime(2026, 12, 14);
    expect(yildaGorunur(null, 2027, bugun: bugun), isTrue);
    expect(yildaGorunur(2026, 2027, bugun: bugun), isFalse);
    expect(yildaGorunur(2027, 2026, bugun: bugun), isTrue); // sezon hazırlığı
    expect(yildaGorunur(2027, 2026, bugun: DateTime(2028, 1, 5)), isFalse);
    expect(yildaGorunur(2025, 2026, bugun: bugun), isFalse);
  });
}
