import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ortak_kaynaklar.dart';

void main() {
  test('Toprak analizi parsel anahtarı harita adıyla eşleşir', () {
    expect(ToprakAnalizi.parselAnahtari('PARSEL 4'), '4');
    expect(ToprakAnalizi.parselAnahtari('Parsel 4'), '4');
    expect(ToprakAnalizi.parselAnahtari('SOL 1'), 'SOL1');
    expect(ToprakAnalizi.parselAnahtari('Sol-1'), 'SOL1');
    expect(ToprakAnalizi.parselAnahtari('Pivot 4') == ToprakAnalizi.parselAnahtari('Parsel 4'), isFalse);
  });
}
