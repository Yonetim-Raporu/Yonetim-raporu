import 'dart:convert';

import 'ciftlik_rapor.dart';
import 'dosyalar.dart';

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
  });

  final String ciftlik;
  final int yil, ay, gun, gunSayisi;
  final double litre, farkFiyat;
  final double? fiyat, bazFiyat;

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
    );
  }
}

class SutSatisFaturalari {
  const SutSatisFaturalari(this.aylar, {this.okunamadi = 0});
  final List<SutSatisAy> aylar;
  final int okunamadi;

  static SutSatisFaturalari? yukle() {
    final m = UygulamaDosyalari.metin('satis_fatura');
    if (m == null) return null;
    try {
      final j = jsonDecode(m) as Map<String, dynamic>;
      return SutSatisFaturalari([
        for (final x in (j['aylar'] as List? ?? const []))
          if (x is Map<String, dynamic> && x['fiyat'] is num) SutSatisAy.json(x),
      ], okunamadi: (j['okunamadi'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return null;
    }
  }

  /// Çiftliğin en yeni [n] ayı (yeniden eskiye).
  List<SutSatisAy> sonAylar(String ciftlik, {int n = 3}) {
    final l = [for (final a in aylar) if (a.ciftlik == ciftlik) a]..sort((a, b) => (b.yil * 12 + b.ay).compareTo(a.yil * 12 + a.ay));
    return l.take(n).toList();
  }
}

/// Uygulamadaki çiftlik adı → muhasebe birim maliyet ürünü.
const kSutFaturaUrun = {'Şekersüt': kSekersut, 'Pan-Gev': kPangev};
