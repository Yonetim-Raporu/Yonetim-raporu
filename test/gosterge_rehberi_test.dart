import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/gosterge_rehberi.dart';
import 'package:yonetim_raporu/veri/kritik.dart';
import 'package:yonetim_raporu/veri/strateji.dart';

void main() {
  final kritik = KritikSonuc(const [
    KGosterge(ad: 'Satılamayan süt', siklik: 'Haftalık', kaynak: 'Hayvan_Günlük', deger: '%8,6', alt: '', durum: KDurum.veriYok),
    KGosterge(ad: 'Süt başına yem maliyeti', siklik: 'Aylık', kaynak: 'Çiftlik Raporları', deger: '—', alt: '', durum: KDurum.veriYok),
  ], const []);
  final tum = rehberKayitlari(kritik: kritik, olcumler: const [Olcum('antibiyotik|Fethiye Şube', 'Fethiye antibiyotikli süt oranı', 8.5, '%')]);

  test('Arama Türkçe karakterden bağımsız; ortak göstergeler de listede', () {
    expect(rehberAra(tum, 'SUT BASINA').map((r) => r.ad), ['Süt başına yem maliyeti']);
    expect(tum.any((r) => r.ad == 'Süt litre maliyeti' && r.ekran == RehberEkran.veriMutabakat), isTrue);
  });

  test('Karıştırılan göstergeler ayırt edilir', () {
    final s = tum.firstWhere((r) => r.ad == 'Satılamayan süt');
    expect(karistirmaNotlari(s, tum).map((x) => x.$1), ['Fethiye antibiyotikli süt oranı']);
    final y = tum.firstWhere((r) => r.ad == 'Süt başına yem maliyeti');
    expect(karistirmaNotlari(y, tum).map((x) => x.$1), ['Süt litre maliyeti']);
  });
}
