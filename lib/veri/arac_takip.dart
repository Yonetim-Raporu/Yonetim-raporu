import 'dart:convert';
import 'puantaj.dart';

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
// Şirketin kullanım kuralı: hafta içi 06:00–19:30 görev; diğer saatler, hafta sonu, resmî tatil,
// izin ve rapor günleri, görev olarak bildirilmedikçe özel kullanım sayılır.

const mesaiBasDk = 6 * 60, mesaiBitDk = 19 * 60 + 30;

/// Puantajda tüm günü kapsayan izin / tatil durumları.
const _tamGunDisi = ['İzin', 'Resmî tatil', 'Rapor', 'H.T'];

int? _dk(String s) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(s.trim());
  return m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

const _normalGiris = 8 * 60 + 30, _normalCikis = 18 * 60;

/// Saatlik izinli günün özel kullanım aralıkları (dakika). İzin mesai başında (08:30) başlıyorsa özel kullanım
/// 06:00'dan, mesai sonunda (18:00) bitiyorsa 19:30'a kadar sayılır; gün ortasındaki izin yalnızca kendi aralığıdır.
List<(int, int)> izinOzelAraliklari(PuantajGunu gun) {
  final l = <(int, int)>[];
  for (final i in gun.izinler) {
    final b = _dk(i.bas), e = _dk(i.bit);
    if (b == null || e == null || e <= b) continue;
    l.add((b <= _normalGiris ? mesaiBasDk : b, e >= _normalCikis ? mesaiBitDk : e));
  }
  l.sort((a, b) => a.$1.compareTo(b.$1));
  final r = <(int, int)>[];
  for (final x in l) {
    if (r.isNotEmpty && x.$1 <= r.last.$2) {
      r[r.length - 1] = (r.last.$1, x.$2 > r.last.$2 ? x.$2 : r.last.$2);
    } else {
      r.add(x);
    }
  }
  return r;
}

/// [z] anı şirket kuralına göre özel kullanım zamanı mı. [gun] verilirse puantajdaki izin / tatil de dikkate alınır.
bool mesaiDisi(DateTime z, {PuantajGunu? gun}) {
  final dk = z.hour * 60 + z.minute;
  if (gun != null) {
    if (_tamGunDisi.contains(gun.durum)) return true;
    for (final i in gun.izinler) {
      final b = _dk(i.bas), e = _dk(i.bit);
      if (b != null && e != null && dk >= b && dk < e) return true;
    }
    if (izinOzelAraliklari(gun).any((a) => dk >= a.$1 && dk < a.$2)) return true;
  }
  if (z.weekday >= DateTime.saturday) return true;
  return dk < mesaiBasDk || dk >= mesaiBitDk;
}

/// Puantajda çalışılan gün durumları (hafta sonu ve tatilde de işe girer).
const calismaDurumlari = ['Çalıştı', 'Nöbet'];

bool _haftaSonu(DateTime t) => t.weekday >= DateTime.saturday;

/// Kendi çalışma zamanı: şirket mesaisi (hafta içi 06:00–19:30) ile puantajda "Çalıştı" / "Nöbet" olan günlerin
/// Giriş–Çıkış saatleri (saat yoksa 06:00–19:30). İzin, rapor, tatil ve saatlik izin aralıkları dışarıda kalır;
/// nöbet ve hafta sonu çalışma günlerinde yalnızca giriş–çıkış aralığı çalışma zamanıdır. Saatlik izinli günde izin
/// mesai başındaysa 06:00'dan, mesai sonundaysa 19:30'a kadar özel sayılır ([izinOzelAraliklari]).
bool calismaZamani(DateTime z, {PuantajGunu? gun}) {
  final dk = z.hour * 60 + z.minute;
  if (gun != null) {
    if (_tamGunDisi.contains(gun.durum)) return false;
    for (final i in gun.izinler) {
      final b = _dk(i.bas), e = _dk(i.bit);
      if (b != null && e != null && dk >= b && dk < e) return false;
    }
    if (izinOzelAraliklari(gun).any((a) => dk >= a.$1 && dk < a.$2)) return false;
    if (calismaDurumlari.contains(gun.durum)) {
      final g = _dk(gun.giris), c = _dk(gun.cikis);
      if (g != null && c != null) {
        if (dk >= g && dk < c) return true;
        // Nöbet ya da hafta sonu çalışma gününde giriş–çıkış dışı özeldir.
        if (gun.durum == 'Nöbet' || _haftaSonu(z)) return false;
      } else if (dk >= mesaiBasDk && dk < mesaiBitDk) {
        return true;
      }
    }
  }
  return !mesaiDisi(z, gun: gun);
}

/// Şirket kuralına göre özel sayılan zamanda yapılan çalışma (bildirilmezse özel kullanım kesintisine girer).
class GorevZamani {
  const GorevZamani(this.tarih, this.aciklama, this.bas, this.bit);
  final DateTime tarih;
  final String aciklama, bas, bit;
}

String _saatYaz(int dk) => '${(dk ~/ 60).toString().padLeft(2, '0')}:${(dk % 60).toString().padLeft(2, '0')}';

/// Puantajdan, şirketin özel saydığı zamanlara denk gelen çalışmalar: hafta sonu çalışma, nöbet ve
/// hafta içi 06:00 öncesi / 19:30 sonrası çalışma saatleri.
List<GorevZamani> bildirilecekCalismalar(Iterable<PuantajGunu> gunler) {
  final l = <GorevZamani>[];
  final tarihli = {for (final g in gunler) DateTime(g.tarih.year, g.tarih.month, g.tarih.day): g};
  for (final g in gunler) {
    if (!calismaDurumlari.contains(g.durum)) continue;
    final gi = _dk(g.giris), ci = _dk(g.cikis);
    final bas = gi ?? mesaiBasDk, bit = ci ?? mesaiBitDk;
    final once = tarihli[DateTime(g.tarih.year, g.tarih.month, g.tarih.day - 1)]?.durum,
        sonra = tarihli[DateTime(g.tarih.year, g.tarih.month, g.tarih.day + 1)]?.durum;
    if (!_haftaSonu(g.tarih) && g.durum != 'Nöbet' && (once == 'Resmî tatil' || sonra == 'Resmî tatil')) {
      // Resmî tatilin öncesi / sonrası (arife, köprü) şirketçe izinli sayılabilir; çalışıldıysa bildirilir.
      l.add(GorevZamani(g.tarih, 'Resmî tatil ${once == 'Resmî tatil' ? 'sonrası' : 'öncesi'} çalışma', _saatYaz(bas),
          _saatYaz(bit)));
      continue;
    }
    if (_haftaSonu(g.tarih) || g.durum == 'Nöbet') {
      l.add(GorevZamani(g.tarih, g.durum == 'Nöbet' ? 'Nöbet' : 'Hafta sonu çalışma', _saatYaz(bas), _saatYaz(bit)));
      continue;
    }
    if (bas < mesaiBasDk) l.add(GorevZamani(g.tarih, 'Mesai öncesi çalışma', _saatYaz(bas), _saatYaz(mesaiBasDk)));
    if (bit > mesaiBitDk) l.add(GorevZamani(g.tarih, 'Mesai sonrası çalışma', _saatYaz(mesaiBitDk), _saatYaz(bit)));
  }
  l.sort((a, b) => a.tarih.compareTo(b.tarih));
  return l;
}

/// Şirkete bildirilecek kullanımlar: mesai dışına taşan görev kullanımları (bildirilmezse özel sayılır)
/// ve mesai içindeki acil durum özel kullanımları (mesai içinde özel kullanım yalnızca acil durumda yapılır).
List<KmParcasi> bildirilecekGorevler(List<KmKaydi> km, List<YakitKaydi> yakit,
        {PuantajGunu? Function(DateTime gun)? puantaj}) =>
    [
      for (final p in kmParcalari(km, yakit))
        if (p.ozel
            ? !mesaiDisi(p.basZaman, gun: puantaj?.call(p.basZaman))
            : (mesaiDisi(p.basZaman, gun: puantaj?.call(p.basZaman)) ||
                mesaiDisi(p.sonZaman.subtract(const Duration(minutes: 1)), gun: puantaj?.call(p.sonZaman)) ||
                p.sonZaman.difference(p.basZaman).inHours >= 24))
          p
    ];

// ---------------------------------------------------------------------------
// Şirket aracı bağlantısı (Bluetooth / Android Auto) ve Zaman Çizelgesi sürüşleri.
// Konum tutulmaz: bağlantıdan yalnızca başlangıç–bitiş saati, Zaman Çizelgesi'nden yalnızca araçla yapılan
// yolculukların saati ve mesafesi alınır.

/// Telefonun şirket aracına bağlı kaldığı zaman aralığı.
class AracBaglanti {
  const AracBaglanti(this.bas, this.bit);
  final DateTime bas, bit;
}

/// "B|ms" (bağlandı) / "K|ms" (koptu) satırlarından aralıklar; 10 dakikadan kısa kopmalar birleştirilir.
List<AracBaglanti> baglantiAraliklari(String olaylar) {
  final l = <(bool, DateTime)>[];
  for (final s in olaylar.split('\n')) {
    final p = s.trim().split('|');
    final ms = p.length == 2 ? int.tryParse(p[1]) : null;
    if (ms == null || (p[0] != 'B' && p[0] != 'K')) continue;
    l.add((p[0] == 'B', DateTime.fromMillisecondsSinceEpoch(ms)));
  }
  l.sort((a, b) => a.$2.compareTo(b.$2));
  final r = <AracBaglanti>[];
  DateTime? bas;
  for (final (bagli, t) in l) {
    if (bagli) {
      bas ??= t;
    } else if (bas != null) {
      if (r.isNotEmpty && bas.difference(r.last.bit).inMinutes < 10) {
        r[r.length - 1] = AracBaglanti(r.last.bas, t);
      } else {
        r.add(AracBaglanti(bas, t));
      }
      bas = null;
    }
  }
  return r;
}

/// Zaman Çizelgesi'nden alınan araçla yolculuk. [sirket]: şirket aracıyla yapıldı mı (kullanıcı değiştirebilir).
class Surus {
  const Surus({required this.bas, required this.bit, required this.km, this.sirket = true});
  final DateTime bas, bit;
  final double km;
  final bool sirket;

  String get anahtar => '${bas.millisecondsSinceEpoch}|${km.toStringAsFixed(2)}';
  Surus degis(bool s) => Surus(bas: bas, bit: bit, km: km, sirket: s);

  Map<String, Object> json() =>
      {'b': bas.toIso8601String(), 'e': bit.toIso8601String(), 'km': km, if (!sirket) 's': false};
  static Surus? oku(Object? j) {
    if (j is! Map) return null;
    final b = DateTime.tryParse('${j['b']}'), e = DateTime.tryParse('${j['e']}');
    final k = j['km'];
    if (b == null || e == null || k is! num) return null;
    return Surus(bas: b, bit: e, km: k.toDouble(), sirket: j['s'] != false);
  }
}

const _aracTurleri = {'IN_PASSENGER_VEHICLE', 'IN_VEHICLE', 'IN_CAR', 'DRIVING'};

/// Zaman Çizelgesi dışa aktarım dosyasından yalnızca araçla yapılan yolculukların saat ve mesafesi.
/// Koordinatlar ve ziyaret edilen yerler okunmaz.
List<Surus> zamanCizelgesiOku(String metin) {
  final j = jsonDecode(metin);
  final segmentler = j is Map ? (j['semanticSegments'] ?? j['timelineObjects'] ?? const []) : j;
  if (segmentler is! List) return const [];
  final r = <Surus>[];
  for (final s in segmentler) {
    if (s is! Map) continue;
    final a = s['activity'] ?? s['activitySegment'];
    if (a is! Map) continue;
    final tur = '${(a['topCandidate'] is Map ? a['topCandidate']['type'] : a['activityType']) ?? ''}'
        .toUpperCase()
        .replaceAll(' ', '_');
    if (!_aracTurleri.contains(tur)) continue;
    final sure = s['duration'] is Map ? s['duration'] as Map : const {};
    final b = DateTime.tryParse('${s['startTime'] ?? sure['startTimestamp'] ?? ''}');
    final e = DateTime.tryParse('${s['endTime'] ?? sure['endTimestamp'] ?? ''}');
    final m = a['distanceMeters'] ?? a['distance'];
    final metre = m is num ? m.toDouble() : double.tryParse('$m');
    if (b == null || e == null || metre == null || metre <= 0) continue;
    r.add(Surus(bas: b.toLocal(), bit: e.toLocal(), km: metre / 1000));
  }
  r.sort((a, b) => a.bas.compareTo(b.bas));
  return r;
}

/// Bağlantı kaydı olan günlerde yolculuk, bir bağlantı aralığıyla (±10 dk) örtüşüyorsa şirket aracıdır;
/// bağlantı kaydı olmayan günlerde varsayılan şirket aracıdır (kullanıcı işaretler).
Surus sirketAraciMi(Surus s, List<AracBaglanti> b) {
  bool ayniGun(DateTime x) => x.year == s.bas.year && x.month == s.bas.month && x.day == s.bas.day;
  if (!b.any((x) => ayniGun(x.bas) || ayniGun(x.bit))) return s;
  const t = Duration(minutes: 10);
  return s.degis(b.any((x) => s.bas.isBefore(x.bit.add(t)) && s.bit.isAfter(x.bas.subtract(t))));
}

/// Şirket aracıyla yapılan yolculukların görev / özel dağılımı (kendi çalışma zamanına göre) ve şirketin
/// özel saydığı zamandaki görev yolculukları (bildirilecek).
({double gorev, double ozel, List<Surus> bildirilecek}) surusOzeti(Iterable<Surus> l,
    {PuantajGunu? Function(DateTime gun)? puantaj}) {
  var g = 0.0, o = 0.0;
  final b = <Surus>[];
  for (final s in l.where((x) => x.sirket)) {
    final gun = puantaj?.call(s.bas);
    if (calismaZamani(s.bas, gun: gun)) {
      g += s.km;
      if (mesaiDisi(s.bas, gun: gun)) b.add(s);
    } else {
      o += s.km;
    }
  }
  return (gorev: g, ozel: o, bildirilecek: b);
}

String gunAnahtari(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Bordro ayının şirket kullanım dönemi; [bit] hariç (son günün ertesi). Şirket dönemi her ay e-postayla bildirir
/// (örn. Ekim 24.09–22.10, Kasım 23.10–23.11); kayıtta tarih yoksa önceki dönemin ertesi günü ile ayın 23'ü alınır.
({DateTime bas, DateTime bit}) bordroDonemi(String ay, {List<BordroKesinti> kayitlar = const []}) {
  final p = ay.split('-');
  final y = int.parse(p[0]), a = int.parse(p[1]);
  BordroKesinti? bul(String k) {
    for (final b in kayitlar) {
      if (b.ay == k) return b;
    }
    return null;
  }

  final bu = bul(ay);
  final onceki = bul('${DateTime(y, a - 1).year}-${DateTime(y, a - 1).month.toString().padLeft(2, '0')}');
  final bas = bu?.donemBas ??
      (onceki?.donemBit != null
          ? DateTime(onceki!.donemBit!.year, onceki.donemBit!.month, onceki.donemBit!.day + 1)
          : DateTime(y, a - 1, 24));
  final son = bu?.donemBit ?? DateTime(y, a, 23);
  return (bas: bas, bit: DateTime(son.year, son.month, son.day + 1));
}

/// Bugünü içeren (ya da bugün biten) kesinti dönemi ve ait olduğu bordro ayı.
({String ay, DateTime bas, DateTime bit}) aktifDonem(DateTime bugun, {List<BordroKesinti> kayitlar = const []}) {
  final g = DateTime(bugun.year, bugun.month, bugun.day);
  for (var i = -1; i <= 1; i++) {
    final m = DateTime(g.year, g.month + i);
    final k = '${m.year}-${m.month.toString().padLeft(2, '0')}';
    final d = bordroDonemi(k, kayitlar: kayitlar);
    if (!g.isBefore(d.bas) && g.isBefore(d.bit)) return (ay: k, bas: d.bas, bit: d.bit);
  }
  final k = '${g.year}-${g.month.toString().padLeft(2, '0')}';
  final d = bordroDonemi(k, kayitlar: kayitlar);
  return (ay: k, bas: d.bas, bit: d.bit);
}

// ---------------------------------------------------------------------------
// Trafik cezaları

const cezaTurleri = ['Hız', 'Park', 'Kırmızı ışık', 'Emniyet kemeri', 'Diğer'];

/// Trafik idari para cezası. Tutanak no, plaka ve sürücü bilgisi tutulmaz.
/// [ozel]: ceza özel kullanım sırasında mı alındı (görevdeki ceza şirket, özeldeki kişi adına izlenir).
class CezaKaydi {
  const CezaKaydi(
      {required this.tarih,
      required this.teblig,
      required this.tur,
      required this.tutar,
      this.ozel = false,
      this.odeme,
      this.bordro = false,
      this.odenen});
  final DateTime tarih, teblig;
  final String tur;
  final double tutar;
  final bool ozel;
  final DateTime? odeme;

  /// Ödeme şekli: maaştan (bordro özel kesintisi) kesildi mi.
  final bool bordro;

  /// Fiilen ödenen / bordrodan kesilen tutar; girilmediyse indirim kuralına göre hesaplanır.
  final double? odenen;

  bool get odendi => odeme != null;

  /// İndirimli ödeme süresinin son günü: tebliğden itibaren bir ay.
  DateTime get indirimSon {
    final ayBasi = DateTime(teblig.year, teblig.month + 1);
    final sonGun = DateTime(ayBasi.year, ayBasi.month + 1, 0).day;
    return DateTime(ayBasi.year, ayBasi.month, teblig.day > sonGun ? sonGun : teblig.day);
  }

  /// İndirimli tutar (%25 indirim).
  double get indirimli => tutar * 0.75;

  /// İndirim süresinde kalan gün (bugün dahil); süre geçtiyse negatif.
  int kalanGun(DateTime bugun) =>
      indirimSon.difference(DateTime(bugun.year, bugun.month, bugun.day)).inDays;

  /// Ödenen ya da ödenecek tutar: süresinde ödendiyse indirimli.
  double odenecek(DateTime bugun) {
    if (odenen != null) return odenen!;
    final g = odeme ?? bugun;
    return !DateTime(g.year, g.month, g.day).isAfter(indirimSon) ? indirimli : tutar;
  }

  Map<String, Object> json() => {
        't': tarih.toIso8601String(),
        'tb': teblig.toIso8601String(),
        'tr': tur,
        'tl': tutar,
        'o': ozel,
        if (odeme != null) 'od': odeme!.toIso8601String(),
        if (bordro) 'b': true,
        if (odenen != null) 'ot': odenen!,
      };
  static CezaKaydi? oku(Object? j) {
    if (j is! Map) return null;
    final t = DateTime.tryParse('${j['t']}');
    final tl = j['tl'];
    if (t == null || tl is! num) return null;
    return CezaKaydi(
        tarih: t,
        teblig: DateTime.tryParse('${j['tb']}') ?? t,
        tur: cezaTurleri.contains(j['tr']) ? '${j['tr']}' : 'Diğer',
        tutar: tl.toDouble(),
        ozel: j['o'] == true || j['o'] == 'Özel',
        odeme: DateTime.tryParse('${j['od'] ?? ''}'),
        bordro: j['b'] == true || j['b'] == 'Bordro',
        odenen: j['ot'] is num && (j['ot'] as num) > 0 ? (j['ot'] as num).toDouble() : null);
  }
}

// ---------------------------------------------------------------------------
// Bordro kesintileri ve karşılaştırma

/// Bir kullanım ayı için bordrodaki araç kesintileri (yalnızca bu iki kalem; maaş bilgisi tutulmaz).
class BordroKesinti {
  const BordroKesinti({required this.ay, this.yakit = 0, this.ceza = 0, this.kmFiyat, this.donemBas, this.donemBit});

  /// Şirketin kesinti e-postasındaki kullanım dönemi (iki uç dahil); boşsa varsayılan dönem kullanılır.
  final DateTime? donemBas, donemBit;

  /// "yyyy-MM": kesintinin ait olduğu kullanım ayı.
  final String ay;
  final double yakit, ceza;

  /// O ayın km başı birim fiyatı (akaryakıt fiyatına göre aydan aya değişir); boşsa genel ayar kullanılır.
  final double? kmFiyat;

  BordroKesinti kopya({double? kmFiyat, DateTime? donemBas, DateTime? donemBit}) => BordroKesinti(
      ay: ay,
      yakit: yakit,
      ceza: ceza,
      kmFiyat: kmFiyat ?? this.kmFiyat,
      donemBas: donemBas ?? this.donemBas,
      donemBit: donemBit ?? this.donemBit);

  Map<String, Object> json() => {
        'ay': ay,
        'y': yakit,
        'c': ceza,
        if (kmFiyat != null) 'f': kmFiyat!,
        if (donemBas != null) 'db': gunAnahtari(donemBas!),
        if (donemBit != null) 'ds': gunAnahtari(donemBit!),
      };
  static BordroKesinti? oku(Object? j) {
    if (j is! Map || !RegExp(r'^\d{4}-\d{2}$').hasMatch('${j['ay']}')) return null;
    double n(Object? v) => v is num ? v.toDouble() : 0;
    DateTime? t(Object? v) => v == null ? null : DateTime.tryParse('$v');
    return BordroKesinti(
        ay: '${j['ay']}',
        yakit: n(j['y']),
        ceza: n(j['c']),
        kmFiyat: n(j['f']) > 0 ? n(j['f']) : null,
        donemBas: t(j['db']),
        donemBit: t(j['ds']));
  }
}

/// Tüm "depo dolu" dönemlerinden genel ortalama tüketim (L/100 km); dönem yoksa null.
double? genelTuketim(List<KmKaydi> km, List<YakitKaydi> yakit) {
  var l = 0.0, k = 0;
  for (final d in yakitAraliklari(km, yakit)) {
    l += d.litre;
    k += d.km;
  }
  return k > 0 ? l / k * 100 : null;
}

/// Teslimden bu yana genel ortalama (L/100 km) ve depo seviyesinden kaynaklanabilecek en büyük sapma.
/// Tam depodan tam depoya yöntemi: gösterge km'si girilmiş iki dolu depo varsa aradaki alımlar / km farkı (kesin).
/// Yoksa teslim deposu dolu kabul edilir; sonraki alımlar, son dolu dolumdaki tahmini sayaca bölünür
/// (son dolumdan güncel okumaya kadarki km, zamana orantılı ayrılır). Araçta duran yakıt sayılmaz.
({double ortalama, double sapma})? genelOrtalama(List<YakitKaydi> yakit,
    {required double teslimKm, required int guncelKm, DateTime? guncelZaman, double? depo}) {
  final km = guncelKm - teslimKm;
  final y = [...yakit]..sort((a, b) => a.tarih.compareTo(b.tarih));
  final l = y.fold<double>(0, (a, x) => a + x.litre);
  if (km <= 0 || l <= 0) return null;
  final olcum = [for (var i = 0; i < y.length; i++) if (y[i].dolu && y[i].km != null) i];
  if (olcum.length >= 2) {
    final i0 = olcum.first, i1 = olcum.last;
    final yol = y[i1].km! - y[i0].km!;
    final litre = y.sublist(i0 + 1, i1 + 1).fold<double>(0, (a, x) => a + x.litre);
    if (yol > 0 && litre > 0) return (ortalama: litre / yol * 100, sapma: 0);
  }
  final t0 = y.first.tarih, tS = y.last.tarih;
  if (y.length >= 2 && y.first.dolu && y.last.dolu && guncelZaman != null && tS.isAfter(t0) && !guncelZaman.isBefore(tS)) {
    final sonDolumKm = km * tS.difference(t0).inMinutes / guncelZaman.difference(t0).inMinutes;
    final litre = l - y.first.litre;
    if (sonDolumKm > 0 && litre > 0) {
      return (ortalama: litre / sonDolumKm * 100, sapma: depo == null ? 0 : depo / km * 100 / 2);
    }
  }
  return (ortalama: l / km * 100, sapma: depo == null ? 0 : depo / km * 100);
}

/// Ortalama litre fiyatı (tüm alımlar); alım yoksa null.
double? ortalamaLitreFiyati(List<YakitKaydi> yakit) {
  var l = 0.0, t = 0.0;
  for (final y in yakit) {
    l += y.litre;
    t += y.tutar;
  }
  return l > 0 ? t / l : null;
}

/// Bordrodaki akaryakıt kesintisi, şirketin takip cihazına göre belirlediği özel kullanımdır
/// (mesai dışı kullanım, görev olarak bildirilmedikçe özel sayılır). Bu sınıf kesintiyi litre ve
/// km'ye çevirir; uygulamanın kendi km kaydı varsa kontrol amaçlı karşılaştırır.
class BordroKiyas {
  BordroKiyas(this.o, this.b, {double? tuketim100, double? litreFiyati, this.kmFiyat, required this.cezaKayitli}) {
    final fiyat = o.litre > 0 && o.yakitTutar > 0 ? o.yakitTutar / o.litre : litreFiyati;
    ozelLitre = fiyat == null || fiyat <= 0 ? null : b.yakit / fiyat;
    // Şirketin km başı birim fiyatı biliniyorsa özel km doğrudan kesintiden bulunur; yoksa tüketimle tahmin edilir.
    ozelKm = kmFiyat != null && kmFiyat! > 0
        ? b.yakit / kmFiyat!
        : ozelLitre == null || tuketim100 == null || tuketim100 <= 0
            ? null
            : ozelLitre! / tuketim100 * 100;
    gorevKm = ozelKm == null || o.toplamKm <= 0 ? null : (o.toplamKm - ozelKm!).clamp(0, o.toplamKm).toDouble();
  }
  final AracAyOzeti o;
  final BordroKesinti b;

  /// Şirketin özel kullanım için uyguladığı km başı birim fiyat (TL/km); kullanıcı girer.
  final double? kmFiyat;

  /// Uygulamadaki özel km × birim fiyat: kendi kaydına göre olması gereken kesinti.
  double? get beklenen => kmFiyat != null && kmFiyat! > 0 && o.toplamKm > 0 ? o.ozelKm * kmFiyat! : null;

  /// Bu aya ait, bordrodan kesildi olarak işaretlenen cezaların tutarı.
  final double cezaKayitli;

  /// Kesintiye karşılık gelen yakıt (L), km (ortalama tüketimle) ve ayın kalan km'si (görev).
  double? ozelLitre, ozelKm, gorevKm;

  /// Uygulamanın kendi km kaydı var mı (kontrol karşılaştırması için).
  bool get kayitVar => o.toplamKm > 0 && (beklenen != null || o.yakitTutar > 0);

  /// Kesilen − uygulamanın hesabı (pozitif: şirket daha fazla özel kullanım saymış).
  double get yakitFark => b.yakit - (beklenen ?? o.ozelYakitPayi);
  double get cezaFark => b.ceza - cezaKayitli;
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


/// Ceza tutanağı metninden tarih, tutar ve ihlal türü. Tutanak no ve plaka alınmaz.
({DateTime? tarih, double? tutar, String? tur}) cezaCoz(String metin) {
  final m = metin.toUpperCase().replaceAll('İ', 'I').replaceAll('Ş', 'S').replaceAll('Ç', 'C').replaceAll('Ğ', 'G')
      .replaceAll('Ü', 'U').replaceAll('Ö', 'O').replaceAll('ı', 'I');
  DateTime? tarih;
  final t = RegExp(r'(\d{2})[./-](\d{2})[./-](\d{4})').firstMatch(m);
  if (t != null) {
    final g = int.parse(t.group(1)!), a = int.parse(t.group(2)!), y = int.parse(t.group(3)!);
    if (a >= 1 && a <= 12 && g >= 1 && g <= 31) tarih = DateTime(y, a, g);
  }
  // Tutar: "TOPLAM CEZA TUTARI" (yoksa "CEZA TUTARI") ifadesinden sonraki ilk 100–999.999 arası sayı.
  // Tarih, saat, kanun maddesi ve tutanak sıra no gibi sayılar dışarıda kalır.
  final sayi = RegExp(r'(?<![\d\-./:])(\d{1,3}(?:\.\d{3})+(?:,\d{2})?|\d+(?:,\d{2})?)(?![\d\-./:])');
  double? tutar;
  for (final anahtar in ['TOPLAM CEZA', 'CEZA TUTARI', 'TUTAR']) {
    final i = m.indexOf(anahtar);
    if (i < 0) continue;
    for (final e in sayi.allMatches(m.substring(i + anahtar.length))) {
      final v = _tutar(e.group(1)!);
      if (v != null && v >= 100 && v < 1000000) {
        tutar = v;
        break;
      }
    }
    if (tutar != null) break;
  }
  // İhlal türü: önce kanun maddesi (51 hız, 47 kırmızı ışık, 60/61 park, 78 emniyet kemeri), sonra açıklama.
  String? tur;
  final madde = RegExp(r'(?<!\d)(\d{2,3})/\d').firstMatch(m);
  tur = switch (madde?.group(1)) {
    '51' => 'Hız',
    '47' => 'Kırmızı ışık',
    '60' || '61' => 'Park',
    '78' => 'Emniyet kemeri',
    null => null,
    _ => 'Diğer',
  };
  if (tur == null) {
    if (m.contains('HIZ SINIR')) {
      tur = 'Hız';
    } else if (m.contains('KIRMIZI')) {
      tur = 'Kırmızı ışık';
    } else if (m.contains('KEMER')) {
      tur = 'Emniyet kemeri';
    } else if (m.contains('PARK')) {
      tur = 'Park';
    }
  }
  return (tarih: tarih, tutar: tutar, tur: tur);
}
