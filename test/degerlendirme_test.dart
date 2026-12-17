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

  test('rakam içeren başlıklar gösterge türüyle eşleşir; karar kaydı okunur', () {
    Sapma g(String c, int ay, double v) => Sapma(
        ciftlik: c, yil: 2039, ay: ay, baslik: 'Süt maliyeti $v ₺/L', nedenler: const [], gosterge: 'sutMaliyet', deger: v);
    final l = sapmaSiniflandir([g('A', 1, 30), g('A', 2, 31), g('A', 3, 32), g('B', 3, 20)]);
    expect([for (final x in l) x.$2], [SapmaTuru.kalici, SapmaTuru.kalici, SapmaTuru.kalici, SapmaTuru.donemsel]);
    final k = YonetimKarari.liste([
      {'id': 'x', 'ciftlik': 'A', 'gosterge': 'sutMaliyet', 'yil': 2039, 'ay': 3, 'baslik': 'b', 'deger': 32,
       'karar': 'Rasyon gözden geçirilecek', 'kontrol': '2039-05-18'},
      {'id': 'bozuk', 'kontrol': 'yok'},
    ]);
    expect(k.single.deger, 32);
    expect(k.single.kontrol, DateTime(2039, 5, 18));
    expect(k.single.sapmaya(g('A', 3, 32)), isTrue);
    expect(k.single.sapmaya(g('A', 2, 31)), isFalse);
    expect(YonetimKarari.liste(null), isEmpty);
  });
}
