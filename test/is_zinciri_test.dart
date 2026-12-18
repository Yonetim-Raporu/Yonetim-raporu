import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/sistem.dart';

void main() {
  test('Hazır veriden sonra biten kaynak işleri bekleyen sayılır; güncel/atlandı sonuçları ve zincir dışı işler sayılmaz', () {
    Map<String, dynamic> is_(String a, String ad, String zaman, String mesaj, {bool kuyruk = false}) => {
          'anahtar': a,
          'ad': ad,
          'kuyrukta': kuyruk,
          'kayitlar': [
            {'zaman': zaman, 'durum': 'tamam', 'mesaj': mesaj}
          ],
        };
    final z = ZamanliIsler.json({
      'isler': [
        is_('hazir', 'Kaynak eşitleme ve hazır veri', '2026-12-18T17:48:00', 'Tamamlandı.', kuyruk: true),
        is_('envanter', 'Mali Raporlar, Maliyet Takip, Çiftlik Raporları', '2026-12-18T17:53:00', 'Tamamlandı.'),
        is_('rasyon', 'Rasyon ve yem tüketimi', '2026-12-18T17:55:00', 'Güncel.'),
        is_('suru', 'Sürü Envanteri', '2026-12-18T17:30:00', 'Tamamlandı.'),
        is_('ozet', 'Canlı hayvan özet takibi', '2026-12-18T18:02:00', 'Tamamlandı.'),
      ],
    });
    final d = veriBekleyenler(z, DateTime(2026, 12, 18, 17, 48));
    expect(d.bekleyen, ['Mali Raporlar, Maliyet Takip, Çiftlik Raporları']);
    expect(d.sirada, isTrue);
    expect(veriBekleyenler(z, DateTime(2026, 12, 18, 18, 0)).bekleyen, isEmpty);
  });
}
