// Sentetik veri: haftalık Kritik Göstergeler raporunun adı ve özeti.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/pdf/kritik_pdf.dart';
import 'package:yonetim_raporu/veri/kritik.dart';

void main() {
  test('hafta metni ve dosya adı (Drive\'daki önceki başlıklarla aynı düzen)', () {
    expect(kritikHaftaMetni(DateTime(2026, 12, 7)), '7-13 Aralık 2026');
    expect(kritikHaftaMetni(DateTime(2026, 11, 30)), '30 Kasım-6 Aralık 2026');
    expect(kritikHaftaMetni(DateTime(2026, 12, 28)), '28 Aralık 2026-3 Ocak 2027');
    expect(kritikDosyaAdi(DateTime(2026, 12, 14)), 'Kritik Göstergeler Raporu – 14-20 Aralık 2026.pdf');
  });

  test('özet yalnızca uyarıları alır', () {
    const s = KritikSonuc([
      KGosterge(ad: 'Satılamayan süt', siklik: '', kaynak: 'A', deger: '%4,1', alt: '520 kg', durum: KDurum.uyari),
      KGosterge(ad: 'Mastit', siklik: '', kaynak: 'B', deger: '12', alt: '', durum: KDurum.izleniyor),
    ], [
      KKontrol(ad: 'Stok denklemi', sonuc: '3 kalemde fark', durum: KDurum.uyari, aciklama: '', duzeltme: 'Sevkleri işleyin'),
    ]);
    expect(kritikOzet(s), ['Satılamayan süt: %4,1 (520 kg)', 'Stok denklemi: 3 kalemde fark']);
    expect(s.duzeltmeler, ['Sevkleri işleyin']);
  });
}
