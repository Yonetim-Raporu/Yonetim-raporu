import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/ekranlar/hedef_karar.dart';
import 'package:yonetim_raporu/veri/degerlendirme.dart';
import 'package:yonetim_raporu/veri/gelisim.dart';
import 'package:yonetim_raporu/veri/kritik.dart';
import 'package:yonetim_raporu/veri/strateji.dart';

GelisimKaydi _k(String tur, String konu, {String durum = 'Açık', DateTime? takip, String etiket = ''}) => GelisimKaydi(
    satir: 1, tarih: DateTime(2026, 12, 1), tur: tur, konu: konu, aciklama: '', durum: durum, sonuc: '', etiket: etiket, takip: takip);

void main() {
  test('hedefler: sapmada olan üstte, reddedilen yok', () {
    final l = hedefSatirlari([
      _k(stratejiHedef, 'Antibiyotikli süt', etiket: 'Gösterge=ant; Hedef=3'),
      _k(stratejiHedef, 'Reddedilen', durum: 'Reddedildi'),
      _k(stratejiGozlem, 'Gözlem'),
    ], const [Olcum('ant', 'Antibiyotikli süt', 5, '%', dusukIyi: true)], const KritikSonuc([
      KGosterge(ad: 'Ölüm oranı', siklik: '', kaynak: '', deger: '%1', alt: '', durum: KDurum.hedefte, hedef: 2, birim: '%'),
      KGosterge(ad: 'Hedefsiz', siklik: '', kaynak: '', deger: '1', alt: '', durum: KDurum.uyari),
    ], []));
    expect(l.map((x) => x.baslik), ['Antibiyotikli süt', 'Ölüm oranı']);
    expect(l.first.durum, 'Sapmada');
  });

  test('kararlar: gecikmiş üstte', () {
    final l = kararSatirlari([
      _k(stratejiKarar, 'Zamanında', takip: DateTime(2027, 1, 10)),
      _k(stratejiKarar, 'Geciken', takip: DateTime(2026, 12, 1)),
      _k(stratejiKarar, 'Kapalı', durum: 'Tamamlandı', takip: DateTime(2026, 11, 1)),
    ], [
      YonetimKarari(id: '1', ciftlik: 'Şekersüt', gosterge: 'Yem', yil: 2026, ay: 11, baslik: 'Yem sapması', karar: 'Rasyon gözden geçirilecek', kontrol: DateTime(2026, 12, 30)),
    ], DateTime(2026, 12, 22));
    expect(l.first.baslik, 'Geciken');
    expect(l.first.durum, 'Gecikmiş');
    expect(l.last.baslik, 'Kapalı');
    expect(l.length, 4);
  });
}
