import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/degerlendirme.dart';
import 'package:yonetim_raporu/veri/karne_sapma.dart';

// Yalnızca test için yapay örnek; gerçek şirket verisi içermez.
Sapma _s(String c, int ay, String b, {bool tek = false}) =>
    Sapma(ciftlik: c, yil: 2039, ay: ay, baslik: b, nedenler: const [], tekSeferlik: tek);

void main() {
  test('sapmalar kaynağına göre sınıflandırılır', () {
    final l = sapmaSiniflandir([
      _s('A', 1, 'Süt maliyeti'),
      _s('A', 2, 'Süt maliyeti'),
      _s('A', 3, 'Süt maliyeti'),
      _s('B', 3, 'Yem'),
      _s('C', 3, 'Yem'),
      _s('D', 3, 'Ölüm'),
      _s('D', 2, 'Yıl sonu kaydı', tek: true),
    ]);
    expect([for (final x in l) x.$2], [
      SapmaTuru.kalici,
      SapmaTuru.kalici,
      SapmaTuru.kalici,
      SapmaTuru.donemsel,
      SapmaTuru.donemsel,
      SapmaTuru.lokal,
      SapmaTuru.tekSeferlik,
    ]);
  });

  test('kayıt listesi yazılıp okunur', () {
    final l = [DegerlendirmeKaydi({'konu': 'Kaba yem', 'karar': 'Sınanacak'})];
    final o = DegerlendirmeKaydi.listeOku(DegerlendirmeKaydi.listeYaz(l));
    expect(o.single['konu'], 'Kaba yem');
    expect(o.single['yok'], '');
    expect(DegerlendirmeKaydi.listeOku('bozuk'), isEmpty);
  });
}
