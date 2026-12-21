import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor.dart';
import 'package:yonetim_raporu/veri/mali_ozet.dart';

void main() {
  test('Mali özet: konsolide kalemler, çiftlik ve aylık net sonuç dönem yılından', () {
    GelirKalemi g(String c, String k, double v) =>
        GelirKalemi(ciftlik: c, bolum: 'Toplam', kalem: k, y2026: v, y2025Donem: 0, y2025Yil: 0, y2024Yil: 0);
    final r = CiftlikRaporu(
      baslik: 'x', kaynak: 'k', donem: 'Ocak–Şubat 2026',
      gelir: [g('Konsolide (tüm çiftlikler)', 'Net satışlar', 100), g('Şekersüt', 'Net satışlar', 60)],
      aylik: const [
        AylikSonuc('Konsolide (tüm çiftlikler)', 1, 0, 10),
        AylikSonuc('Konsolide (tüm çiftlikler)', 2, 0, -4),
        AylikSonuc('Şekersüt', 1, 0, 7),
        AylikSonuc('Pan-Gev', 1, 0, 9),
        AylikSonuc('Pan-Gev', 1, 0, 99, yil: 2025),
      ],
      birim: const [], tarim: const [], tesvik: const {},
    );
    final m = MaliSonucOzeti.olustur(r);
    expect(m.kalemler, [('Net satışlar', 100.0)]);
    expect(m.ciftlikNet, [('Pan-Gev', 9.0), ('Şekersüt', 7.0)]);
    expect(m.aylikNet, [(1, 10.0), (2, -4.0)]);
    expect(m.toplamNet, 6);
    expect(m.aylar, [1, 2]);
    expect(m.ayCiftlikleri(1).map((x) => x.$1), ['Pan-Gev', 'Şekersüt']);
    expect(m.ayKonsolide(2), (0.0, -4.0));
    expect(m.kumulatifNet(1), 10);
  });
}
