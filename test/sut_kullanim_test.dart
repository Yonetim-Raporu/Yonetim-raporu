import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor.dart';
import 'package:yonetim_raporu/veri/gelir_gider.dart';
import 'package:yonetim_raporu/veri/sut_kullanim.dart';

void main() {
  test('Satılmayan süt: buzağıya verilen + antibiyotikli; çiftlik eşleme ve sıralama', () {
    final l = SutKullanimAy.oku([
      ['Erentepe Şube', '2026-11', 30, 94483, 84538, 5115, 4830, 0, 27.5],
      ['Fethiye Şube', '2026-11', 30, 298623, 272313, 26310, 0, 1798, 88.4],
      ['Erentepe Şube', '2025-01', 31, 106044, 96177, 3585, 6282, 0, 33.5],
      ['Bilinmeyen', '2026-11', 30, 1, 1, 0, 0, 0, 0],
      'bozuk',
    ]);
    expect(l.map((a) => '${a.ciftlik} ${a.yil}-${a.ay}'), ['Pan-Gev 2025-1', 'Pan-Gev 2026-11', 'Şekersüt 2026-11']);
    final e = l[1];
    expect(e.satilmayan, 9945);
    expect(e.fark, 0);
    expect(e.tutarli, isTrue);
    expect(e.buzagiBasinaGunluk, closeTo(4830 / 30 / 27.5, 1e-9));
    final f = l[2];
    expect(f.tutarli, isTrue); // Fethiye: satılmayan = antibiyotikli; mama sütten ayrı
    expect(f.buzagiBasinaGunluk, isNull);
    expect(SutKullanimAy.oku(null), isEmpty);
  });

  test('Süt satış fiyatı: o ay yoksa en yakın önceki ay', () {
    BirimAy b(String u, int y, int a, double m, double t, {bool tutarsiz = false}) => BirimAy(
        urun: u, yil: y, ayNo: a, miktar: m, toplam: 0, bilesen: const {}, satisMiktar: m, satisTl: t, tutarsiz: tutarsiz);
    final birim = [
      b('Süt (Şekersüt)', 2026, 9, 100, 2000),
      b('Süt (Şekersüt)', 2026, 10, 100, 2100),
      b('Süt (Şekersüt)', 2026, 11, 100, 9999, tutarsiz: true),
      b('Süt (Pan-Gev)', 2026, 11, 100, 2200),
      b('Karkas (Şekersüt)', 2026, 11, 100, 50000),
    ];
    expect(sutFiyati(birim, 'Şekersüt', 2026, 10), (21.0, 2026, 10));
    expect(sutFiyati(birim, 'Şekersüt', 2026, 12), (21.0, 2026, 10));
    expect(sutFiyati(birim, 'Pan-Gev', 2026, 11), (22.0, 2026, 11));
    expect(sutFiyati(birim, 'Şekersüt', 2026, 8), isNull);
  });

  test('Özemek: alacak dekontu 28\'inden önceyse önceki aya; normal fiyat Özemek hariç', () {
    final gg = GelirGider.json({
      'surum': 3,
      'gelir': [
        [2026, 9, 'Şekersüt', 'Çiğ süt', 'Özemek', 'L', 18356, 517639.2 + 28451.8, 0, 30],
        [2026, 10, 'Şekersüt', 'Çiğ süt', 'Özemek', 'L', 0, -258819.6 - 14225.9, 0, 2],
        [2026, 10, 'Şekersüt', 'Çiğ süt', 'Özemek', 'L', 24911, 772241, 0, 31],
        [2026, 9, 'Şekersüt', 'Çiğ süt', 'Grup dışı', 'L', 307636, 9152171, 0, 30],
        [2026, 1, 'Şekersüt', 'Çiğ süt', 'Özemek', 'L', 11168, 234528 - 117264, 0, 31],
      ],
    });
    final oz = gg.ozemekAylari();
    expect(oz[('Şekersüt', 2026, 9)]!.$1, 18356);
    expect(oz[('Şekersüt', 2026, 9)]!.$2, closeTo(273045.5, 0.01)); // fatura + fiyat farkı − alacak dekontunun yarısı
    expect(oz[('Şekersüt', 2026, 10)], (24911.0, 772241.0)); // dekontu henüz yok
    expect(oz[('Şekersüt', 2026, 1)]!.$2, 117264);
    final n = gg.normalSutAylari();
    expect(n[('Şekersüt', 2026, 9)], (9152171.0, 307636.0));
    expect(n.containsKey(('Şekersüt', 2026, 10)), isFalse);
  });
}
