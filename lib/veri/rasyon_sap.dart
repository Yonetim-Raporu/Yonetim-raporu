// SAP Çiftlik Rasyon Tüketim Raporu aylık özeti (17.12.2026): sunucu, "01 – Rasyon ve Yem" klasöründeki aylık
// dökümleri okuyup rasyon_sap.json'a üretim yeri × ay için farklı hayvan sayısını (maliyet tipi ve cins kırılımıyla)
// yazar. Rapor besi, düve ve buzağı gruplarını kapsar; sağmal inek rasyonu hayvan başına işlenmez.
// KVKK: hayvan partileri yalnızca sayılır; belge, sipariş ve kişi bilgisi yoktur.
import 'dart:convert';

import 'dosyalar.dart';

class RasyonSapGrubu {
  const RasyonSapGrubu(this.uretimYeri, this.yil, this.ay, this.maliyetTipi, this.cins, this.hayvan);
  final String uretimYeri, maliyetTipi, cins;
  final int yil, ay, hayvan;
}

class RasyonSap {
  const RasyonSap({this.dosyalar = const [], this.gruplar = const [], this.hayvan = const {}});

  final List<String> dosyalar;
  final List<RasyonSapGrubu> gruplar;

  /// "üretim yeri|yıl|ay" → farklı hayvan sayısı.
  final Map<String, int> hayvan;

  static String? _sonMetin;
  static RasyonSap? _son;

  static RasyonSap? yukle() {
    final m = UygulamaDosyalari.metin('rasyon_sap');
    if (m == null) return null;
    if (identical(m, _sonMetin) && _son != null) return _son;
    final o = RasyonSap.json(jsonDecode(m));
    _sonMetin = m;
    _son = o;
    return o;
  }

  static (int, int)? _ay(Object? x) {
    final p = '$x'.split('-');
    final y = int.tryParse(p.first), a = p.length > 1 ? int.tryParse(p[1]) : null;
    return y == null || a == null ? null : (y, a);
  }

  factory RasyonSap.json(Object? j) {
    if (j is! Map) return const RasyonSap();
    final h = <String, int>{};
    for (final r in (j['hayvan'] is List ? j['hayvan'] as List : const [])) {
      if (r is! List || r.length < 3 || r[2] is! num) continue;
      final a = _ay(r[1]);
      if (a != null) h['${r[0]}|${a.$1}|${a.$2}'] = (r[2] as num).toInt();
    }
    final g = <RasyonSapGrubu>[];
    for (final r in (j['grup'] is List ? j['grup'] as List : const [])) {
      if (r is! List || r.length < 5 || r[4] is! num) continue;
      final a = _ay(r[1]);
      if (a != null) g.add(RasyonSapGrubu('${r[0]}', a.$1, a.$2, '${r[2]}', '${r[3]}', (r[4] as num).toInt()));
    }
    return RasyonSap(dosyalar: [for (final x in (j['dosyalar'] is List ? j['dosyalar'] as List : const [])) '$x'], gruplar: g, hayvan: h);
  }
}
