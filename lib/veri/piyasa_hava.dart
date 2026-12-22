import 'dart:convert';

import 'dosyalar.dart';
import 'ortak_kaynaklar.dart' show haritalar, metinAl, sayiAl;

/// Piyasa, hava durumu ve kurum duyuruları (sunucu: PiyasaHava.gs → piyasa_hava.json; 17.12.2026 kararı).
/// Bölümler: hava, borsa, hayvancilik, girdi, duyurular. Kaynak tablo kamuya açık bilgiler içerir; kişisel veri yoktur.
class PiyasaHava {
  PiyasaHava._(this._j);
  final Map<String, dynamic> _j;

  static String? _sonMetin;
  static PiyasaHava? _son;

  static PiyasaHava? yukle() {
    final m = UygulamaDosyalari.metin('piyasa_hava');
    if (m == null) return null;
    if (identical(m, _sonMetin)) return _son;
    PiyasaHava? o;
    try {
      final j = jsonDecode(m);
      o = j is Map<String, dynamic> ? PiyasaHava._(j) : null;
    } catch (_) {
      o = null;
    }
    _sonMetin = m;
    _son = o;
    return o;
  }

  /// Sunucunun son okuma zamanı ("2026-12-17 20:15").
  String get zaman => '${_j['zaman'] ?? ''}'.replaceFirst('T', ' ');

  List<String> get hatalar => [for (final h in (_j['hatalar'] as List? ?? const [])) '$h'];

  List<HavaTahmini> get hava => [for (final x in haritalar(_j['hava'])) HavaTahmini._(x)];
  List<BorsaFiyati> get borsa => [for (final x in haritalar(_j['borsa'])) BorsaFiyati._(x)];
  List<FiyatKaydi> get hayvancilik => [for (final x in haritalar(_j['hayvancilik'])) FiyatKaydi._(x)];
  List<FiyatKaydi> get girdi => [for (final x in haritalar(_j['girdi'])) FiyatKaydi._(x)];
  List<Duyuru> get duyurular => [for (final x in haritalar(_j['duyurular'])) Duyuru._(x)];
  List<DonemFiyati> get gecmis => [for (final x in haritalar(_j['gecmis'])) DonemFiyati._(x)];
}

/// Konya Ticaret Borsası aylık / yıllık bülten ortalaması (sayfa "Borsa Aylık Ortalamalar"; 22.12.2026).
/// Dönem "2025" (yıllık) veya "Kasım 2026" (aylık); ortalama işlem miktarına göre ağırlıklıdır.
class DonemFiyati {
  DonemFiyati._(Map<String, dynamic> x)
      : donem = metinAl(x['donem']),
        tur = metinAl(x['tur']),
        urun = metinAl(x['urun']),
        birim = metinAl(x['birim']),
        enAz = sayiAl(x['enAz']),
        enCok = sayiAl(x['enCok']),
        ortalama = sayiAl(x['ortalama']),
        miktar = sayiAl(x['miktar']),
        degisim = sayiAl(x['degisim']);
  final String donem, tur, urun, birim;
  final double? enAz, enCok, ortalama, miktar, degisim;
  bool get yillik => tur.toLowerCase().startsWith('yıl');
}

/// "Önemli risk yok" dışındaki risk değerlendirmeleri uyarı sayılır.
bool riskVar(String risk) {
  final r = risk.trim().toLowerCase();
  return r.isNotEmpty && !r.startsWith('önemli risk yok') && !r.startsWith('risk yok');
}

class HavaTahmini {
  HavaTahmini._(Map<String, dynamic> x)
      : tarih = metinAl(x['tarih']),
        gun = metinAl(x['gun']),
        bolge = metinAl(x['bolge']),
        enDusuk = sayiAl(x['enDusuk']),
        enYuksek = sayiAl(x['enYuksek']),
        yagis = sayiAl(x['yagis']),
        olasilik = sayiAl(x['olasilik']),
        ruzgar = sayiAl(x['ruzgar']),
        hamle = sayiAl(x['hamle']),
        risk = metinAl(x['risk']),
        kaynak = metinAl(x['kaynak']);
  final String tarih, gun, bolge, risk, kaynak;
  final double? enDusuk, enYuksek, yagis, olasilik, ruzgar, hamle;
  bool get riskli => riskVar(risk);
}

class BorsaFiyati {
  BorsaFiyati._(Map<String, dynamic> x)
      : tarih = metinAl(x['tarih']),
        gun = metinAl(x['gun']),
        borsa = metinAl(x['borsa']),
        urun = metinAl(x['urun']),
        enAz = sayiAl(x['enAz']),
        enCok = sayiAl(x['enCok']),
        ortalama = sayiAl(x['ortalama']),
        miktar = sayiAl(x['miktar']);
  final String tarih, gun, borsa, urun;
  final double? enAz, enCok, ortalama, miktar;
}

/// Hayvancılık ve girdi fiyatları: tarih, kalem, değer, birim, kurum, önceki değere göre değişim (%).
class FiyatKaydi {
  FiyatKaydi._(Map<String, dynamic> x)
      : tarih = metinAl(x['tarih']),
        gun = metinAl(x['gun']),
        kalem = metinAl(x['kalem']),
        deger = sayiAl(x['deger']),
        birim = metinAl(x['birim']),
        kurum = metinAl(x['kurum']),
        degisim = sayiAl(x['degisim']),
        kaynak = metinAl(x['kaynak']);
  final String tarih, gun, kalem, birim, kurum, kaynak;
  final double? deger, degisim;
}

class Duyuru {
  Duyuru._(Map<String, dynamic> x)
      : tarih = metinAl(x['tarih']),
        gun = metinAl(x['gun']),
        konu = metinAl(x['konu']),
        kurum = metinAl(x['kurum']),
        ozet = metinAl(x['ozet']),
        sonTarih = metinAl(x['sonTarih']),
        onem = metinAl(x['onem']),
        baglanti = metinAl(x['baglanti']);
  final String tarih, gun, konu, kurum, ozet, sonTarih, onem, baglanti;
}

/// Gruplar: anahtar → tarihe göre (yeniden eskiye) sıralı kayıtlar; gruplar en yeni kayda göre sıralanır.
List<(String, List<T>)> grupla<T>(Iterable<T> l, String Function(T) anahtar, String Function(T) gun) {
  final m = <String, List<T>>{};
  for (final x in l) {
    m.putIfAbsent(anahtar(x), () => []).add(x);
  }
  final g = [for (final e in m.entries) (e.key, e.value..sort((a, b) => gun(b).compareTo(gun(a))))];
  g.sort((a, b) {
    final c = gun(b.$2.first).compareTo(gun(a.$2.first));
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return g;
}

/// İki değer arasındaki yüzde değişim (önceki 0 veya yoksa null).
double? yuzdeDegisim(double? yeni, double? onceki) =>
    yeni == null || onceki == null || onceki == 0 ? null : (yeni - onceki) / onceki * 100;
