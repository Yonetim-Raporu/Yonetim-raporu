import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/servis/birlesik_panel_servisi.dart';
import 'package:yonetim_raporu/veri/birlesik_panel.dart';
import 'package:yonetim_raporu/veri/denge.dart';
import 'package:yonetim_raporu/veri/koordinasyon.dart';
import 'package:yonetim_raporu/veri/mb51_ozet.dart';
import 'package:yonetim_raporu/veri/rasyon.dart' show RsOzet;
import 'package:yonetim_raporu/veri/rasyon_sap.dart';
import 'package:yonetim_raporu/veri/faaliyet_raporu.dart';
import 'package:yonetim_raporu/veri/stok_suru.dart' show StokSayimi;
import 'package:yonetim_raporu/veri/suru_envanteri.dart';
import 'package:yonetim_raporu/veri/model.dart' show CksParsel;
import 'package:yonetim_raporu/veri/ciftlik_rapor.dart';
import 'package:yonetim_raporu/veri/gelir_gider.dart';
import 'package:yonetim_raporu/veri/senaryo.dart';
import 'package:yonetim_raporu/veri/uretim_karlilik.dart';

PanelDegeri _d(String kaynak, double v,
        {String g = 'Ölüm', String c = 'Şekersüt', int yil = 2026, int ay = 10, double tol = 0, bool bilgi = false}) =>
    PanelDegeri(
        alan: PanelAlani.hayvancilik,
        gosterge: g,
        birim: 'baş',
        ciftlik: c,
        yil: yil,
        ay: ay,
        kaynak: kaynak,
        deger: v,
        tolerans: tol,
        bilgi: bilgi);

void main() {
  // Testlerdeki 2026 ayları kapanmış sayılır; açık ay kuralı ayrı testte.
  setUp(() => panelBugun = () => DateTime(2027, 1, 15));

  test('Aynı veri farklı kaynaklarda yan yana toplanır, esas alınmadan fark işaretlenir', () {
    final p = BirlesikPanel([
      _d('SAP ölüm/çıkış raporu', 3),
      _d('Şube günlük raporu', 4),
      _d('Sürü Hareketleri', 4),
      _d('SAP ölüm/çıkış raporu', 2, c: 'Pan-Gev'),
      _d('Şube günlük raporu', 2, c: 'Pan-Gev'),
      _d('Tek kaynak', 7, c: 'Aslım'),
    ]);
    expect(p.satirlar.length, 3);
    final s = p.satirlar.firstWhere((x) => x.ciftlik == 'Şekersüt');
    expect(s.degerler.length, 3);
    expect(s.tutarsiz, isTrue);
    expect(s.farkOrani, closeTo(0.25, 1e-9));
    expect(p.satirlar.firstWhere((x) => x.ciftlik == 'Pan-Gev').tutarsiz, isFalse);
    // Tek kaynaklı satır karşılaştırılamaz; varsayılan süzgeçte görünmez.
    expect(p.suz().length, 2);
    expect(p.suz(yalnizTutarsiz: true).single.ciftlik, 'Şekersüt');
    expect(p.suz(ciftlik: 'Pan-Gev').single.ciftlik, 'Pan-Gev');
  });

  test('Tolerans içindeki fark tutarlı sayılır; değerleme (bilgi) satırı hiç tutarsız sayılmaz', () {
    final p = BirlesikPanel([
      _d('A', 100, g: 'Süt satışı', tol: 0.01),
      _d('B', 100.5, g: 'Süt satışı', tol: 0.01),
      _d('Maliyet bazlı', 2170133, g: 'Değerleme: Net satışlar', bilgi: true),
      _d('Piyasa bazlı', 80100832, g: 'Değerleme: Net satışlar', bilgi: true),
    ]);
    expect(p.satirlar.every((s) => !s.tutarsiz), isTrue);
    expect(p.satirlar.firstWhere((s) => s.bilgi).karsilastirilir, isTrue);
  });

  test('Aynı kaynağın aynı satıra verdiği değerler toplanır', () {
    final p = BirlesikPanel([_d('Faturalar', 10), _d('Faturalar', 5), _d('Muhasebe', 15)]);
    expect(p.satirlar.single.degerler.length, 2);
    expect(p.satirlar.single.tutarsiz, isFalse);
  });

  test('Değişiklik: kapanmış ayda 10 → 15 bildirilir; açık ay, yeni değer ve okunamayan kaynak bildirilmez', () {
    final simdi = DateTime(2026, 12, 16);
    final eski = _d('Sürü Hareketleri', 10, ay: 10);
    final acik = _d('Sürü Hareketleri', 4, ay: 12);
    final okunmayan = _d('Okunamayan dosya', 9, ay: 9);
    final silinen = _d('Sürü Hareketleri', 3, ay: 8);
    final onceki = {
      eski.kaynakAnahtari: 10.0,
      acik.kaynakAnahtari: 2.0,
      okunmayan.kaynakAnahtari: 9.0,
      silinen.kaynakAnahtari: 3.0,
    };
    final yeni = [
      _d('Sürü Hareketleri', 15, ay: 10),
      _d('Sürü Hareketleri', 4, ay: 12),
      _d('Sürü Hareketleri', 6, ay: 11), // yeni eklenen ay
    ];
    final l = degisiklikleriBul(onceki, yeni, simdi);
    expect(l.length, 2);
    final d = l.firstWhere((x) => x.yeni != null);
    expect(d.eski, 10);
    expect(d.yeni, 15);
    expect(d.donem, 'Ekim 2026');
    expect(d.kaynak, 'Sürü Hareketleri');
    final s = l.firstWhere((x) => x.yeni == null);
    expect(s.eski, 3);
    expect(s.donem, 'Ağustos 2026');
    // İlk açılış: görüntü yok, değişiklik yok.
    expect(degisiklikleriBul({}, yeni, simdi), isEmpty);
    // Değişiklik kaydı cihazda saklanıp geri okunur.
    final j = PanelDegisikligi.oku(d.json())!;
    expect((j.eski, j.yeni, j.gosterge, j.gorulmedi), (10.0, 15.0, 'Ölüm', true));
  });

  test('Ürün ve çiftlik adları ortak ada çevrilir', () {
    expect(panelUrunu('YONCA BALYASI'), 'Yonca');
    expect(panelUrunu('ARPA SAP BALYASI'), 'Sap balyası');
    expect(panelUrunu('DANE ARPA'), 'Arpa');
    expect(panelUrunu('MISIR SILAJI'), 'Mısır silajı');
    expect(panelUrunu("4'LÜ KARIŞIM BETAMİX"), 'Tritikale');
    expect(panelUrunu('Şeker pancarı'), 'Şeker pancarı');
    expect(panelUrunu('SOYA KÜSPESİ'), isNull);
    expect(panelCiftligi('FİDANLIK'), 'Fidanlık');
    expect(panelCiftligi('TAŞAĞIL - ORMANLIK'), 'Taşağıl');
    expect(panelCiftligi('ŞEKER SÜT '), 'Şekersüt');
  });

  test('Tarım: ÇKS ekim alanı yalnızca bilgi, tutarsızlığa girmez', () {
    final tf = TarimsalUretim.json({
      'dosya': '2026-2027 Tarımsal Faaliyet',
      'urunBasligi': '2026 YILI ÇİFTLİKLER TARIMSAL ÜRETİMİ',
      'satirlar': [
        ['İŞLETMELER', 'ÜRÜN ADI', 'ÜRÜN TİCARİ İSİM', 'EKİLEN DEKAR', 'DEKARA VERİM', 'ÇIKAN TONAJ'],
        ['ASLIM ', 'ARPA', 'FİNOLA', 1340, 442, 592146, 14.5, 8586117, 5979, 13.36, 7909268, 676849],
        ['', 'BUĞDAY', 'ALTINDANE', 520, 580, 301397, 16.75, 5048403, 9595, 16.55, 4989418, 58985],
      ],
    });
    final l = tarimDegerleri(tf: tf, cks: const [
      CksParsel(sezon: '2025-2026', ciftlik: 'Aslım', urun: 'Arpa', alan: 1200),
      CksParsel(sezon: '2025-2026', ciftlik: 'Aslım', urun: 'Buğday', alan: 300),
      CksParsel(sezon: '2025-2026', ciftlik: 'Aslım', urun: 'Buğday', alan: 220),
    ]);
    final p = BirlesikPanel(l);
    final arpa = p.satirlar.firstWhere((s) => s.gosterge == 'Ekim alanı' && s.kalem == 'Arpa');
    expect(arpa.yil, 2026);
    expect(arpa.ay, 0);
    expect(arpa.tutarsiz, isFalse);
    expect(arpa.karsilastirilir, isFalse);
    expect(arpa.degerler.length, 2);
    expect(arpa.olasiNeden, contains('ÇKS'));
    final bugday = p.satirlar.firstWhere((s) => s.gosterge == 'Ekim alanı' && s.kalem == 'Buğday');
    expect(bugday.tutarsiz, isFalse);
  });

  test('Süt satışı SAP satış raporundan: net tutar, teslim litresi, fiyat; Maliyet Takip ile karşılaştırılır', () {
    GelirSatiri g(String c, int ay, double l, double t) => GelirSatiri(2026, ay, c, 'Çiğ süt', 'x', 'L', l, t, 0);
    final gg = GelirGider(teslimMiktari: true, gelir: [
      g('Şekersüt', 11, 298084, 9240604), g('Şekersüt', 11, 0, 1788504), g('Şekersüt', 11, 0, -852394.5),
      g('Pan-Gev', 11, 84731, 2626661), g('Pan-Gev', 11, 0, 508386),
      g('Şekersüt', 9, 325992, 9192974.4), g('Şekersüt', 9, 0, -342319.8), g('Şekersüt', 9, 0, 505287.6),
    ]);
    final l = sutSatisDegerleri(gg: gg);
    double v(String gs, String c, int ay) => l.where((d) => d.gosterge == gs && d.ciftlik == c && d.ay == ay).single.deger;
    expect(v('Süt satış geliri', 'Şekersüt', 11), closeTo(10176713.5, 0.01));
    expect(v('Süt satışı', 'Şekersüt', 11), 298084);
    expect(v(sutSatisFiyati, 'Şekersüt', 11), closeTo(34.14, 0.005));
    expect(v(sutSatisFiyati, 'Pan-Gev', 11), closeTo(37.00, 0.005));
    // Eski veri (dekont miktarı litreyi şişirir): litre ve fiyat alınmaz, tutar alınır.
    final eski = sutSatisDegerleri(gg: GelirGider(gelir: gg.gelir));
    expect(eski.map((d) => d.gosterge).toSet(), {'Süt satış geliri'});
    // Eylül: SAP 28,70 = muhasebe; Maliyet Takip 29,75 alacak belgesini düşmüyor.
    final m = OrtakVeriMerkezi([
      Olgu(G.sutFiyat, 'Şekersüt', 2026, 9, 28.70, Bolum.ciftlikSonuclari),
      Olgu(G.sutFiyat, 'Şekersüt', 2026, 9, 29.75, Bolum.maliyetTakip),
    ]);
    final p = BirlesikPanel([...merkezDegerleri(m), ...l]);
    final f = p.satirlar.firstWhere((s) => s.gosterge == sutSatisFiyati && s.ciftlik == 'Şekersüt' && s.ay == 9);
    expect(f.degerler.length, 3);
    expect(f.tutarsiz, isTrue);
    expect(f.olasiNeden, contains('alacak belgelerini'));
  });

  test('Ürün satışı: muhasebe satış detayı (Çiftlik Raporları › Satış) aylık olarak SAP satış raporuyla karşılaştırılır', () {
    final r = CiftlikRaporu.coz(jsonEncode({
      'baslik': 'b', 'kaynak': 'k', 'donem': 'd', 'gelir': [], 'aylik': [], 'birim': [], 'tarim': [], 'tesvik': [],
      'satisDetay': [
        ['1611', 2026, 10, 'ürün', 'PATATES', 1954747, 26389084.5],
        ['1613', 2026, 10, 'teşvik / prim', '', 0, 720544],
      ],
    }));
    final gg = GelirGider(teslimMiktari: true, gelir: [GelirSatiri(2026, 10, 'Tarımsal Alan', 'Patates', 'x', 'KG', 1954747, 26389084.5, 0)]);
    final p = BirlesikPanel(urunSatisDegerleri(rapor: r, gg: gg));
    final gelir = p.satirlar.firstWhere((x) => x.gosterge == 'Ürün satış geliri' && x.kalem == 'Patates' && x.ay == 10);
    expect(gelir.degerler.length, 2);
    expect(gelir.tutarsiz, isFalse);
    final kg = p.satirlar.firstWhere((x) => x.gosterge == 'Ürün satış miktarı' && x.kalem == 'Patates' && x.ay == 10);
    expect(kg.tutarsiz, isFalse);
    expect(r.satis.where((x) => x.tesvik).single.ad, '');
  });

  test('Sürü dengesi: ay başı + girenler − çıkanlar = ay sonu; ay geçişi ve eksik ay başı', () {
    final s = SuruEnvanteri.json({
      'gunluk': {
        'Şekersüt': {
          '2026-10': {'ilk': 1826, 'son': 1799, 'dogum': 26, 'olum': 10, 'kesim': 41},
          '2026-11': {'ilk': 1797, 'son': 1846, 'dogum': 69, 'olum': 21},
        },
        'Pan-Gev': {
          '2026-10': {'ilk': 287, 'son': 283, 'dogum': 8, 'kesim': 12},
        },
        'Aslım': {
          '2026-10': {'kesim': 128},
        },
      },
    });
    final l = suruDengesi(suru: s);
    DengeSatiri bul(String c, int ay, {bool gecis = false}) =>
        l.firstWhere((d) => d.ciftlik == c && d.ay == ay && d.kaynak.contains('ay geçişi') == gecis);
    final ek = bul('Şekersüt', 10);
    expect(ek.beklenen, 1801);
    expect(ek.fark, -2);
    expect(ek.tutarsiz, isTrue);
    expect(bul('Şekersüt', 11).fark, 1);
    final gecis = bul('Şekersüt', 11, gecis: true);
    expect((gecis.acilis, gecis.kapanis, gecis.fark), (1799.0, 1797.0, -2.0));
    expect(bul('Pan-Gev', 10).tutarsiz, isFalse);
    final aslim = bul('Aslım', 10);
    expect(aslim.hesaplanir, isFalse);
    expect(aslim.eksik, isNotEmpty);
  });

  test('Yem dengesi: önceki sayım ± MB51 hareketleri = bu ayın sayımı; aynı malzeme iki depoda toplanır', () {
    final ekim = StokSayimi.json({
      'dosya': 'Çiftlikler : 2026 Ekim Stok Sayımları',
      'donem': 202610,
      'sayfalar': {
        '1613': [
          ['ÜY', 'DY', 'MALZ KOD', '', 'MALZ', 'ÖB', 'SAYIM'],
          [1613, 1301, 110915, 'YEMLER', 'MISIR SILAJI', 'KG', 1000000],
          [1613, 1302, 110915, 'YEMLER', 'MISIR SILAJI', 'KG', 200000],
          [1613, 1301, 302104, 'SARF', 'KULAK KÜPESİ', 'ADT', 50],
        ],
      },
    });
    final kasim = StokSayimi.json({
      'dosya': 'Çiftlikler : 2026 Kasım Stok Sayımları',
      'donem': 202611,
      'sayfalar': {
        '1613': [
          ['ÜY', 'DY', 'DY', '', 'MALZ KOD', 'MALZEME', 'ÖB', 'SAYIM'],
          [1613, 'Ana depo', 1301, 'YEMLER', 110915, 'MISIR SILAJI', 'KG', 500000],
        ],
      },
    });
    final mb = Mb51Ozet.json({
      'hareketler': [
        ['1613', '110915', '2026-11', '261', -680000],
        ['1613', '110915', '2026-11', '101', 0.5],
        ['1613', '110915', '2026-10', '261', -999],
      ],
      'malzeme': {'110915': ['MISIR SILAJI', 'KG']},
    });
    final l = yemDengesi(sayimlar: [kasim, ekim, kasim], mb51: mb);
    final d = l.single;
    expect(d.kalem, 'MISIR SILAJI');
    expect(d.ciftlik, 'Şekersüt');
    expect(d.acilis, 1200000);
    expect(d.kapanis, 500000);
    expect(d.beklenen, closeTo(520000.5, 1e-6));
    expect(d.fark, closeTo(-20000.5, 1e-6));
    // Silaj yığın kalemdir: sayım tahmini, tolerans %10 (1.200.000 × %10) → fark tolerans içinde.
    expect(d.tutarsiz, isFalse);
    expect(d.not, contains('Yığın kalem'));
    expect(yiginKalem('KATKI YEM TAMPONLAYICI'), isFalse);
    expect(yiginKalem('YONCA BALYASI'), isTrue);
    // Rasyona göre beklenen tüketim ve SAP'ta tüketim kaydı olmayan kalem uyarısı.
    final rs = RsOzet.json({
      'tur': 'rasyon', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 11, 'ad': 'Kasım',
      'gruplar': [
        {'ad': 'Sağmal', 'hayvan': 10, 'kalemler': [
          {'ad': 'MISIR SILAJ', 'anahtar': 'mısır silajı', 'miktar': 10, 'gunlukKg': 100},
        ]},
      ],
    });
    final mbBos = Mb51Ozet.json({
      'hareketler': [['1613', '110915', '2026-11', '101', 10]],
      'malzeme': {'110915': ['MISIR SILAJI', 'KG']},
    });
    final r = yemDengesi(sayimlar: [kasim, ekim], mb51: mbBos, rasyonlar: [rs]).single;
    expect(r.not, contains('Rasyona göre beklenen tüketim 3.000'));
    expect(r.not, contains('tüketim kaydı yok'));
    expect(yemDengesi(sayimlar: [kasim, ekim], mb51: mb, rasyonlar: [rs]).single.not, isNot(contains('tüketim kaydı yok')));
    expect(d.hareketler.map((h) => h.$1).toSet(), {'Tüketim', 'Mal girişi (satın alma)'});
    // MB51 özeti yoksa hesap yapılmaz, eksik olarak gösterilir.
    final y = yemDengesi(sayimlar: [kasim, ekim]).single;
    expect(y.hesaplanir, isFalse);
    expect(y.eksik, contains('MB51'));
    expect(mb51Grubu('702'), 'Sayım farkı kaydı');
    expect(mb51Grubu('311'), 'Nakil / transfer');
    expect(mb51Grubu('Z09'), 'Tüketim');
  });

  test('Veri tazeliği: son dolu ay, geride kalma ve boş ara aylar', () {
    PanelDegeri d(String k, String c, int ay) => _d(k, 1, c: c, ay: ay);
    final l = veriTazeligi([
      d('Sürü Hareketleri', 'Şekersüt', 9),
      d('Sürü Hareketleri', 'Şekersüt', 11),
      d('Sürü Hareketleri', 'Şekersüt', 12), // açık ay sayılmaz
      d('Maliyet Takip', 'Şekersüt', 1),
      d('Maliyet Takip', 'Şekersüt', 2),
    ], DateTime(2026, 12, 17));
    final sh = l.firstWhere((t) => t.kaynak == 'Sürü Hareketleri');
    expect((sh.sonAy, sh.geride), (11, 0));
    expect(sh.eksikAylar, [10]);
    final mt = l.firstWhere((t) => t.kaynak == 'Maliyet Takip');
    expect((mt.sonAy, mt.geride), (2, 9));
    expect(l.first.kaynak, 'Maliyet Takip'); // en geride olan önce

    // Seçili yıl: geçmiş yılda Aralık esas alınır, başka yılın verisi sayılmaz.
    final y25 = veriTazeligi([
      _d('Sürü Hareketleri', 1, ay: 1, yil: 2025),
      _d('Sürü Hareketleri', 1, ay: 3, yil: 2025),
      _d('Sürü Hareketleri', 1, ay: 10, yil: 2025),
      _d('Sürü Hareketleri', 1, ay: 11, yil: 2026),
    ], DateTime(2026, 12, 17), yil: 2025).single;
    expect((y25.sonYil, y25.sonAy, y25.geride), (2025, 10, 2));
    expect(y25.eksikAylar, [2, 4, 5, 6, 7, 8, 9]);
  });

  test('Kâr/zarar dengesi: net satış − SMM − faaliyet gid. + faaliyet dışı = dönem kârı; aylık, birikimli, iki değerleme', () {
    final s = Senaryo.json({
      'ciftlikler': [
        {
          'ciftlik': '1611 - Tarımsal Alan',
          'sayfa': '1611 - Tarımsal Alan',
          'kalemler': [],
          'aylik': [],
          'donemler': {
            '2026': {
              'aylik': [
                {'ay_no': 1, 'Net satışlar|1': 100, 'Satışların maliyeti|1': 40, 'Faaliyet giderleri|1': 10, 'Faaliyet dışı net|1': 5, 'Dönem net kârı/zararı|1': 55,
                 'Net satışlar|2': 300, 'Satışların maliyeti|2': 200, 'Faaliyet giderleri|2': 10, 'Faaliyet dışı net|2': 5, 'Dönem net kârı/zararı|2': 95},
                {'ay_no': 2, 'Net satışlar|1': 200, 'Diğer gelirler (602)|1': 50, 'Satışların maliyeti|1': 50, 'Faaliyet giderleri|1': 0, 'Faaliyet dışı net|1': 0, 'Dönem net kârı/zararı|1': 120,
                 'Net satışlar|2': 200, 'Satışların maliyeti|2': 50, 'Faaliyet giderleri|2': 0, 'Faaliyet dışı net|2': 0, 'Dönem net kârı/zararı|2': 150},
              ],
            },
          },
        },
      ],
    })!;
    final l = karZararDengesi(s);
    expect(l.length, 6); // 2 değerleme × (2 ay + birikimli)
    DengeSatiri bul(String kalem, int ay) => l.firstWhere((d) => d.kalem == kalem && d.ay == ay);
    expect(bul('Maliyet bazlı', 1).tutarsiz, isFalse);
    expect(bul('Piyasa bazlı', 1).fark, 0);
    expect(bul('Maliyet bazlı', 2).fark, -30); // tablo 120 yazıyor, hesap 150
    expect(bul('Maliyet bazlı', 2).tutarsiz, isTrue);
    final yil = bul('Maliyet bazlı', 0);
    expect((yil.acilis, yil.kapanis, yil.beklenen), (300.0, 175.0, 205.0));
    expect(yil.ciftlik, 'Tarımsal Alan');
    expect(yil.kaynak, contains('1611 - Tarımsal Alan'));
    expect(bul('Piyasa bazlı', 0).kaynak, contains('Tarımsal Alan 2'));
    // Birikimli satırda yuvarlama toleransı ay sayısıyla büyür; aylık satırda 5 ₺ kalır.
    expect((yil.tolerans, bul('Maliyet bazlı', 1).tolerans), (10.0, 5.0));
    expect(senaryoCiftligi('Çiftliklerimiz (ESK hariç)'), kBirimToplami);

    // Toplam gelir: gelir tablosu ile Mali Raporlar yan yana.
    final gg = GelirGider.json({
      'gelir': [
        [2026, 1, 'Tarımsal Alan', 'Buğday', '', 'KG', 10, 100, 100, ''],
        [2026, 2, 'Tarımsal Alan', 'Buğday', '', 'KG', 10, 150, 150, ''],
      ],
      'gider': [],
    });
    final p = BirlesikPanel(toplamGelirDegerleri(s: s, gg: gg));
    final ocak = p.satirlar.firstWhere((x) => x.ciftlik == 'Tarımsal Alan' && x.ay == 1);
    expect(ocak.tutarsiz, isFalse);
    // Şubat: net satış 200 − 602 Diğer gelirler 50 = 150 = Mali Raporlar; 602 bilgi olarak gösterilir.
    final subat = p.satirlar.firstWhere((x) => x.ciftlik == 'Tarımsal Alan' && x.ay == 2);
    expect(subat.tutarsiz, isFalse);
    expect(subat.degerler.firstWhere((d) => d.kaynak == Bolum.ciftlikSonuclari.ad).deger, 150);
    expect(subat.degerler.where((d) => d.karsilastirmaDisi).single.deger, 50);
    expect(subat.olasiNeden, contains('602'));
    // 602'ye satış faturası da yazılabilir: SAP tutarı 150 ile 200 arasındaysa tutarlı, dışındaysa tutarsız.
    BirlesikPanel ile(double v) => BirlesikPanel(toplamGelirDegerleri(s: s, gg: GelirGider.json({
          'gelir': [[2026, 2, 'Tarımsal Alan', 'Buğday', '', 'KG', 10, v, v, '']],
          'gider': [],
        })));
    PanelSatiri sub(BirlesikPanel x) => x.satirlar.firstWhere((y) => y.ciftlik == 'Tarımsal Alan' && y.ay == 2);
    expect(sub(ile(180)).tutarsiz, isFalse);
    expect(sub(ile(200)).tutarsiz, isFalse);
    expect(sub(ile(250)).tutarsiz, isTrue);
    expect(sub(ile(100)).tutarsiz, isTrue);
  });

  test('Rasyon dosyası yalnızca plan; ay ortalaması yem tüketimi dosyasıyla karşılaştırılır', () {
    final m = OrtakVeriMerkezi([
      Olgu(G.hayvan, 'Pan-Gev', 2026, 11, 439, Bolum.rasyonYem),
      Olgu(G.hayvan, 'Pan-Gev', 2026, 11, 248, Bolum.maliyetTakip),
      Olgu(G.hayvan, 'Pan-Gev', 2026, 11, 248, Bolum.suruEnvanteri),
    ]);
    final yt = RsOzet.json({'tur': 'tuketim', 'ciftlik': 'Pan-Gev', 'yil': 2026, 'ay': 11, 'ad': 'PAN-GEV KASIM AYI YEM TÜKETİMİ',
        'hayvan': 247, 'sagmalBas': 119, 'gun': 31, 'rasyonKg': 1, 'sistemKg': 1});
    final p = BirlesikPanel([...merkezDegerleri(m), ...yemTuketimiDegerleri([yt])]);
    final ort = p.satirlar.firstWhere((s) => s.gosterge == hayvanOrtalamasi && s.ciftlik == 'Pan-Gev');
    expect(ort.degerler.length, 3); // Maliyet Takip, yem tüketimi, rasyon dosyası (bilgi)
    expect(ort.tutarsiz, isFalse); // 247 ↔ 248; rasyon dosyasının 439'u karşılaştırmaya girmez
    expect(ort.degerler.firstWhere((d) => d.karsilastirmaDisi).deger, 439);
    // Rasyon dosyası artık "rasyona tabi hayvan" satırı oluşturmaz.
    expect(p.satirlar.where((s) => s.gosterge == rasyonaTabiHayvan), isEmpty);
    expect(p.satirlar.firstWhere((s) => s.gosterge == gostergeTanimi(G.sagmal).ad).degerler.single.deger, 119);
  });

  test('SAP rasyon tüketimi: varlığın ve yem tüketimi sağmal dışı gruplarının alt kümesi', () {
    final sap = RasyonSap.json({
      'hayvan': [['1613', '2026-11', 1365], ['1614', '2026-11', 108]],
      'grup': [['1613', '2026-11', 'B', 'DANA', 885], ['1614', '2026-11', 'D', 'DÜVE', 65]],
    });
    expect(sap.hayvan['1613|2026|11'], 1365);
    expect(sagmalGrubu('Orta Yüksek Verim'), isTrue);
    expect(sagmalGrubu('DÜVE-1'), isFalse);
    final yt = RsOzet.json({'tur': 'tuketim', 'ciftlik': 'Pan-Gev', 'yil': 2026, 'ay': 11, 'ad': 'x', 'hayvan': 247, 'sagmalBas': 119});
    final m = OrtakVeriMerkezi([Olgu(G.hayvan, 'Şekersüt', 2026, 11, 1842, Bolum.suruEnvanteri)]);
    final p = BirlesikPanel([
      ...merkezDegerleri(m, sapAylari: {'Şekersüt|2026|11'}),
      ...rasyonSapDegerleri(sap: sap, tuketimler: [yt]),
    ]);
    PanelSatiri bul(String g, String c) => p.satirlar.firstWhere((s) => s.gosterge == g && s.ciftlik == c);
    final sek = bul(rasyonaTabiHayvan, 'Şekersüt');
    expect(sek.karsilastirilir, isTrue);
    expect(sek.tutarsiz, isFalse); // 1.365 < 1.842
    expect(sek.degerler.firstWhere((d) => d.kaynak == sapRasyonKaynagi).not, contains('DANA 885'));
    final pg = bul(rasyonaTabiSagmalHaric, 'Pan-Gev');
    expect(pg.degerler.map((d) => d.deger).toSet(), {108.0, 128.0}); // 247 - 119 (kuru/close-up dahil)
    expect(pg.tutarsiz, isFalse); // SAP alt küme
  });

  test('Faaliyet raporu ve süt kontrol dosyası: sağılan, doğum, ölüm, kesim', () {
    final f = FaaliyetRaporu.json({
      'aylar': [
        {'yil': 2026, 'ay': 10, 'dosya': 'ÇİFTLİKLER EKİM 2026 FAALİYET RAPORU', 'ciftlikler': {
          'Pan-Gev': {'kesimInekDuve': 10, 'dogum': 8, 'olum': 2, 'sagilanOrt': 116},
          'Şekersüt': {'kesimNormal': 19, 'kesimZorunlu': 2, 'kesimInekDuve': 24, 'dogum': 26, 'olum': 6, 'sagilanOrt': 433},
        }},
      ],
    });
    final l = faaliyetDegerleri(f);
    double v(String g, String c) => l.firstWhere((d) => d.gosterge == gostergeTanimi(g).ad && d.ciftlik == c).deger;
    expect(v(G.kesim, 'Şekersüt'), 45);
    expect(v(G.sagmal, 'Pan-Gev'), 116);
    expect(v(G.dogum, 'Şekersüt'), 26);
    expect(v(G.olum, 'Pan-Gev'), 2);
    final yt = RsOzet.json({'tur': 'tuketim', 'ciftlik': 'Pan-Gev', 'yil': 2026, 'ay': 10, 'ad': 'x', 'hayvan': 283, 'sagmalBas': 117});
    final p = BirlesikPanel([...l, ...yemTuketimiDegerleri([yt])]);
    final s = p.satirlar.firstWhere((s) => s.gosterge == gostergeTanimi(G.sagmal).ad && s.ciftlik == 'Pan-Gev');
    expect(s.tutarsiz, isFalse); // 116 ↔ 117
  });

  test('Açık ay: kapanmamış aydaki fark tutarsızlık sayılmaz', () {
    panelBugun = () => DateTime(2026, 12, 17);
    expect(panelAcikAy(2026, 12), isTrue);
    expect(panelAcikAy(2026, 11), isFalse);
    expect(panelAcikAy(2026, 0), isFalse);
    final m = OrtakVeriMerkezi([
      Olgu(G.olum, 'Şekersüt', 2026, 12, 0, Bolum.suruEnvanteri),
      Olgu(G.olum, 'Şekersüt', 2026, 12, 2, Bolum.gunlukRapor),
      Olgu(G.olum, 'Şekersüt', 2026, 11, 0, Bolum.suruEnvanteri),
      Olgu(G.olum, 'Şekersüt', 2026, 11, 2, Bolum.gunlukRapor),
    ]);
    final p = BirlesikPanel(merkezDegerleri(m));
    expect(p.satirlar.firstWhere((s) => s.ay == 12).tutarsiz, isFalse);
    expect(p.satirlar.firstWhere((s) => s.ay == 12).acikAy, isTrue);
    expect(p.satirlar.firstWhere((s) => s.ay == 11).tutarsiz, isTrue);
  });

  test('Ne yapılmalı: esas kaynak ve düzeltilecek kaynaklar', () {
    PanelDegeri v(String g, String k, double d, {double tol = 0.03}) => PanelDegeri(
        alan: PanelAlani.hayvancilik, gosterge: g, birim: 'baş', ciftlik: 'Pan-Gev', yil: 2026, ay: 8, kaynak: k, deger: d, tolerans: tol);
    final ad = gostergeTanimi(G.hayvan).ad;
    final s = BirlesikPanel([v(ad, 'Günlük raporlar', 302), v(ad, Bolum.suruEnvanteri.ad, 290)]).satirlar.single;
    expect(s.esas!.kaynak, Bolum.suruEnvanteri.ad);
    expect(s.farkliKaynaklar.single.kaynak, 'Günlük raporlar');
    expect(s.neYapilmali, contains('Canlı Hayvan Güncel Özet'));
    // Resmi kaynağı olmayan gösterge: öncelik sırası (muhasebe önce, Maliyet Takip sonra).
    final u = BirlesikPanel([v('Ürün satış miktarı', Bolum.maliyetTakip.ad, 55600), v('Ürün satış miktarı', 'Çiftlik Sonuçları', 1435600),
      v('Ürün satış miktarı', 'Mali Raporlar gelir dökümü', 1435600)]).satirlar.single;
    expect(u.esas!.kaynak, 'Çiftlik Sonuçları');
    expect(u.farkliKaynaklar.map((d) => d.kaynak), [Bolum.maliyetTakip.ad]);
    expect(u.neYapilmali, contains('MALİYET TAKİP'));
  });

  test('Tutarsızlık listesi JSON: yalnızca tutarsız satırlar', () {
    PanelDegeri v(String k, double d) => PanelDegeri(
        alan: PanelAlani.hayvancilik, gosterge: 'Doğum (aylık)', birim: 'baş', ciftlik: 'Pan-Gev', yil: 2026, ay: 11, kaynak: k, deger: d, tolerans: 0);
    final j = jsonDecode(panelTutarsizJson(BirlesikPanel([v('Günlük raporlar', 17), v('Sağlık ve Veteriner', 11)]))) as Map;
    expect(j['tutarsiz'], 1);
    expect(j['karsilastirilan'], 1);
    expect((j['satirlar'] as List).single['donem'], 'Kasım 2026');
  });
}
