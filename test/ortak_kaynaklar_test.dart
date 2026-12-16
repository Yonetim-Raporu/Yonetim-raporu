import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/ortak_kaynaklar.dart';
import 'package:yonetim_raporu/servis/donem.dart';
import 'package:yonetim_raporu/veri/dosyalar.dart';
import 'package:yonetim_raporu/veri/ortak_kaynaklar.dart';

// Sunucunun (OrtakKaynaklar.gs) ürettiği yapıda örnek veri. Rakamlar deneme amaçlıdır.
Map<String, dynamic> _ornek() => {
      'surum': 1,
      'zaman': '2030-03-01T06:30',
      'hatalar': ['duranVarlik: deneme hatası'],
      'ocrKalan': 0,
      'kabaYem': {
        'ozet': [
          {'ciftlik': 'Şekersüt', 'urun': 'MISIR SILAJI', 'dekar': 670, 'tonaj': '3.956,300'},
        ],
        'kantar': [
          {'ay': '2030-09', 'ciftlik': 'Şekersüt', 'urun': 'MISIR SILAJI', 'parsel': '1. HAVUZ', 'disAlim': false, 'kg': 33250, 'sefer': 2},
          {'ay': '2030-10', 'ciftlik': 'Pan-Gev', 'urun': 'YONCA BALYASI', 'parsel': '', 'disAlim': true, 'kg': 1000, 'sefer': 1},
        ],
        'ihtiyac': [
          {
            'baslik': 'YONCA BALYASI TÜKETİM MİKTARI TAHMİNİ',
            'not': 'Mevcut stok deneme.',
            'satirlar': [
              {'ciftlik': 'Şekersüt', 'hayvan': 1780, 'gunluk': 2, 'yillik': 1068000, 'fireli': 1121400, 'mevcut': 480000, 'ihtiyac': 641400, 'uretim': 0, 'disTemin': 641400},
              {'ciftlik': 'Genel toplam', 'hayvan': 2428, 'gunluk': null, 'yillik': 1, 'fireli': 1, 'mevcut': 1, 'ihtiyac': 1, 'uretim': 1, 'disTemin': -5},
            ]
          }
        ],
      },
      'besiKesim': {
        'besiOzet': {
          'basliklar': ['MEVCUT SAYI', 'KALAN'],
          'satirlar': [
            {'ad': 'FETHİYE ŞUBE', 'degerler': [561, 975]},
          ]
        },
        'kesimSonuc': [
          {'ay': '2030-01', 'ciftlik': 'Şekersüt', 'cins': 'İnek', 'tip': 'Sigortalı Kesim', 'bas': 1, 'canliKg': 500},
        ],
        'hayvanAlim': [
          {'ay': '2030-01', 'ciftlik': 'Aslım', 'cins': 'ERKEK DANA', 'bas': 53, 'kg': 19850},
        ],
        'sapKesim': [
          {'ay': '2030-01', 'ciftlik': 'Şekersüt', 'cins': 'İNEK', 'tip': 'YAĞSIZ', 'bas': 2, 'karkasKg': 410, 'tutar': 130000, 'maliyet': 22000, 'alimMaliyet': 20000, 'kazanc': 108000},
        ],
        'kesimFiyat': [
          {'sayfa': '2030', 'hafta': '1.HAFTA', 'aralik': '30.12.2029 - 05.01.2030', 'kalem': 'Dana Kesim Fiyatı (Yağlı)', 'yeni': 550, 'onceki': 530},
        ],
        'tartim': [
          {'ciftlik': 'Aslım', 'grup': 'ASLIM GENEL', 'tarih': '2030-02-16', 'bas': 371, 'ortKg': 371.5, 'gcaa': 0.442, 'giris': '2029-12-17'},
        ],
      },
      'analizler': {
        'su': [
          {'isletme': 'Şekersüt', 'tarih': '2030-02-23', 'raporTarihi': '2030-02-25', 'raporNo': 'D-1', 'parametreler': ['Koliform bakteri', 'E. coli'], 'uygunDegil': 3},
          {'isletme': 'Şekersüt', 'tarih': '2029-02-23', 'raporTarihi': '2029-02-25', 'raporNo': 'D-0', 'parametreler': ['E. coli'], 'uygunDegil': 0},
          {'isletme': 'Pan-Gev', 'tarih': '2030-02-23', 'raporTarihi': '2030-02-25', 'raporNo': 'D-2', 'parametreler': ['E. coli'], 'uygunDegil': 0},
        ],
        'toprak': [
          {'tarih': '2029-10-18', 'ciftlik': 'Aslım', 'parsel': 'PARSEL 4', 'degerler': [
            {'ad': 'Fosfor (P₂O₅)', 'deger': 3.89, 'birim': 'kg/da', 'degerlendirme': 'AZ'},
          ]},
        ],
        'okunamadi': <String>[],
      },
      'satislar': {
        'tmoBugday': [
          {'tarih': '2030-08-12', 'kg': 29660, 'tutar': 496805},
        ],
      },
      'motorin': {
        'tuketim': [
          {'ay': '2030-01', 'ciftlik': 'Şekersüt', 'makine': 'NEW HOLLAND T7', 'litre': 200, 'kayit': 2, 'sayacMin': 5100, 'sayacMax': 5130},
          {'ay': '2030-01', 'ciftlik': 'Şekersüt', 'makine': 'Plakalı araçlar', 'litre': 60, 'kayit': 1, 'sayacMin': null, 'sayacMax': null},
        ],
        'tankGelen': [
          {'ay': '2030-01', 'ciftlik': 'Şekersüt', 'litre': 3500},
        ],
      },
      'duranVarlik': [
        {'dosya': 'Duran varlık listesi.xlsx', 'tarih': '2030-01-01', 'satirSayisi': 2, 'siniflar': [
          {'sinif': 'Taşıtlar', 'adet': 1, 'maliyet': 1200000, 'net': 400000},
        ], 'makineler': [
          {'tanim': 'JOHN DEERE TRAKTÖR 6120', 'sinif': 'Taşıtlar', 'tarih': '2019-03-01', 'maliyet': 1200000, 'net': 400000, 'yer': ''},
        ], 'sayfalar': [
          {'ad': 'Sayfa1', 'durum': '2 kayıt'},
        ]},
      ],
      'sutKontrol': {
        'sayfa': '2030 YILI SÜT ORTALAMASI',
        'satirlar': [
          {'blok': 'Tüm çiftlikler', 'gosterge': 'Toplam Sağmal İnek', 'aylar': [519, 489, 538, 721, null, null, null, null, null, null, null, null], 'ortalama': 567, 'toplam': null},
          {'blok': 'Şekersüt', 'gosterge': 'Antibiyotikli Süt Miktarı', 'aylar': [554, 447, 604, 580, null, null, null, null, null, null, null, null], 'ortalama': 546, 'toplam': 2185},
        ]
      },
      'oranlar': {
        'yil': '2030',
        'satirlar': [
          {'ay': 1, 'dogum': 6.14, 'olum012': 0.46, 'olum12': 0.15},
          {'ay': 3, 'dogum': 7.5, 'olum012': 1.75, 'olum12': 0.4},
        ]
      },
      'butce': {'kaynak': null},
    };

void main() {
  setUp(() {
    Donem.secili.value = 2030;
    UygulamaDosyalari.guncelle({
      'ortak_kaynaklar': jsonEncode(_ornek()),
      'satis_fatura': jsonEncode({
        'aylar': [],
        'urunler': [
          {'urun': 'BUĞDAY', 'yil': 2030, 'ay': 8, 'miktar': 29660, 'tutar': 496805, 'fiyat': 16.75},
        ],
      }),
    });
  });
  tearDown(() {
    Donem.secili.value = null;
    UygulamaDosyalari.temizle();
  });

  test('ortak kaynaklar: dosya okunur, bölümler ve listeler ayrılır', () {
    final v = OrtakKaynaklar.yukle()!;
    expect(v.zaman, '2030-03-01 06:30');
    expect(v.hatalar.length, 1);
    expect(v.liste('kabaYem', 'kantar').length, 2);
    expect(v.liste('duranVarlik').length, 1);
    expect(v.bolum('olmayan'), isEmpty);
  });

  test('su analizi uyarısı: her işletmenin yalnızca en yeni raporu değerlendirilir', () {
    final u = suAnalizUyarilari();
    expect(u.length, 1);
    expect(u.first, contains('Şekersüt'));
    expect(u.first, contains('3 parametre'));
  });

  test('dosya yoksa uyarı yoktur', () {
    UygulamaDosyalari.temizle();
    expect(OrtakKaynaklar.yukle(), isNull);
    expect(suAnalizUyarilari(), isEmpty);
  });

  final ekranlar = <String, Widget>{
    'Kaba Yem Dengesi': const KabaYemEkran(),
    'Besi ve Kesim': const BesiKesimEkran(),
    'Toprak ve Su Analizleri': const AnalizlerEkran(),
    'Satışlar': const SatislarEkran(),
    'Makine Parkı ve Yakıt': const MakineParkiEkran(),
    'Süt ve Sürü Kontrol': const SutSuruKontrolEkran(),
    'Bütçe ve Hedef': const ButceEkran(),
  };
  for (final e in ekranlar.entries) {
    testWidgets('${e.key}: bütün sekmeler hatasız açılır', (t) async {
      await t.pumpWidget(MaterialApp(home: e.value));
      await t.pumpAndSettle();
      expect(find.text(e.key), findsOneWidget);
      final sekmeler = find.byType(Tab);
      for (var i = 0; i < sekmeler.evaluate().length; i++) {
        await t.tap(sekmeler.at(i));
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Kaba Yem Dengesi: dışarıdan temin gereken miktar gösterilir', (t) async {
    await t.pumpWidget(const MaterialApp(home: KabaYemEkran()));
    await t.pumpAndSettle();
    expect(find.text('641,4 ton'), findsOneWidget);
  });

  testWidgets('Süt ve Sürü Kontrol: ortancadan %30 sapan ay işaretlenir', (t) async {
    await t.pumpWidget(const MaterialApp(home: SutSuruKontrolEkran()));
    await t.pumpAndSettle();
    // Son veri ayı Nisan: 721 sağmal, diğer aylar ~520.
    expect(find.textContaining('olası veri hatası'), findsOneWidget);
  });

  testWidgets('Satışlar: fatura ve TMO tablosu aynıysa kontrol farkı sıfırdır', (t) async {
    await t.pumpWidget(const MaterialApp(home: SatislarEkran()));
    await t.pumpAndSettle();
    expect(find.text('BUĞDAY'), findsOneWidget);
    expect(find.text('0 kg'), findsOneWidget);
  });

  testWidgets('veri yoksa açıklama gösterilir', (t) async {
    UygulamaDosyalari.temizle();
    await t.pumpWidget(const MaterialApp(home: SatislarEkran()));
    await t.pumpAndSettle();
    expect(find.textContaining('henüz hazırlanmadı'), findsOneWidget);
  });
}
