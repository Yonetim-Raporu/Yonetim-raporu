import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/yil_ayikla.dart';

void main() {
  final canli = <String, dynamic>{
    'yilArsivleri': {
      '2026': {'tarih': '20.01.2027 10:00', 'deneme': false},
      '2025': {'tarih': 'x', 'deneme': true},
    },
    'surum': 'canli',
    'gunluk': [
      {'tarih': '2026-12-30', 'sut': 1},
      {'tarih': '2027-01-02', 'sut': 2},
    ],
    'tarim': [
      ['2026-11-01', 'Aslım', 'eski'],
      ['2027-01-03', 'Aslım', 'yeni'],
      ['tanım satırı'],
    ],
    'aylik': {'2026-12': 5, '2027-01': 7},
    'parselAdi': ['canlı tanım'],
  };
  final arsiv = <String, dynamic>{
    'surum': 'arsiv',
    'gunluk': [
      {'tarih': '2026-01-05', 'sut': 10},
      {'tarih': '2026-12-30', 'sut': 11},
    ],
    'tarim': [
      ['2026-02-01', 'Aslım', 'arşiv'],
    ],
    'aylik': {'2026-01': 1, '2026-12': 6},
    'parselAdi': ['arşiv tanımı'],
  };

  test('Arşiv durumları okunur; deneme arşivi kapalı yıl sayılmaz', () {
    final a = yilArsivleri(canli);
    expect(a[2026]!.deneme, isFalse);
    expect(a[2025]!.deneme, isTrue);
  });

  test('Tüm yıllar: arşivlenen yılın kayıtları arşivden, diğerleri canlıdan', () {
    final t = arsivBirlestir(canli, arsiv, 2026);
    expect(t['gunluk'], [
      {'tarih': '2027-01-02', 'sut': 2},
      {'tarih': '2026-01-05', 'sut': 10},
      {'tarih': '2026-12-30', 'sut': 11},
    ]);
    expect((t['tarim'] as List).map((r) => (r as List).last).toList(), ['yeni', 'tanım satırı', 'arşiv']);
    expect(t['aylik'], {'2027-01': 7, '2026-01': 1, '2026-12': 6});
    expect(t['parselAdi'], ['canlı tanım']);
    expect(t['surum'], 'canli');
  });

  test('Arşivdeki yılın görünümü arşivden; anlık alanlar canlıdan', () {
    final g = yilAyikla(arsivGorunumu(arsiv, canli), 2026);
    expect((g['gunluk'] as List).length, 2);
    expect(g['surum'], 'canli');
    expect(g['parselAdi'], ['arşiv tanımı']);
  });

  test('Deneme karşılaştırması bölüm bölüm kayıt sayısı verir', () {
    final k = {for (final (a, c, r) in arsivKarsilastir(canli, arsiv, 2026)) a: (c, r)};
    expect(k['gunluk'], (1, 2));
    expect(k['aylik'], (1, 2));
  });
}
