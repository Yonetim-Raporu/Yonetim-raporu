import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/guncelleme_izleme.dart';

void main() {
  final simdi = DateTime(2026, 12, 18, 18, 0);
  int ms(int g, int s, [int d = 0]) => DateTime(2026, 12, g, s, d).millisecondsSinceEpoch;

  test('Her gün güncellenen dosya güncel; saat aralığı ve sıklık', () {
    final i = GuncellemeIzleme.json({
      'kaynaklar': {
        'sube': {'ad': 'Fethiye Şube günlük raporu', 'bolum': 'Hayvancılık', 'g': [for (var g = 1; g <= 18; g++) ms(g, 9, g.isEven ? 0 : 30)]},
        'tmo': {'ad': "TMO'ya satılan buğdaylar", 'bolum': 'Mali', 'g': [ms(1, 10), ms(5, 10)]},
        'eski': {'ad': 'Bütçe dosyası', 'bolum': 'Mali', 'g': [DateTime(2026, 10, 1).millisecondsSinceEpoch]},
      },
    })!;
    final s = i.kaynaklar.firstWhere((k) => k.ad.startsWith('Fethiye'));
    expect(s.siklik(simdi), 'her gün');
    expect(s.olaganSaat(simdi), '09:00–09:30');
    expect(s.durum(simdi, izlenen: i.izlenenGun(simdi)), GuncellemeDurumu.guncel);
    final t = i.kaynaklar.firstWhere((k) => k.ad.startsWith('TMO'));
    expect(t.durum(simdi, izlenen: 20), GuncellemeDurumu.gecikmis); // 4 günde bir, 13 gündür yok
    final e = i.kaynaklar.firstWhere((k) => k.ad.startsWith('Bütçe'));
    expect(e.durum(simdi, izlenen: 20), GuncellemeDurumu.uzunSuredir);
    expect(t.durum(simdi, izlenen: 3), GuncellemeDurumu.izleniyor); // düzen henüz belli değil
  });
}
