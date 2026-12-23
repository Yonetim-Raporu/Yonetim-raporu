// Aracım: şirket aracının km ve yakıt kaydı, mesai / özel kullanım ayrımı.
// Kayıtlar yalnızca telefonda tutulur; şirkete yalnızca aylık özet iletilir.

/// Gösterge fotoğrafından alınan kilometre okuması.
class KmKaydi {
  const KmKaydi({required this.zaman, required this.km});
  final DateTime zaman;
  final int km;

  Map<String, Object> json() => {'z': zaman.toIso8601String(), 'km': km};
  static KmKaydi? oku(Object? j) {
    if (j is! Map) return null;
    final z = DateTime.tryParse('${j['z']}');
    final k = j['km'];
    return z == null || k is! num ? null : KmKaydi(zaman: z, km: k.toInt());
  }
}

/// Akaryakıt fişi.
class YakitKaydi {
  const YakitKaydi({required this.tarih, required this.litre, required this.tutar});
  final DateTime tarih;
  final double litre;
  final double tutar;

  double get birimFiyat => litre > 0 ? tutar / litre : 0;

  Map<String, Object> json() => {'t': tarih.toIso8601String(), 'l': litre, 'tl': tutar};
  static YakitKaydi? oku(Object? j) {
    if (j is! Map) return null;
    final t = DateTime.tryParse('${j['t']}');
    final l = j['l'], tl = j['tl'];
    return t == null || l is! num || tl is! num ? null : YakitKaydi(tarih: t, litre: l.toDouble(), tutar: tl.toDouble());
  }
}

/// Araçta mesai sayılan saatler (dakika cinsinden, gün başından itibaren).
class MesaiAyari {
  const MesaiAyari({
    this.basla = 8 * 60 + 30,
    this.bitir = 18 * 60,
    this.cumartesi = false,
    this.cmtBasla = 8 * 60 + 30,
    this.cmtBitir = 13 * 60,
  });
  final int basla, bitir;
  final bool cumartesi;
  final int cmtBasla, cmtBitir;

  /// Verilen günün mesai aralığı (dakika); mesai yoksa null.
  (int, int)? gun(DateTime d) => switch (d.weekday) {
        DateTime.saturday => cumartesi && cmtBitir > cmtBasla ? (cmtBasla, cmtBitir) : null,
        DateTime.sunday => null,
        _ => bitir > basla ? (basla, bitir) : null,
      };

  Map<String, Object> json() => {'b': basla, 'e': bitir, 'c': cumartesi, 'cb': cmtBasla, 'ce': cmtBitir};
  static MesaiAyari oku(Object? j) {
    if (j is! Map) return const MesaiAyari();
    int s(String k, int v) => j[k] is num ? (j[k] as num).toInt() : v;
    const d = MesaiAyari();
    return MesaiAyari(
      basla: s('b', d.basla),
      bitir: s('e', d.bitir),
      cumartesi: j['c'] == true,
      cmtBasla: s('cb', d.cmtBasla),
      cmtBitir: s('ce', d.cmtBitir),
    );
  }
}

/// Bir ayın kullanım özeti.
class AracAyOzeti {
  double mesaiKm = 0, ozelKm = 0, litre = 0, yakitTutar = 0;
  double get toplamKm => mesaiKm + ozelKm;
  double get ozelOran => toplamKm > 0 ? ozelKm / toplamKm : 0;

  /// 100 km'de ortalama tüketim (litre); km veya yakıt yoksa null.
  double? get tuketim100 => toplamKm > 0 && litre > 0 ? litre / toplamKm * 100 : null;
  double get ozelYakitPayi => yakitTutar * ozelOran;
}

/// "yyyy-MM" ay anahtarı.
String ayAnahtari(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

/// Ardışık km okumaları arasındaki km'yi, iki okuma arasındaki süre boyunca eşit hızla
/// gidilmiş sayarak gün gün mesai ve özel kullanıma, ay ay paylaştırır.
Map<String, AracAyOzeti> aylikOzet(List<KmKaydi> km, List<YakitKaydi> yakit, MesaiAyari m) {
  final s = [...km]..sort((a, b) => a.zaman.compareTo(b.zaman));
  final o = <String, AracAyOzeti>{};
  AracAyOzeti ay(DateTime d) => o.putIfAbsent(ayAnahtari(d), AracAyOzeti.new);
  for (var i = 1; i < s.length; i++) {
    final a = s[i - 1], b = s[i];
    final fark = b.km - a.km;
    final sure = b.zaman.difference(a.zaman).inSeconds;
    if (fark <= 0) continue;
    if (sure <= 0) {
      // Aynı anda iki okuma: o anın türüne yazılır.
      final z = a.zaman, g = m.gun(z), dk = z.hour * 60 + z.minute;
      final mesai = g != null && dk >= g.$1 && dk < g.$2;
      mesai ? ay(z).mesaiKm += fark : ay(z).ozelKm += fark;
      continue;
    }
    final hiz = fark / sure; // km / sn
    var gun = DateTime(a.zaman.year, a.zaman.month, a.zaman.day);
    while (gun.isBefore(b.zaman)) {
      final ertesi = DateTime(gun.year, gun.month, gun.day + 1);
      final bas = a.zaman.isAfter(gun) ? a.zaman : gun;
      final son = b.zaman.isBefore(ertesi) ? b.zaman : ertesi;
      final toplam = son.difference(bas).inSeconds;
      if (toplam > 0) {
        var mesai = 0;
        final g = m.gun(gun);
        if (g != null) {
          final mb = gun.add(Duration(minutes: g.$1)), me = gun.add(Duration(minutes: g.$2));
          final kb = bas.isAfter(mb) ? bas : mb, ks = son.isBefore(me) ? son : me;
          if (ks.isAfter(kb)) mesai = ks.difference(kb).inSeconds;
        }
        ay(gun).mesaiKm += hiz * mesai;
        ay(gun).ozelKm += hiz * (toplam - mesai);
      }
      gun = ertesi;
    }
  }
  for (final y in yakit) {
    ay(y.tarih)
      ..litre += y.litre
      ..yakitTutar += y.tutar;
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
  final m = metin.toUpperCase().replaceAll('İ', 'I');
  DateTime? tarih;
  final t = RegExp(r'(\d{2})[./-](\d{2})[./-](\d{4})').firstMatch(m);
  if (t != null) {
    final g = int.parse(t.group(1)!), a = int.parse(t.group(2)!), y = int.parse(t.group(3)!);
    if (a >= 1 && a <= 12 && g >= 1 && g <= 31) tarih = DateTime(y, a, g);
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
