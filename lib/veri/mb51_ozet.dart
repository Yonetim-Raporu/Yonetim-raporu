// SAP MB51 (malzeme hareketleri) aylık özeti: sunucu, MB51 dökümünü okurken yem (malzeme kodu 11…) ve canlı hayvan
// malzemelerinin hareketlerini üretim yeri × malzeme × ay × hareket türü toplamı olarak mb51_ozet.json'a yazar.
// KVKK: belge numarası, kullanıcı ve tedarikçi bilgisi yoktur; yalnızca miktar toplamları.
import 'dart:convert';

import 'dosyalar.dart';

/// Bir üretim yerinde bir malzemenin bir aydaki bir hareket türünün toplamı (giriş ölçü biriminde, işaretli:
/// giriş artı, çıkış eksi).
class Mb51Hareket {
  const Mb51Hareket(this.uretimYeri, this.kod, this.yil, this.ay, this.tur, this.miktar);
  final String uretimYeri, kod, tur;
  final int yil, ay;
  final double miktar;
}

/// SAP hareket türünün denge kalemi (SAP standart hareket türleri).
String mb51Grubu(String tur) {
  // Z09: SAP Çiftlik Rasyon Tüketim Raporu'nun hayvan başına ay sonu rasyon tüketimi kaydı (17.12.2026 tespiti).
  if (tur.trim().toUpperCase() == 'Z09') return 'Tüketim';
  final n = int.tryParse(tur.trim());
  if (n == null) return 'Diğer hareket';
  if (n >= 101 && n <= 199) return 'Mal girişi (satın alma)';
  if (n >= 201 && n <= 299) return 'Tüketim';
  if (n >= 301 && n <= 499) return 'Nakil / transfer';
  if (n >= 551 && n <= 556) return 'Hurda / imha';
  if (n >= 501 && n <= 599) return 'Diğer giriş';
  if (n >= 601 && n <= 699) return 'Satış / sevk';
  if (n >= 701 && n <= 799) return 'Sayım farkı kaydı';
  return 'Diğer hareket';
}

class Mb51Ozet {
  const Mb51Ozet({this.dosya = '', this.tarih, this.hareketler = const [], this.malzeme = const {}});

  final String dosya;
  final DateTime? tarih;
  final List<Mb51Hareket> hareketler;

  /// Malzeme kodu → (kısa metin, ölçü birimi).
  final Map<String, (String, String)> malzeme;

  bool get bos => hareketler.isEmpty;

  static String? _sonMetin;
  static Mb51Ozet? _son;

  /// Uygulama dosyalarından (sunucu yazmadıysa null).
  static Mb51Ozet? yukle() {
    final m = UygulamaDosyalari.metin('mb51_ozet');
    if (m == null) return null;
    if (identical(m, _sonMetin) && _son != null) return _son;
    final o = Mb51Ozet.json(jsonDecode(m));
    _sonMetin = m;
    _son = o;
    return o;
  }

  factory Mb51Ozet.json(Object? j) {
    if (j is! Map) return const Mb51Ozet();
    final h = <Mb51Hareket>[];
    for (final r in (j['hareketler'] is List ? j['hareketler'] as List : const [])) {
      if (r is! List || r.length < 5) continue;
      final ay = '${r[2]}'.split('-');
      final y = int.tryParse(ay.first), a = ay.length > 1 ? int.tryParse(ay[1]) : null;
      final m = r[4] is num ? (r[4] as num).toDouble() : double.tryParse('${r[4]}');
      if (y == null || a == null || m == null) continue;
      h.add(Mb51Hareket('${r[0]}', '${r[1]}', y, a, '${r[3]}', m));
    }
    final mz = <String, (String, String)>{};
    if (j['malzeme'] is Map) {
      for (final e in (j['malzeme'] as Map).entries) {
        final v = e.value;
        if (v is List && v.length >= 2) mz['${e.key}'] = ('${v[0]}', '${v[1]}');
      }
    }
    return Mb51Ozet(dosya: '${j['dosya'] ?? ''}', tarih: DateTime.tryParse('${j['tarih'] ?? ''}'), hareketler: h, malzeme: mz);
  }
}
