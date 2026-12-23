import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/arac_takip.dart';

void main() {
  const m = MesaiAyari(); // hafta içi 08:30–18:00, Cumartesi yok

  group('aylikOzet', () {
    test('işe varış – iş çıkışı arası mesai, akşamdan sabaha özel', () {
      // 21.12.2026 Pazartesi
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 21, 8, 30), km: 1000),
        KmKaydi(zaman: DateTime(2026, 12, 21, 18, 0), km: 1120), // gün içi 120 km
        KmKaydi(zaman: DateTime(2026, 12, 22, 8, 30), km: 1150), // akşam 30 km
      ];
      final o = aylikOzet(km, const [], m)['2026-12']!;
      expect(o.mesaiKm, closeTo(120, 1e-6));
      expect(o.ozelKm, closeTo(30, 1e-6));
      expect(o.ozelOran, closeTo(0.2, 1e-6));
    });

    test('hafta sonu tamamı özel', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 26, 9, 0), km: 2000), // Cumartesi
        KmKaydi(zaman: DateTime(2026, 12, 27, 17, 0), km: 2200), // Pazar
      ];
      final o = aylikOzet(km, const [], m)['2026-12']!;
      expect(o.mesaiKm, 0);
      expect(o.ozelKm, closeTo(200, 1e-6));
    });

    test('Cumartesi mesaisi açıksa o saatler görev sayılır', () {
      const c = MesaiAyari(cumartesi: true, cmtBasla: 9 * 60, cmtBitir: 13 * 60);
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 26, 9, 0), km: 2000),
        KmKaydi(zaman: DateTime(2026, 12, 26, 13, 0), km: 2040),
      ];
      final o = aylikOzet(km, const [], c)['2026-12']!;
      expect(o.mesaiKm, closeTo(40, 1e-6));
      expect(o.ozelKm, closeTo(0, 1e-6));
    });

    test('aralık mesaiyi taşıyorsa süre oranında bölünür', () {
      // 08:30–20:30: 9,5 saat mesai, 2,5 saat özel → 120 km'nin 95'i / 25'i
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 21, 8, 30), km: 0),
        KmKaydi(zaman: DateTime(2026, 12, 21, 20, 30), km: 120),
      ];
      final o = aylikOzet(km, const [], m)['2026-12']!;
      expect(o.mesaiKm, closeTo(95, 1e-6));
      expect(o.ozelKm, closeTo(25, 1e-6));
    });

    test('ay geçişinde km iki aya paylaştırılır; yakıt ve özel yakıt payı', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 31, 18, 0), km: 5000), // Perşembe akşam
        KmKaydi(zaman: DateTime(2027, 1, 1, 6, 0), km: 5120), // 6 saat Aralık, 6 saat Ocak
      ];
      final yakit = [YakitKaydi(tarih: DateTime(2026, 12, 31), litre: 40, tutar: 2000)];
      final o = aylikOzet(km, yakit, m);
      expect(o['2026-12']!.ozelKm, closeTo(60, 1e-6));
      expect(o['2027-01']!.ozelKm, closeTo(60, 1e-6));
      expect(o['2026-12']!.ozelYakitPayi, closeTo(2000, 1e-6));
      expect(o['2026-12']!.tuketim100, closeTo(40 / 60 * 100, 1e-6));
    });

    test('düşen km okuması hesaba katılmaz', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 21, 8, 30), km: 1000),
        KmKaydi(zaman: DateTime(2026, 12, 21, 18, 0), km: 900),
      ];
      expect(aylikOzet(km, const [], m)['2026-12'], isNull);
    });
  });

  group('kmCoz', () {
    test('km yanındaki değer', () => expect(kmCoz('ODO 45320 km\nTRIP 123.4'), 45320));
    test('binlik ayraçlı', () => expect(kmCoz('Toplam 145.320 km'), 145320));
    test('önceki okumadan küçük olmayan aday', () => expect(kmCoz('12:45\n45320\n2026', onceki: 45000), 45320));
    test('okunamaz', () => expect(kmCoz('ECO'), isNull));
  });

  group('fisCoz', () {
    test('tipik akaryakıt fişi', () {
      const fis = 'PETROL OFISI\nTARIH: 22.12.2026 SAAT: 17:45\nMOTORIN 32,45 LT X 61,90\n'
          'KDV *334,82\nTOPLAM *2.008,66\nKREDI KARTI';
      final f = fisCoz(fis);
      expect(f.tarih, DateTime(2026, 12, 22));
      expect(f.litre, closeTo(32.45, 1e-9));
      expect(f.tutar, closeTo(2008.66, 1e-9));
    });
    test('LİTRE yazımı ve ayrı satırda toplam', () {
      const fis = '23/12/2026\nLİTRE: 40,10\nTOPLAM\n*2.500,00';
      final f = fisCoz(fis);
      expect(f.tarih, DateTime(2026, 12, 23));
      expect(f.litre, closeTo(40.10, 1e-9));
      expect(f.tutar, closeTo(2500, 1e-9));
    });
  });

  test('json gidiş dönüş', () {
    final k = KmKaydi(zaman: DateTime(2026, 12, 23, 10, 5), km: 1234);
    expect(KmKaydi.oku(k.json())!.km, 1234);
    final y = YakitKaydi(tarih: DateTime(2026, 12, 23), litre: 30.5, tutar: 1900);
    expect(YakitKaydi.oku(y.json())!.tutar, 1900);
    const a = MesaiAyari(basla: 480, bitir: 1110, cumartesi: true);
    final b = MesaiAyari.oku(a.json());
    expect((b.basla, b.bitir, b.cumartesi), (480, 1110, true));
  });
}
