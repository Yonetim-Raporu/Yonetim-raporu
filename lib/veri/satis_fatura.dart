import 'dart:convert';

import 'ciftlik_rapor.dart';
import 'dosyalar.dart';
import 'uretim_karlilik.dart';

/// Süt satış faturalarından (ÇİFTLİKLER SATIŞ › SÜT SATIŞI, e-fatura PDF) bir işletme-ayın özeti.
/// Sunucu üretir (SatisFatura.gs); alıcı bilgisi içermez.
class SutSatisAy {
  const SutSatisAy({
    required this.ciftlik,
    required this.yil,
    required this.ay,
    required this.litre,
    required this.fiyat,
    required this.bazFiyat,
    required this.farkFiyat,
    required this.gun,
    required this.gunSayisi,
    required this.kesin,
    this.tutar,
  });

  final String ciftlik;
  final int yil, ay, gun, gunSayisi;
  final double litre, farkFiyat;
  final double? fiyat, bazFiyat;

  /// Ayın faturalarının ara toplamı (KDV hariç).
  final double? tutar;

  /// Teslim faturaları ayın her gününü kapsıyor (fiyat kesin); değilse teslim ortalaması + fark birim fiyatı.
  final bool kesin;

  factory SutSatisAy.json(Map<String, dynamic> j) {
    double? d(Object? x) => x is num ? x.toDouble() : null;
    return SutSatisAy(
      ciftlik: '${j['ciftlik']}',
      yil: (j['yil'] as num).toInt(),
      ay: (j['ay'] as num).toInt(),
      litre: d(j['litre']) ?? 0,
      fiyat: d(j['fiyat']),
      bazFiyat: d(j['bazFiyat']),
      farkFiyat: d(j['farkFiyat']) ?? 0,
      gun: (j['gun'] as num?)?.toInt() ?? 0,
      gunSayisi: (j['gunSayisi'] as num?)?.toInt() ?? 30,
      kesin: j['kesin'] == true,
      tutar: d(j['tutar']),
    );
  }
}

/// Süt dışı bir ürünün (buğday, yonca, patates, hurda …) bir aylık satışı; faturada tarla / işletme yazmadığı için ürün bazında.
class UrunSatisAy {
  const UrunSatisAy({required this.urun, required this.yil, required this.ay, required this.miktar, required this.tutar, required this.fiyat});
  final String urun;
  final int yil, ay;

  /// kg
  final double miktar, tutar;

  /// ₺/kg
  final double? fiyat;

  factory UrunSatisAy.json(Map<String, dynamic> j) => UrunSatisAy(
        urun: '${j['urun']}',
        yil: (j['yil'] as num).toInt(),
        ay: (j['ay'] as num).toInt(),
        miktar: (j['miktar'] as num?)?.toDouble() ?? 0,
        tutar: (j['tutar'] as num?)?.toDouble() ?? 0,
        fiyat: (j['fiyat'] as num?)?.toDouble(),
      );
}

class SutSatisFaturalari {
  const SutSatisFaturalari(this.aylar, {this.okunamadi = 0, this.urunler = const [], this.okunamadiUrun = 0});
  final List<SutSatisAy> aylar;
  final int okunamadi;
  final List<UrunSatisAy> urunler;
  final int okunamadiUrun;

  static String? _sonMetin;
  static SutSatisFaturalari? _son;

  /// Dosya değişmedikçe önceki çözümleme kullanılır.
  static SutSatisFaturalari? yukle() {
    final m = UygulamaDosyalari.metin('satis_fatura');
    if (m == null) return null;
    if (identical(m, _sonMetin)) return _son;
    _sonMetin = m;
    return _son = _coz(m);
  }

  static SutSatisFaturalari? _coz(String m) {
    try {
      final j = jsonDecode(m) as Map<String, dynamic>;
      return SutSatisFaturalari([
        for (final x in (j['aylar'] as List? ?? const []))
          if (x is Map<String, dynamic> && x['fiyat'] is num) SutSatisAy.json(x),
      ],
          okunamadi: (j['okunamadi'] as num?)?.toInt() ?? 0,
          urunler: [
            for (final x in (j['urunler'] as List? ?? const []))
              if (x is Map<String, dynamic>) UrunSatisAy.json(x),
          ],
          okunamadiUrun: (j['okunamadiUrun'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return null;
    }
  }

  /// Çiftliğin en yeni [n] ayı (yeniden eskiye).
  List<SutSatisAy> sonAylar(String ciftlik, {int n = 3}) {
    final l = [for (final a in aylar) if (a.ciftlik == ciftlik) a]..sort((a, b) => (b.yil * 12 + b.ay).compareTo(a.yil * 12 + a.ay));
    return l.take(n).toList();
  }

  /// Ürün adları (alfabetik) ve her ürünün en yeni [n] ayı (yeniden eskiye).
  Map<String, List<UrunSatisAy>> sonUrunAylari({int n = 3}) {
    final m = <String, List<UrunSatisAy>>{};
    for (final u in urunler) {
      (m[u.urun] ??= []).add(u);
    }
    final adlar = m.keys.toList()..sort();
    return {
      for (final a in adlar)
        a: (m[a]!..sort((x, y) => (y.yil * 12 + y.ay).compareTo(x.yil * 12 + x.ay))).take(n).toList(),
    };
  }
}

/// Bir ürünün bir yıldaki fatura toplamı (Ürün Takibi'nde kesinleşmiş satış olarak gösterilir).
class UrunFaturaYili {
  const UrunFaturaYili(this.miktar, this.tutar, this.ilkAy, this.sonAy);
  final double miktar, tutar;
  final int ilkAy, sonAy;
  double? get fiyat => miktar > 0 ? tutar / miktar : null;
}

extension UrunFaturaYiliBul on SutSatisFaturalari {
  /// [urun] Ürün Takibi'ndeki ad (ör. "Buğday"); faturadaki ad aynı kuralla eşleştirilir.
  UrunFaturaYili? urunYili(String urun, int yil) {
    final l = [for (final u in urunler) if (u.yil == yil && TarimsalUretim.urunAdi(u.urun) == urun) u];
    if (l.isEmpty) return null;
    final aylar = l.map((u) => u.ay).toList()..sort();
    return UrunFaturaYili(l.fold(0, (a, u) => a + u.miktar), l.fold(0, (a, u) => a + u.tutar), aylar.first, aylar.last);
  }
}

/// Uygulamadaki çiftlik adı → muhasebe birim maliyet ürünü.
const kSutFaturaUrun = {'Şekersüt': kSekersut, 'Pan-Gev': kPangev};
