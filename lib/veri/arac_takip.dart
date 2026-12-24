// Aracım: şirket aracının km ve yakıt kaydı, görev / özel kullanım ayrımı ve yakıt tüketimi.
// Kayıtlar yalnızca telefonda tutulur; şirkete yalnızca aylık özet iletilir.

/// Gösterge fotoğrafından alınan kilometre okuması. [ozel]: bu okumadan sonraki kullanımın türü
/// (bir sonraki okumaya kadar gidilen yol bu türe yazılır).
class KmKaydi {
  const KmKaydi({required this.zaman, required this.km, this.ozel = false});
  final DateTime zaman;
  final int km;
  final bool ozel;

  Map<String, Object> json() => {'z': zaman.toIso8601String(), 'km': km, 'o': ozel};
  static KmKaydi? oku(Object? j) {
    if (j is! Map) return null;
    final z = DateTime.tryParse('${j['z']}');
    final k = j['km'];
    return z == null || k is! num ? null : KmKaydi(zaman: z, km: k.toInt(), ozel: j['o'] == true || j['o'] == 'Özel');
  }
}

/// Akaryakıt alımı (yakıt takip uygulamalarındaki gibi): tarih-saat, kilometre sayacı, litre, tutar
/// ve deponun doldurulup doldurulmadığı. Tüketim, iki "depo dolu" alım arasında hesaplanır.
class YakitKaydi {
  const YakitKaydi({required this.tarih, required this.litre, required this.tutar, this.km, this.dolu = true});
  final DateTime tarih;
  final double litre;
  final double tutar;
  final int? km;
  final bool dolu;

  double get birimFiyat => litre > 0 ? tutar / litre : 0;

  Map<String, Object> json() =>
      {'t': tarih.toIso8601String(), 'l': litre, 'tl': tutar, if (km != null) 'km': km!, 'd': dolu};
  static YakitKaydi? oku(Object? j) {
    if (j is! Map) return null;
    final t = DateTime.tryParse('${j['t']}');
    final l = j['l'], tl = j['tl'], k = j['km'];
    if (t == null || l is! num || tl is! num) return null;
    return YakitKaydi(
        tarih: t, litre: l.toDouble(), tutar: tl.toDouble(), km: k is num && k > 0 ? k.toInt() : null, dolu: j['d'] != false);
  }
}

/// Kilometre çizelgesinin bir parçası: [bas]–[son] km arası, tek bir kullanım türünde gidilen yol.
class KmParcasi {
  const KmParcasi(this.bas, this.son, this.basZaman, this.sonZaman, this.ozel);
  final int bas, son;
  final DateTime basZaman, sonZaman;
  final bool ozel;
}

/// Km okumaları ve yakıt alımlarındaki sayaç değerlerinden çizelge. Yakıt alımı türü değiştirmez;
/// yol, son km okumasında seçilen türe yazılır.
List<KmParcasi> kmParcalari(List<KmKaydi> km, List<YakitKaydi> yakit) {
  final n = <(DateTime, int, bool?)>[
    for (final k in km) (k.zaman, k.km, k.ozel),
    for (final y in yakit)
      if (y.km != null) (y.tarih, y.km!, null),
  ]..sort((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
  final l = <KmParcasi>[];
  var ozel = false;
  for (var i = 0; i < n.length; i++) {
    if (n[i].$3 != null) ozel = n[i].$3!;
    if (i + 1 < n.length && n[i + 1].$2 > n[i].$2) l.add(KmParcasi(n[i].$2, n[i + 1].$2, n[i].$1, n[i + 1].$1, ozel));
  }
  return l;
}

/// İki "depo dolu" alım arasındaki dönem: gidilen yol, yakılan yakıt, tüketim ve görev / özel ayrımı.
class YakitAraligi {
  const YakitAraligi(
      {required this.son, required this.basKm, required this.litre, required this.tutar, required this.gorevKm, required this.ozelKm});
  final YakitKaydi son;
  final int basKm;
  final double litre, tutar, gorevKm, ozelKm;
  int get km => son.km! - basKm;
  double get tuketim100 => km > 0 ? litre / km * 100 : 0;
  double get ozelOran => gorevKm + ozelKm > 0 ? ozelKm / (gorevKm + ozelKm) : 0;
  double get kmMaliyet => km > 0 ? tutar / km : 0;
}

List<YakitAraligi> yakitAraliklari(List<KmKaydi> km, List<YakitKaydi> yakit) {
  final s = yakit.where((y) => y.km != null).toList()
    ..sort((a, b) {
      final c = a.km!.compareTo(b.km!);
      return c != 0 ? c : a.tarih.compareTo(b.tarih);
    });
  final p = kmParcalari(km, yakit);
  final l = <YakitAraligi>[];
  int? onceki; // son "depo dolu" alımın sırası
  for (var i = 0; i < s.length; i++) {
    if (!s[i].dolu) continue;
    if (onceki != null && s[i].km! > s[onceki].km!) {
      final bas = s[onceki].km!, son = s[i].km!;
      var litre = 0.0, tutar = 0.0;
      for (var j = onceki + 1; j <= i; j++) {
        litre += s[j].litre;
        tutar += s[j].tutar;
      }
      var g = 0.0, o = 0.0;
      for (final x in p) {
        final ust = x.son < son ? x.son : son, alt = x.bas > bas ? x.bas : bas;
        if (ust > alt) x.ozel ? o += ust - alt : g += ust - alt;
      }
      l.add(YakitAraligi(son: s[i], basKm: bas, litre: litre, tutar: tutar, gorevKm: g, ozelKm: o));
    }
    onceki = i;
  }
  return l;
}

/// Bir ayın kullanım özeti.
class AracAyOzeti {
  /// mesaiKm: görev kullanımı.
  double mesaiKm = 0, ozelKm = 0, litre = 0, yakitTutar = 0;

  /// Ay içinde kapanan "depo dolu" dönemlerinin toplam yakıtı ve yolu (tüketim için).
  double donemLitre = 0, donemKm = 0;

  /// Özel kullanıma düşen akaryakıt tutarı (her alım kendi döneminin özel oranıyla).
  double ozelYakitPayi = 0;
  double get toplamKm => mesaiKm + ozelKm;
  double get ozelOran => toplamKm > 0 ? ozelKm / toplamKm : 0;

  /// 100 km'de ortalama tüketim (depo dolu – depo dolu yöntemi); dönem yoksa null.
  double? get tuketim100 => donemKm > 0 ? donemLitre / donemKm * 100 : null;
}

/// "yyyy-MM" ay anahtarı.
String ayAnahtari(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

/// Aylık özet: yol, çizelgedeki türüne göre görev / özel olarak aylara (süre oranında) dağıtılır;
/// yakıt alım tarihine göre yazılır; özel payı alımın ait olduğu dönemin özel oranıyla hesaplanır.
Map<String, AracAyOzeti> aylikOzet(List<KmKaydi> km, List<YakitKaydi> yakit) {
  final o = <String, AracAyOzeti>{};
  AracAyOzeti ay(DateTime d) => o.putIfAbsent(ayAnahtari(d), AracAyOzeti.new);
  void ekle(bool ozel, DateTime d, double v) => ozel ? ay(d).ozelKm += v : ay(d).mesaiKm += v;
  for (final x in kmParcalari(km, yakit)) {
    final fark = (x.son - x.bas).toDouble();
    final sure = x.sonZaman.difference(x.basZaman).inSeconds;
    if (sure <= 0) {
      ekle(x.ozel, x.basZaman, fark);
      continue;
    }
    var bas = x.basZaman;
    while (bas.isBefore(x.sonZaman)) {
      final ayBasi = DateTime(bas.year, bas.month + 1);
      final son = x.sonZaman.isBefore(ayBasi) ? x.sonZaman : ayBasi;
      ekle(x.ozel, bas, fark * son.difference(bas).inSeconds / sure);
      bas = son;
    }
  }
  final donemler = yakitAraliklari(km, yakit);
  for (final d in donemler) {
    ay(d.son.tarih)
      ..donemLitre += d.litre
      ..donemKm += d.km;
  }
  for (final y in yakit) {
    ay(y.tarih)
      ..litre += y.litre
      ..yakitTutar += y.tutar;
  }
  for (final y in yakit) {
    // Alımın dönemi: sayaç değeri dönemin içinde (başlangıç hariç, bitiş dahil) olan ilk dönem.
    YakitAraligi? d;
    if (y.km != null) {
      for (final x in donemler) {
        if (y.km! > x.basKm && y.km! <= x.son.km!) {
          d = x;
          break;
        }
      }
    }
    ay(y.tarih).ozelYakitPayi += y.tutar * (d?.ozelOran ?? ay(y.tarih).ozelOran);
  }
  return o;
}

// ---------------------------------------------------------------------------
// Fotoğraftan okunan metnin çözümlenmesi

/// Gösterge metninden kilometre: "km" yanındaki ya da en büyük 3–7 haneli tam sayı.
/// [onceki] verilirse ondan küçük olmayan adaylar tercih edilir.
int? kmCoz(String metin, {int? onceki}) {
  final adaylar = <int>[];
  final yakin = <int>[];
  final r = RegExp(r'(\d{1,3}(?:[. ]\d{3})+|\d{3,7})\s*(km)?', caseSensitive: false);
  for (final e in r.allMatches(metin)) {
    final v = int.tryParse(e.group(1)!.replaceAll(RegExp(r'[. ]'), ''));
    if (v == null || v < 100 || v > 9999999) continue;
    adaylar.add(v);
    if (e.group(2) != null) yakin.add(v);
  }
  List<int> uygun(List<int> l) => onceki == null ? l : l.where((v) => v >= onceki).toList();
  for (final l in [uygun(yakin), uygun(adaylar), yakin, adaylar]) {
    if (l.isNotEmpty) return l.reduce((a, b) => a > b ? a : b);
  }
  return null;
}

double? _tutar(String s) {
  // 1.850,00 / 1850,00 / 1850.00 / 45,32
  var t = s.replaceAll(RegExp(r'[^\d.,]'), '');
  if (t.isEmpty) return null;
  final virgul = t.lastIndexOf(','), nokta = t.lastIndexOf('.');
  if (virgul > nokta) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (nokta > virgul && t.length - nokta - 1 == 3 && virgul < 0) {
    t = t.replaceAll('.', ''); // 1.850 → 1850
  } else {
    t = t.replaceAll(',', '');
  }
  return double.tryParse(t);
}

/// Akaryakıt fişi metninden tarih, litre ve toplam tutar. Bulunamayan alan null döner.
({DateTime? tarih, double? litre, double? tutar}) fisCoz(String metin) {
  // tarih, fişte saat varsa saatiyle birlikte döner.
  final m = metin.toUpperCase().replaceAll('İ', 'I');
  DateTime? tarih;
  final t = RegExp(r'(\d{2})[./-](\d{2})[./-](\d{4})').firstMatch(m);
  if (t != null) {
    final g = int.parse(t.group(1)!), a = int.parse(t.group(2)!), y = int.parse(t.group(3)!);
    if (a >= 1 && a <= 12 && g >= 1 && g <= 31) {
      final sa = RegExp(r'(?:SAAT|SA)\s*:?\s*(\d{1,2}):(\d{2})').firstMatch(m) ??
          RegExp(r'\b(\d{1,2}):(\d{2})(?::\d{2})?\b').firstMatch(m.substring(t.end));
      final h = sa == null ? null : int.parse(sa.group(1)!), dk = sa == null ? null : int.parse(sa.group(2)!);
      tarih = h != null && h < 24 && dk! < 60 ? DateTime(y, a, g, h, dk) : DateTime(y, a, g);
    }
  }
  double? litre;
  final l = RegExp(r'(\d{1,3}[.,]\d{1,3})\s*(LT|L\b|LITRE)').firstMatch(m) ??
      RegExp(r'(LT|LITRE)\s*[:X*]?\s*(\d{1,3}[.,]\d{1,3})').firstMatch(m);
  if (l != null) {
    final s = l.groupCount >= 2 && RegExp(r'\d').hasMatch(l.group(2) ?? '') ? l.group(2)! : l.group(1)!;
    litre = _tutar(s);
  }
  double? tutar;
  final satirlar = m.split('\n');
  final para = RegExp(r'\*?\s*(\d{1,3}(?:\.\d{3})*,\d{2}|\d+[.,]\d{2})');
  for (var i = 0; i < satirlar.length; i++) {
    final s = satirlar[i];
    if (!s.contains('TOPLAM') || s.contains('KDV') || s.contains('ARA')) continue;
    var e = para.allMatches(s).toList();
    // Tutar bir alt satırda olabilir.
    if (e.isEmpty && i + 1 < satirlar.length) e = para.allMatches(satirlar[i + 1]).toList();
    if (e.isNotEmpty) tutar = _tutar(e.last.group(1)!);
  }
  return (tarih: tarih, litre: litre, tutar: tutar);
}
