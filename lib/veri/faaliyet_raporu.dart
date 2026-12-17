// Aylık "ÇİFTLİKLER <AY> <YIL> FAALİYET RAPORU" belgelerinin özeti (17.12.2026): sunucu, ortak drive
// "HAYVANCILIK AYLIK RAPORLAR › FAALİYET RAPORLARI" klasöründeki belgeleri okuyup faaliyet_raporu.json'a çiftlik ×
// ay bazında doğum, ölüm, kesim, sağılan ortalama hayvan ve süt miktarlarını yazar. KVKK: kişi bilgisi yoktur.
import 'dart:convert';

import 'dosyalar.dart';

class FaaliyetAyi {
  const FaaliyetAyi(this.yil, this.ay, this.dosya, this.ciftlikler);
  final int yil, ay;
  final String dosya;

  /// Çiftlik → alan (dogum, olum, kesimNormal, kesimZorunlu, kesimInekDuve, sagilanOrt, uretilenSut, satilanSut) → sayı.
  final Map<String, Map<String, double>> ciftlikler;
}

class FaaliyetRaporu {
  const FaaliyetRaporu(this.aylar);
  final List<FaaliyetAyi> aylar;

  static String? _sonMetin;
  static FaaliyetRaporu? _son;

  static FaaliyetRaporu? yukle() {
    final m = UygulamaDosyalari.metin('faaliyet_raporu');
    if (m == null) return null;
    if (identical(m, _sonMetin) && _son != null) return _son;
    final o = FaaliyetRaporu.json(jsonDecode(m));
    _sonMetin = m;
    _son = o;
    return o;
  }

  factory FaaliyetRaporu.json(Object? j) {
    final l = <FaaliyetAyi>[];
    if (j is Map && j['aylar'] is List) {
      for (final a in j['aylar'] as List) {
        if (a is! Map || a['yil'] is! num || a['ay'] is! num) continue;
        final c = <String, Map<String, double>>{};
        if (a['ciftlikler'] is Map) {
          for (final e in (a['ciftlikler'] as Map).entries) {
            if (e.value is! Map) continue;
            c['${e.key}'] = {
              for (final x in (e.value as Map).entries)
                if (x.value is num) '${x.key}': (x.value as num).toDouble(),
            };
          }
        }
        l.add(FaaliyetAyi((a['yil'] as num).toInt(), (a['ay'] as num).toInt(), '${a['dosya'] ?? ''}', c));
      }
    }
    return FaaliyetRaporu(l);
  }
}
