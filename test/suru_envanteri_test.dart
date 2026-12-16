// Sentetik veri: gerçek dosya, küpe numarası ya da kişi bilgisi içermez.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/koordinasyon.dart';
import 'package:yonetim_raporu/veri/suru_envanteri.dart';

Map<String, dynamic> _d(String ciftlik, String tarih, Map<String, int> cins, {double deger = 0}) => {
      'ad': 'ornek $tarih env',
      'ciftlik': ciftlik,
      'tarih': tarih,
      'toplam': cins.values.fold(0, (a, b) => a + b),
      'cins': cins,
      'yas': {'0–3 ay': 1},
      'cinsYas': {'İNEK': {'2–4 yaş': 2}},
      'deger': deger,
      'degerCins': {'İNEK': deger},
    };

void main() {
  test('çiftlik sırası, son döküm ve fark', () {
    final v = SuruEnvanteri.json({
      'ok': true,
      'dokumler': [
        _d('Pan-Gev', '2026-01-31', {'İNEK': 10, 'BUZAĞI': 2}),
        _d('Şekersüt', '2026-01-31', {'İNEK': 20}),
        _d('Pan-Gev', '2026-02-28', {'İNEK': 11, 'DÜVE': 3}, deger: 1100),
      ],
      'hatalar': [],
    });
    expect(v.ciftlikler, ['Şekersüt', 'Pan-Gev']);
    expect(v.son('Pan-Gev')!.toplam, 14);
    expect(v.toplamMevcut, 34);
    final f = v.fark('Pan-Gev')!;
    expect(f.toplamFark, 2);
    expect(f.gun, 28);
    expect(f.cinsler.firstWhere((x) => x.$1 == 'BUZAĞI').$4, -2);
    expect(v.son('Pan-Gev')!.ortalamaDeger, closeTo(1100 / 14, 0.01));
    expect(v.fark('Şekersüt'), isNull);
    expect(v.son('Pan-Gev')!.cinsYas['İNEK']!['2–4 yaş'], 2);
  });

  test('geçmiş envanter raporu ve ölüm özeti okunur (sentetik)', () {
    final v = SuruEnvanteri.json({
      'dokumler': [
        {'ad': 'x', 'ciftlik': 'Çiftlik A', 'tarih': '2026-12-04', 'toplam': 10, 'gecmis': true, 'maliyet': {'Damızlık': 6, 'Yavru': 4},
          'aylik': {'2026-10': {'kesim': 2, 'dogum': 3}}},
      ],
      'olum': {'Çiftlik A': {'2026-10': {'n': 3, 'olum': 1, 'kesim': 2, 'yas_t': 60, 'yas_n': 2, 'grup': {'Solunum': 1}}}, 'Çiftlik B': {}},
      'hatalar': [],
    });
    final d = v.son('Çiftlik A')!;
    expect(d.gecmis, isTrue);
    expect(d.maliyet['Damızlık'], 6);
    expect(d.aylik['2026-10']!['dogum'], 3);
    expect(v.olum['Çiftlik A']!['2026-10']!.kesim, 2);
    expect(v.ciftlikler, contains('Çiftlik B'));
    expect(v.son('Çiftlik B'), isNull);
  });

  test('sayım tutanağı: yalnızca ay sonu sayımı hayvan varlığı olur (sentetik)', () {
    final v = SuruEnvanteri.json({
      'dokumler': [],
      'sayim': {
        'Şekersüt': {'2026-11': {'toplam': 100, 'gun': 30, 'inek': 60, 'düve': 40}, '2026-10': {'toplam': 90, 'gun': 15}},
      },
      'hatalar': [],
    });
    expect(v.sayim['Şekersüt']!['2026-11']!['inek'], 60);
    final l = suruOlgulari(v).where((o) => o.bolum == Bolum.sayimTutanagi).toList();
    expect(l.length, 1);
    expect(l.single.gosterge, G.hayvan);
    expect(l.single.deger, 100);
    expect(l.single.ay, 11);
  });

  test('ay sonu varlığı: sonraki tam dökümün geri hesabı geçmiş envanter raporuna tercih edilir (sentetik)', () {
    final v = SuruEnvanteri.json({
      'dokumler': [
        {'ad': 'a', 'ciftlik': 'Şekersüt', 'tarih': '2026-11-30', 'toplam': 1830},
        {'ad': 'b', 'ciftlik': 'Şekersüt', 'tarih': '2026-12-15', 'toplam': 1830, 'aySonu': [{'tarih': '2026-11-30', 'toplam': 1844}, {'tarih': '2026-10-31', 'toplam': 1796, 'nakil': 46}]},
      ],
      'hatalar': [],
    });
    final l = suruOlgulari(v).where((o) => o.gosterge == G.hayvan && o.bolum == Bolum.suruEnvanteri).toList();
    expect(l.length, 2);
    expect(l.firstWhere((o) => o.ay == 11).deger, 1844);
    expect(l.firstWhere((o) => o.ay == 10).deger, 1796);
    expect(l.firstWhere((o) => o.ay == 10).not, contains('nakil'));
  });
}
