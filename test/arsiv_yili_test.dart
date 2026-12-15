import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/arsiv_yili.dart';
import 'package:yonetim_raporu/servis/donem.dart';
import 'package:yonetim_raporu/servis/veri_servisi.dart';
import 'package:yonetim_raporu/veri/arsiv_yili.dart';

Map<String, dynamic> _ornek() => {
      'ok': true,
      'yil': 2030,
      'tarih': '01.01.2031 10:00',
      'sayfalar': [
        {
          'ad': 'Mali ve Maliyet',
          'satirlar': [
            ['2030', 'Ocak', 'Deneme Çiftliği', 'Mali', 'Net satışlar', 1250.5, 'TL', 'K', 'Not'],
            ['2030', 'Yıllık', 'Deneme Çiftliği', 'Mali', 'Net satışlar', 15000, 'TL', 'K', ''],
            ['2030', 'Yıllık', 'Diğer Çiftlik', 'Mali', 'Net satışlar', 9000, 'TL', 'K', ''],
          ],
        },
        {
          'ad': 'Untitled',
          'satirlar': [
            ['2030', 'Mart', 'Deneme Çiftliği', 'Süt', 'Süt verimi', 27.4, 'L/baş/gün', 'K', ''],
            ['2030', '', 'Deneme Çiftliği', 'Bilinmeyen konu', 'Bir gösterge', 'metin', '', 'K', ''],
            ['2030', 'Mart', '', 'Süt', 'Alanı boş', 1, '', 'K', ''],
          ],
        },
        {'ad': 'Ziraat', 'satirlar': <Object>[]},
      ],
    };

void main() {
  test('arşiv yılı: sayfa ve konuya göre bölümlere ayrılır, kayıt kaybolmaz', () {
    final a = ArsivYili.json(_ornek());
    expect(a.yil, 2030);
    expect(a.kayitSayisi, 5); // alanı boş satır alınmaz
    final mali = a.bolumler.firstWhere((b) => b.tanim.ad == 'Mali ve maliyet');
    expect(mali.kayitlar.length, 3);
    expect(mali.tanim.sekme, 3);
    final sut = a.bolumler.firstWhere((b) => b.tanim.ad == 'Süt ve süt kalitesi');
    expect(sut.kayitlar.single.sayi, 27.4);
    expect(sut.tanim.sekme, 0);
    final diger = a.bolumler.firstWhere((b) => b.tanim.ad == arsivDigerBolum);
    expect(diger.kayitlar.single.gosterge, 'Bir gösterge');
    expect(a.bolumler.firstWhere((b) => b.tanim.ad == 'Ziraat').kayitlar, isEmpty);
  });

  test('arşiv yılı: dönem sırası ve varsayılan dönem', () {
    final a = ArsivYili.json(_ornek());
    final mali = a.bolumler.firstWhere((b) => b.tanim.ad == 'Mali ve maliyet');
    expect(mali.donemler, ['Ocak', 'Yıllık']);
    expect(mali.varsayilanDonem, 'Yıllık');
    expect(mali.suz(donem: 'Yıllık', alan: 'Diğer Çiftlik').single.sayi, 9000);
    final diger = a.bolumler.firstWhere((b) => b.tanim.ad == arsivDigerBolum);
    expect(diger.donemler, [arsivDonemsizEtiket]);
    expect(bolumBul('Untitled', 'Kâr/zarar'), 'Mali ve maliyet');
    expect(bolumBul('Rasyon ve Yem', 'Maliyet'), 'Rasyon ve yem');
  });

  test('dönem: 2025 arşiv yılıdır, çalışma yılları listesinde değildir', () {
    expect(Donem.arsivYillari, [2025]);
    expect(Donem.yillar.contains(2025), isFalse);
    expect(Donem.secilebilirYillar.first, 2025);
    Donem.secili.value = 2025;
    expect(Donem.arsivYili, isTrue);
    Donem.secili.value = 2026;
    expect(Donem.arsivYili, isFalse);
    Donem.secili.value = null;
  });

  testWidgets('arşiv yılı sekmesi: kaynağı olmayan bölümde "kaynağı yok" yazar', (t) async {
    VeriDeposu.ben.arsivYillari[2030] = ArsivYili.json(_ornek());
    Future<void> ac(int sekme) => t.pumpWidget(MaterialApp(home: Scaffold(body: ArsivYiliSekme(yil: 2030, sekme: sekme))));

    await ac(2);
    expect(find.text('Ziraat'), findsOneWidget);
    expect(find.text('2030 kaynağı yok.'), findsOneWidget);

    await ac(3);
    expect(find.text('Mali ve maliyet'), findsOneWidget);
    await t.tap(find.text('Mali ve maliyet'));
    await t.pumpAndSettle();
    expect(find.text('Net satışlar'), findsNWidgets(2)); // yıllık dönemde iki çiftlik
    await t.tap(find.text('Diğer Çiftlik').first);
    await t.pumpAndSettle();
    expect(find.text('Net satışlar'), findsOneWidget);

    await ac(4);
    expect(find.text('Asistan'), findsOneWidget);
    VeriDeposu.ben.arsivYillari.remove(2030);
  });
}
