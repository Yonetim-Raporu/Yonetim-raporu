// Sentetik veri: Sistem Yönetimi (Zamanlanmış İşler, Kaynak Ayarları) sunucu cevaplarının okunması.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/sistem.dart';

void main() {
  test('zamanlanmış işler ve uyarı', () {
    final v = ZamanliIsler.json({
      'saat': '2026-12-15T11:00:00',
      'isler': [
        {'anahtar': 'hazir', 'ad': 'Kaynak eşitleme', 'zaman': 'Saatte bir', 'aciklama': '', 'acik': true, 'kuyrukta': false,
          'kayitlar': [{'zaman': '2026-12-15T10:00:05', 'sure': 40, 'durum': 'tamam', 'mesaj': 'Rapor güncel.', 'elle': false}]},
        {'anahtar': 'suru', 'ad': 'Sürü Envanteri', 'zaman': 'Her gün 05:15', 'aciklama': '', 'acik': true,
          'kayitlar': [{'zaman': '2026-12-15T05:15:00', 'sure': 3, 'durum': 'hata', 'mesaj': 'Klasör açılamadı', 'elle': false}]},
        {'anahtar': 'km', 'ad': 'Kaynak Merkezi', 'zaman': 'Her gün 05:30', 'acik': true,
          'kayitlar': [{'zaman': '2026-12-13T05:30:00', 'sure': 90, 'durum': 'tamam', 'mesaj': ''}]},
        {'anahtar': 'ozet', 'ad': 'Özet takibi', 'zaman': 'Dakikada bir', 'acik': false, 'kayitlar': []},
      ],
      'claude': [{'ad': 'Mali', 'zaman': '07:41', 'ne': 'x', 'durum': 'y'}],
    });
    expect(v.isler.length, 4);
    expect(v.isler[0].son!.sure, 40);
    expect(v.isler[0].uyari(v.saat), isFalse);
    expect(v.isler[1].uyari(v.saat), isTrue); // hata
    expect(v.isler[2].uyari(v.saat), isTrue); // 26 saatten uzun süredir çalışmadı
    expect(v.isler[3].uyari(v.saat), isFalse); // kapalı iş uyarı vermez
    expect(v.claude.single.ad, 'Mali');
  });

  test('kaynak ayarları', () {
    final l = kaynakAyarlari({
      'kaynaklar': [
        {'anahtar': 'suruEnvanteri', 'ad': 'Sürü Envanteri klasörü', 'bolum': 'Hayvancılık', 'tur': 'klasor', 'id': 'abc',
          'dosyaAdi': '11 - Sürü Envanteri', 'erisim': true, 'sorunlar': [], 'degisti': false},
        {'anahtar': 'bilgiBankasi', 'ad': 'Bilgi Bankası', 'bolum': 'Arşiv', 'tur': 'tablo', 'id': 'def',
          'erisim': true, 'sorunlar': ['Beklenen sayfa bulunamadı: Veriler.'], 'degisti': true},
      ]
    });
    expect(l.first.klasor, isTrue);
    expect(l.first.baglanti, 'https://drive.google.com/drive/folders/abc');
    expect(l.first.sorunlu, isFalse);
    expect(l.last.sorunlu, isTrue);
    expect(l.last.turAdi, 'Google E-Tablo');
  });
}
