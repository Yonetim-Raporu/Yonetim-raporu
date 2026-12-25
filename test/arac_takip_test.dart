import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/arac_takip.dart';
import 'package:yonetim_raporu/veri/puantaj.dart';

void main() {
  group('aylikOzet', () {
    test('yol, ilk okumada seçilen türe yazılır', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 21, 8, 30), km: 1000), // görev
        KmKaydi(zaman: DateTime(2026, 12, 21, 18, 0), km: 1120, ozel: true), // gün içi 120 km görev
        KmKaydi(zaman: DateTime(2026, 12, 22, 8, 30), km: 1150), // akşam 30 km özel
      ];
      final o = aylikOzet(km, const [])['2026-12']!;
      expect(o.mesaiKm, closeTo(120, 1e-6));
      expect(o.ozelKm, closeTo(30, 1e-6));
      expect(o.ozelOran, closeTo(0.2, 1e-6));
    });

    test('ay geçişinde km süre oranında iki aya paylaştırılır; yakıt ve özel yakıt payı', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 31, 18, 0), km: 5000, ozel: true),
        KmKaydi(zaman: DateTime(2027, 1, 1, 6, 0), km: 5120), // 6 saat Aralık, 6 saat Ocak
      ];
      final yakit = [YakitKaydi(tarih: DateTime(2026, 12, 31), litre: 40, tutar: 2000)];
      final o = aylikOzet(km, yakit);
      expect(o['2026-12']!.ozelKm, closeTo(60, 1e-6));
      expect(o['2027-01']!.ozelKm, closeTo(60, 1e-6));
      // km'si girilmemiş alım: ayın özel oranıyla (Aralık'ta yol tamamen özel)
      expect(o['2026-12']!.ozelYakitPayi, closeTo(2000, 1e-6));
      expect(o['2026-12']!.tuketim100, isNull);
    });

    test('düşen km okuması hesaba katılmaz', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 21, 8, 30), km: 1000),
        KmKaydi(zaman: DateTime(2026, 12, 21, 18, 0), km: 900),
      ];
      expect(aylikOzet(km, const [])['2026-12'], isNull);
    });
  });

  group('yakit dönemleri (depo dolu – depo dolu)', () {
    final km = [
      KmKaydi(zaman: DateTime(2026, 12, 1, 8, 0), km: 10000), // görev
      KmKaydi(zaman: DateTime(2026, 12, 5, 18, 0), km: 10300, ozel: true), // 300 km görev
      KmKaydi(zaman: DateTime(2026, 12, 8, 8, 0), km: 10400), // 100 km özel
    ];
    final yakit = [
      YakitKaydi(tarih: DateTime(2026, 12, 1, 7, 50), litre: 45, tutar: 3900, km: 10000), // ilk dolum: dönem başlangıcı
      YakitKaydi(tarih: DateTime(2026, 12, 6, 12, 0), litre: 10, tutar: 870, km: 10350, dolu: false), // kısmi
      YakitKaydi(tarih: DateTime(2026, 12, 10, 9, 0), litre: 22, tutar: 1914, km: 10500), // dolu: dönemi kapatır
    ];

    test('tüketim ve görev / özel ayrımı', () {
      final d = yakitAraliklari(km, yakit);
      expect(d.length, 1);
      final x = d.single;
      expect(x.km, 500);
      expect(x.litre, 32); // kısmi + kapanış
      expect(x.tuketim100, closeTo(6.4, 1e-9));
      expect(x.gorevKm, closeTo(300 + 100, 1e-9)); // 10400 sonrası tekrar görev
      expect(x.ozelKm, closeTo(100, 1e-9));
      expect(x.kmMaliyet, closeTo(2784 / 500, 1e-9));
    });

    test('aylık özet: dönem tüketimi ve dönemin özel oranıyla özel payı', () {
      final o = aylikOzet(km, yakit)['2026-12']!;
      expect(o.tuketim100, closeTo(6.4, 1e-9));
      expect(o.yakitTutar, closeTo(3900 + 870 + 1914, 1e-9));
      // dönem içindeki iki alım %20 özel; ilk dolum hiçbir dönemde değil → ayın özel oranı (100/500)
      expect(o.ozelYakitPayi, closeTo((870 + 1914) * 0.2 + 3900 * 0.2, 1e-6));
    });

    test('json: km ve depo bilgisi', () {
      final y = YakitKaydi.oku(yakit[1].json())!;
      expect((y.km, y.dolu), (10350, false));
      expect(YakitKaydi.oku({'t': '2026-12-24T09:00:00', 'l': 39.63, 'tl': 3436})!.km, isNull);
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
      expect(f.tarih, DateTime(2026, 12, 22, 17, 45));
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
    final k = KmKaydi(zaman: DateTime(2026, 12, 23, 10, 5), km: 1234, ozel: true);
    final k2 = KmKaydi.oku(k.json())!;
    expect((k2.km, k2.ozel), (1234, true));
    expect(KmKaydi.oku({'z': '2026-12-23T10:05:00', 'km': 5})!.ozel, isFalse);
    final y = YakitKaydi(tarih: DateTime(2026, 12, 23), litre: 30.5, tutar: 1900);
    expect(YakitKaydi.oku(y.json())!.tutar, 1900);
  });

  group('Trafik cezası', () {
    test('indirim süresi tebliğden itibaren bir ay, ay sonu taşmaz', () {
      final c = CezaKaydi(tarih: DateTime(2026, 1, 31), teblig: DateTime(2026, 1, 31), tur: 'Park', tutar: 1000);
      expect(c.indirimSon, DateTime(2026, 2, 28));
      expect(c.indirimli, 750);
      expect(c.kalanGun(DateTime(2026, 2, 27)), 1);
      expect(c.odenecek(DateTime(2026, 2, 28)), 750);
      expect(c.odenecek(DateTime(2026, 3, 1)), 1000);
    });
    test('süresinde ödenen ceza indirimli sayılır', () {
      final c = CezaKaydi(
          tarih: DateTime(2026, 12, 1), teblig: DateTime(2026, 12, 5), tur: 'Hız', tutar: 4000, odeme: DateTime(2026, 12, 20));
      expect(c.odenecek(DateTime(2027, 6, 1)), 3000);
    });
    test('json gidiş-dönüş', () {
      final c = CezaKaydi(
          tarih: DateTime(2026, 12, 1), teblig: DateTime(2026, 12, 3), tur: 'Kırmızı ışık', tutar: 5000, ozel: true);
      final o = CezaKaydi.oku(c.json())!;
      expect([o.tur, o.tutar, o.ozel, o.odendi, o.teblig], ['Kırmızı ışık', 5000.0, true, false, DateTime(2026, 12, 3)]);
    });
    test('karar tutanağı biçimi: tire ile tarih, ayraçsız tutar, madde', () {
      final r = cezaCoz('TRAFİK İDARİ PARA CEZASI KARAR TUTANAĞI\nSıra No\n11686341\nTarihi (Date) Saati (Time)\n'
          'Karayolları Trf.Kan. Maddesi 51/2-A-1\n20-11-2026 08:17 Ceza Tutarı(TL)(Amount of fine) 2000 0 0\n'
          'Toplam Ceza Tutarı (Total sum of fine)\n2000\nTespit Edilen Hız (Detected speed)\n76km');
      expect([r.tarih, r.tutar, r.tur], [DateTime(2026, 11, 20), 2000.0, 'Hız']);
      final d = cezaCoz('Karayolları Trf.Kan. Maddesi 53/1-B\n28-11-2026 08:50 Ceza Tutarı(TL) 1246 0 0\n'
          'Toplam Ceza Tutarı\n1246\nTespit Edilen Hız (Detected speed)');
      expect([d.tarih, d.tutar, d.tur], [DateTime(2026, 11, 28), 1246.0, 'Diğer']);
    });
    test('tutanak metninden tarih, tutar ve tür', () {
      final r = cezaCoz('TRAFİK İDARİ PARA CEZASI KARAR TUTANAĞI\nTARİH: 14.11.2026 SAAT 09:42\n'
          'KTK 51/2-A HIZ SINIRI\nCEZA TUTARI: 2.169,00 TL\nİNDİRİMLİ TUTAR: 1.626,75 TL');
      expect(r.tarih, DateTime(2026, 11, 14));
      expect(r.tutar, 2169);
      expect(r.tur, 'Hız');
    });
  });

  group('Bordro karşılaştırması', () {
    test('kesintiden litre, km ve kalan görev km', () {
      final o = AracAyOzeti()
        ..mesaiKm = 800
        ..ozelKm = 200
        ..litre = 100
        ..yakitTutar = 5000
        ..ozelYakitPayi = 1000;
      final k = BordroKiyas(o, const BordroKesinti(ay: '2026-11', yakit: 1500, ceza: 1500),
          tuketim100: 6, cezaKayitli: 1500);
      expect(k.ozelLitre, closeTo(30, 1e-9));
      expect(k.ozelKm, closeTo(500, 1e-9));
      expect(k.gorevKm, closeTo(500, 1e-9));
      expect(k.kayitVar, isTrue);
      expect(k.yakitFark, 500);
      expect(k.cezaFark, 0);
    });
    test('birim fiyat girilince özel km kesintiden, beklenen kesinti kayıttan', () {
      final o = AracAyOzeti()
        ..mesaiKm = 900
        ..ozelKm = 300;
      final k = BordroKiyas(o, const BordroKesinti(ay: '2026-11', yakit: 1500), kmFiyat: 4, cezaKayitli: 0);
      expect([k.ozelKm, k.beklenen, k.yakitFark, k.kayitVar], [375.0, 1200.0, 300.0, true]);
    });
    test('ayın alımı yoksa genel litre fiyatı kullanılır', () {
      final k = BordroKiyas(AracAyOzeti(), const BordroKesinti(ay: '2026-11', yakit: 1000),
          litreFiyati: 50, cezaKayitli: 0);
      expect([k.ozelLitre, k.ozelKm, k.kayitVar], [20.0, null, false]);
    });
    test('json ve bordrodan kesilen ceza tutarı', () {
      expect(BordroKesinti.oku(const BordroKesinti(ay: '2026-12', yakit: 10).json())!.yakit, 10);
      final c = CezaKaydi(
          tarih: DateTime(2026, 11, 1), teblig: DateTime(2026, 11, 1), tur: 'Park', tutar: 2000,
          odeme: DateTime(2026, 12, 5), bordro: true, odenen: 1500);
      final o = CezaKaydi.oku(c.json())!;
      expect([o.bordro, o.odenecek(DateTime(2027))], [true, 1500.0]);
    });
  });

  group('Şirket kullanım kuralı', () {
    test('hafta içi 06:00–19:30 görev, diğerleri özel', () {
      expect(mesaiDisi(DateTime(2026, 12, 24, 6, 0)), isFalse); // Perşembe
      expect(mesaiDisi(DateTime(2026, 12, 24, 19, 29)), isFalse);
      expect(mesaiDisi(DateTime(2026, 12, 24, 19, 30)), isTrue);
      expect(mesaiDisi(DateTime(2026, 12, 24, 5, 59)), isTrue);
      expect(mesaiDisi(DateTime(2026, 12, 26, 10, 0)), isTrue); // Cumartesi
    });
    test('puantajda izin ve resmî tatil', () {
      final g = DateTime(2026, 12, 24, 10);
      expect(mesaiDisi(g, gun: PuantajGunu(satir: 1, tarih: g, durum: 'Resmî tatil')), isTrue);
      expect(mesaiDisi(g, gun: PuantajGunu(satir: 1, tarih: g, durum: 'Çalıştı', tur: 'Saatlik izin (0110)', bas: '09:30', bit: '11:00')),
          isTrue);
      expect(mesaiDisi(g, gun: PuantajGunu(satir: 1, tarih: g, durum: 'Çalıştı')), isFalse);
    });
    test('saatlik izinli günde giriş öncesi ve çıkış sonrası özel', () {
      final gun = PuantajGunu(
          satir: 1, tarih: DateTime(2026, 11, 26), durum: 'Çalıştı', giris: '10:30', cikis: '18:00',
          tur: 'Ücretsiz saatlik izin (0290)', bas: '08:30', bit: '10:30');
      for (final (s, d, gorev) in [(6, 0, false), (9, 0, false), (10, 30, true), (17, 59, true), (19, 0, true), (19, 30, false)]) {
        final z = DateTime(2026, 11, 26, s, d);
        expect(calismaZamani(z, gun: gun), gorev, reason: '$s:$d');
        expect(mesaiDisi(z, gun: gun), !gorev, reason: '$s:$d');
      }
    });
    test('mesai sonundaki saatlik izinde özel kullanım 19:30a kadar', () {
      final gun = PuantajGunu(
          satir: 1, tarih: DateTime(2026, 12, 22), durum: 'Çalıştı', giris: '08:30', cikis: '17:00',
          tur: 'Ücretsiz saatlik izin (0290)', bas: '17:00', bit: '18:00');
      expect(izinOzelAraliklari(gun), [(17 * 60, 19 * 60 + 30)]);
      for (final (s, d, gorev) in [(6, 0, true), (16, 59, true), (17, 0, false), (19, 0, false)]) {
        final z = DateTime(2026, 12, 22, s, d);
        expect(calismaZamani(z, gun: gun), gorev, reason: '$s:$d');
        expect(mesaiDisi(z, gun: gun), !gorev, reason: '$s:$d');
      }
    });
    test('gün ortasındaki saatlik izin yalnızca kendi aralığı', () {
      final gun = PuantajGunu(
          satir: 1, tarih: DateTime(2026, 12, 22), durum: 'Çalıştı', tur: 'Saatlik izin (0110)', bas: '12:00', bit: '14:00');
      expect(izinOzelAraliklari(gun), [(12 * 60, 14 * 60)]);
    });
    test('nöbet gününde yalnızca giriş–çıkış görev', () {
      final gun = PuantajGunu(satir: 1, tarih: DateTime(2026, 11, 29), durum: 'Nöbet', giris: '08:30', cikis: '17:00');
      expect(calismaZamani(DateTime(2026, 11, 29, 7), gun: gun), isFalse);
      expect(calismaZamani(DateTime(2026, 11, 29, 12), gun: gun), isTrue);
      expect(calismaZamani(DateTime(2026, 11, 29, 18), gun: gun), isFalse);
    });
    test('mesai dışına taşan görev bildirilecekler listesine girer', () {
      final km = [
        KmKaydi(zaman: DateTime(2026, 12, 24, 8), km: 1000),
        KmKaydi(zaman: DateTime(2026, 12, 24, 12), km: 1050, ozel: false),
        KmKaydi(zaman: DateTime(2026, 12, 24, 16), km: 1100),
        KmKaydi(zaman: DateTime(2026, 12, 24, 21), km: 1180, ozel: true),
      ];
      final l = bildirilecekGorevler(km, const []);
      expect([for (final p in l) p.son - p.bas], [80]);
      final acil = bildirilecekGorevler([
        KmKaydi(zaman: DateTime(2026, 12, 24, 10), km: 2000, ozel: true),
        KmKaydi(zaman: DateTime(2026, 12, 24, 11), km: 2020),
      ], const []);
      expect([for (final p in acil) (p.ozel, p.son - p.bas)], [(true, 20)]);
    });
    test('bordroda aylık birim fiyat', () {
      final b = BordroKesinti.oku(const BordroKesinti(ay: '2026-11', yakit: 750, kmFiyat: 7.5).json())!;
      expect(BordroKiyas(AracAyOzeti(), b, kmFiyat: b.kmFiyat, cezaKayitli: 0).ozelKm, 100);
    });
  });

  test('teslimden bu yana genel ortalama ve sapma', () {
    final y = [YakitKaydi(tarih: DateTime(2026, 10, 1), litre: 300, tutar: 15000)];
    final g = genelOrtalama(y, teslimKm: 0, guncelKm: 5000, depo: 50)!;
    expect([g.ortalama, g.sapma], [6.0, 1.0]);
    expect(genelOrtalama(y, teslimKm: 0, guncelKm: 0), isNull);
  });

  test('tam depodan tam depoya: teslim deposu ve araçta duran yakıt sayılmaz', () {
    final y = [
      YakitKaydi(tarih: DateTime(2026, 9, 29), litre: 50, tutar: 4335),
      YakitKaydi(tarih: DateTime(2026, 10, 9), litre: 40, tutar: 3400),
      YakitKaydi(tarih: DateTime(2026, 10, 19), litre: 40, tutar: 3400),
    ];
    // 20 günde 1.000 km varsa son dolumda (20. gün) sayaç 1.000; 80 L / 1.000 km = 8 L/100 km.
    final g = genelOrtalama(y, teslimKm: 0, guncelKm: 1000, guncelZaman: DateTime(2026, 10, 19), depo: 50)!;
    expect(g.ortalama, closeTo(8, 0.001));
  });

  test('gösterge km girilen iki dolu depo arası kesin tüketim', () {
    final y = [
      YakitKaydi(tarih: DateTime(2026, 9, 29), litre: 50, tutar: 4335),
      YakitKaydi(tarih: DateTime(2026, 10, 9), litre: 40, tutar: 3400, km: 600),
      YakitKaydi(tarih: DateTime(2026, 10, 19), litre: 42, tutar: 3500, km: 1300),
    ];
    final g = genelOrtalama(y, teslimKm: 0, guncelKm: 1300, depo: 50)!;
    expect(g.ortalama, closeTo(6, 0.001));
    expect(g.sapma, 0);
  });

  group('Puantaj ile çalışma zamanı', () {
    test('hafta sonu çalışma ve nöbet görev sayılır, şirkete bildirilir', () {
      final cmt = DateTime(2026, 11, 7); // Cumartesi
      final g = PuantajGunu(satir: 1, tarih: cmt, durum: 'Çalıştı', giris: '08:30', cikis: '18:00');
      expect(calismaZamani(DateTime(2026, 11, 7, 10), gun: g), isTrue);
      expect(calismaZamani(DateTime(2026, 11, 7, 19), gun: g), isFalse);
      expect(mesaiDisi(DateTime(2026, 11, 7, 10), gun: g), isTrue);
      final n = PuantajGunu(satir: 2, tarih: DateTime(2026, 11, 10), durum: 'Nöbet');
      final h = PuantajGunu(satir: 3, tarih: DateTime(2026, 11, 11), durum: 'Çalıştı', giris: '08:30', cikis: '21:00');
      final l = bildirilecekCalismalar([g, n, h, PuantajGunu(satir: 4, tarih: DateTime(2026, 11, 12), durum: 'Çalıştı')]);
      expect([for (final c in l) '${c.aciklama} ${c.bas}-${c.bit}'],
          ['Hafta sonu çalışma 08:30-18:00', 'Nöbet 06:00-19:30', 'Mesai sonrası çalışma 19:30-21:00']);
    });
    test('izin günü ve saatlik izin çalışma zamanı değildir', () {
      final t = DateTime(2026, 11, 11, 10);
      expect(calismaZamani(t, gun: PuantajGunu(satir: 1, tarih: t, durum: 'İzin')), isFalse);
      expect(
          calismaZamani(t,
              gun: PuantajGunu(satir: 1, tarih: t, durum: 'Çalıştı', tur: 'Saatlik izin (0110)', bas: '09:30', bit: '11:00')),
          isFalse);
      expect(calismaZamani(t), isTrue);
    });
  });

  group('Şirket aracı bağlantısı ve Zaman Çizelgesi', () {
    int ms(DateTime t) => t.millisecondsSinceEpoch;
    test('bağlantı aralıkları, kısa kopmalar birleşir', () {
      final o = [
        'B|${ms(DateTime(2026, 12, 21, 20, 0))}',
        'K|${ms(DateTime(2026, 12, 21, 20, 30))}',
        'B|${ms(DateTime(2026, 12, 21, 20, 35))}',
        'K|${ms(DateTime(2026, 12, 21, 21, 0))}',
        'bozuk',
        'B|${ms(DateTime(2026, 12, 22, 7, 0))}',
        'K|${ms(DateTime(2026, 12, 22, 7, 40))}',
      ].join('\n');
      final a = baglantiAraliklari(o);
      expect(a.length, 2);
      expect(a.first.bas, DateTime(2026, 12, 21, 20, 0));
      expect(a.first.bit, DateTime(2026, 12, 21, 21, 0));
    });

    test('Zaman Çizelgesi: yalnızca araç yolculukları, konum okunmaz', () {
      const j = '{"semanticSegments":['
          '{"startTime":"2026-12-21T20:00:00.000+03:00","endTime":"2026-12-21T20:40:00.000+03:00",'
          '"activity":{"start":{"latLng":"37.7°, 33.5°"},"distanceMeters":"25300.5","topCandidate":{"type":"IN_PASSENGER_VEHICLE"}}},'
          '{"startTime":"2026-12-21T21:00:00.000+03:00","endTime":"2026-12-21T21:10:00.000+03:00",'
          '"activity":{"distanceMeters":800,"topCandidate":{"type":"WALKING"}}},'
          '{"startTime":"2026-12-21T21:00:00.000+03:00","endTime":"2026-12-21T22:00:00.000+03:00",'
          '"visit":{"topCandidate":{"placeLocation":{"latLng":"37°, 33°"}}}}]}';
      final l = zamanCizelgesiOku(j);
      expect(l.length, 1);
      expect(l.first.km, closeTo(25.3, 0.01));
      expect(l.first.json().keys.toSet(), {'b', 'e', 'km'});
    });

    test('bağlantı olan günde örtüşmeyen yolculuk şirket aracı sayılmaz', () {
      final b = [AracBaglanti(DateTime(2026, 12, 21, 20, 0), DateTime(2026, 12, 21, 21, 0))];
      final s1 = Surus(bas: DateTime(2026, 12, 21, 20, 5), bit: DateTime(2026, 12, 21, 20, 50), km: 20);
      final s2 = Surus(bas: DateTime(2026, 12, 21, 23, 0), bit: DateTime(2026, 12, 21, 23, 30), km: 10);
      final s3 = Surus(bas: DateTime(2026, 12, 23, 9, 0), bit: DateTime(2026, 12, 23, 9, 30), km: 5);
      expect(sirketAraciMi(s1, b).sirket, true);
      expect(sirketAraciMi(s2, b).sirket, false);
      expect(sirketAraciMi(s3, b).sirket, true); // bağlantı kaydı olmayan gün
    });

    test('sürüş özeti: mesai içi görev, mesai dışı özel', () {
      final l = [
        Surus(bas: DateTime(2026, 12, 21, 10, 0), bit: DateTime(2026, 12, 21, 11, 0), km: 40),
        Surus(bas: DateTime(2026, 12, 21, 20, 0), bit: DateTime(2026, 12, 21, 20, 30), km: 12),
        Surus(bas: DateTime(2026, 12, 22, 10, 0), bit: DateTime(2026, 12, 22, 11, 0), km: 30, sirket: false),
      ];
      final o = surusOzeti(l);
      expect(o.gorev, 40);
      expect(o.ozel, 12);
      expect(o.bildirilecek, isEmpty);
    });

    test('bordro dönemi: şirketin tarihleri, yoksa önceki dönemin ertesi günü – ayın 23ü', () {
      final k = [
        BordroKesinti(ay: '2026-10', yakit: 1, donemBas: DateTime(2026, 9, 24), donemBit: DateTime(2026, 10, 22)),
        BordroKesinti(ay: '2026-11', yakit: 1, donemBas: DateTime(2026, 10, 23), donemBit: DateTime(2026, 11, 23)),
      ];
      final e = bordroDonemi('2026-10', kayitlar: k);
      expect([e.bas, e.bit], [DateTime(2026, 9, 24), DateTime(2026, 10, 23)]);
      final a = bordroDonemi('2026-12', kayitlar: k);
      expect([a.bas, a.bit], [DateTime(2026, 11, 24), DateTime(2026, 12, 24)]);
      expect(aktifDonem(DateTime(2026, 12, 25), kayitlar: k).ay, '2027-01');
      expect(aktifDonem(DateTime(2026, 11, 23), kayitlar: k).ay, '2026-11');
      final j = BordroKesinti.oku(k[1].json())!;
      expect([j.donemBas, j.donemBit], [DateTime(2026, 10, 23), DateTime(2026, 11, 23)]);
    });
    test('resmî tatil öncesi ve sonrası çalışma bildirilir', () {
      final g = [
        PuantajGunu(satir: 1, tarih: DateTime(2026, 10, 28), durum: 'Çalıştı', giris: '08:30', cikis: '13:00'),
        PuantajGunu(satir: 2, tarih: DateTime(2026, 10, 29), durum: 'Resmî tatil'),
        PuantajGunu(satir: 3, tarih: DateTime(2026, 10, 30), durum: 'Çalıştı', giris: '08:30', cikis: '18:00'),
        PuantajGunu(satir: 4, tarih: DateTime(2026, 11, 2), durum: 'Çalıştı', giris: '08:30', cikis: '18:00'),
      ];
      final l = bildirilecekCalismalar(g);
      expect([for (final x in l) x.tarih.day], [28, 30]);
      expect(l.first.aciklama, 'Resmî tatil öncesi çalışma');
    });
  });
}
