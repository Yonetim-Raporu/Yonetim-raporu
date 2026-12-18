// Kaynak dosyaların güncellenme düzeni: sunucu her saat dosyaların son güncelleme saatini kaydeder
// (guncelleme_izleme.json). Hangi dosyanın hangi sıklıkta ve saatte güncellendiği, hangisinin gecikmiş ya da
// uzun süredir güncellenmemiş olduğu buradan hesaplanır. KVKK: yalnızca dosya adı ve saat; kişi bilgisi yoktur.
import 'dart:convert';

import 'dosyalar.dart';

enum GuncellemeDurumu { gecikmis, uzunSuredir, guncel, izleniyor }

class KaynakGuncelleme {
  KaynakGuncelleme(this.ad, this.bolum, this.gozlemler);
  final String ad, bolum;

  /// Gözlenen son güncelleme anları (artan sırada, son 60 gün).
  final List<DateTime> gozlemler;

  DateTime? get son => gozlemler.isEmpty ? null : gozlemler.last;

  /// Son [gun] günde güncelleme yapılan farklı gün sayısı.
  int gunSayisi(DateTime simdi, {int gun = 21}) =>
      {for (final t in gozlemler) if (simdi.difference(t).inDays < gun) DateTime(t.year, t.month, t.day)}.length;

  /// Ortalama güncelleme aralığı (gün); en az iki güncelleme günü yoksa null.
  double? aralik(DateTime simdi) {
    final g = {for (final t in gozlemler) DateTime(t.year, t.month, t.day)}.toList()..sort();
    if (g.length < 2) return null;
    return g.last.difference(g.first).inHours / 24 / (g.length - 1);
  }

  /// Güncellemelerin olağan saat aralığı (son 3 hafta; çeyrekler arası), ör. "08:30–09:30".
  String? olaganSaat(DateTime simdi) {
    final d = [for (final t in gozlemler) if (simdi.difference(t).inDays < 21) t.hour * 60 + t.minute]..sort();
    if (d.length < 3) return null;
    String s(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    final a = d[(d.length * 0.25).floor()], b = d[((d.length - 1) * 0.75).ceil()];
    return a == b ? s(a) : '${s(a)}–${s(b)}';
  }

  /// İzleme süresi [izlenen] günden azsa düzen henüz belli değildir.
  GuncellemeDurumu durum(DateTime simdi, {required int izlenen}) {
    final s = son;
    if (s == null) return GuncellemeDurumu.izleniyor;
    final gecen = simdi.difference(s).inHours / 24;
    if (gecen > 30) return GuncellemeDurumu.uzunSuredir;
    final a = aralik(simdi);
    if (izlenen < 7 || a == null) return GuncellemeDurumu.izleniyor;
    return gecen > (a * 2 > 2 ? a * 2 : 2) ? GuncellemeDurumu.gecikmis : GuncellemeDurumu.guncel;
  }

  /// "her gün", "haftada ~2 gün", "3 haftada 1 gün".
  String siklik(DateTime simdi) {
    final n = gunSayisi(simdi);
    if (n == 0) return 'son 3 haftada güncelleme yok';
    if (n >= 18) return 'her gün';
    if (n >= 3) return 'haftada ~${(n / 3).round()} gün';
    return '3 haftada $n gün';
  }
}

class GuncellemeIzleme {
  GuncellemeIzleme(this.kaynaklar, this.baslangic);
  final List<KaynakGuncelleme> kaynaklar;

  /// İzlemenin başladığı (en eski gözlem) an.
  final DateTime? baslangic;

  int izlenenGun(DateTime simdi) => baslangic == null ? 0 : simdi.difference(baslangic!).inDays;

  static GuncellemeIzleme? json(Map<String, dynamic> j) {
    final k = j['kaynaklar'];
    if (k is! Map) return null;
    DateTime? bas;
    final l = <KaynakGuncelleme>[];
    for (final e in k.values) {
      if (e is! Map) continue;
      final g = [
        for (final x in (e['g'] as List? ?? const []))
          if (x is num) DateTime.fromMillisecondsSinceEpoch(x.toInt())
      ]..sort();
      if (g.isNotEmpty && (bas == null || g.first.isBefore(bas))) bas = g.first;
      l.add(KaynakGuncelleme('${e['ad'] ?? ''}', '${e['bolum'] ?? ''}', g));
    }
    // Sunucu izlemenin başlangıcını yazar; yoksa en eski gözlem alınır.
    return GuncellemeIzleme(l, DateTime.tryParse('${j['baslangic'] ?? ''}') ?? bas);
  }

  static GuncellemeIzleme? yukle() {
    final m = UygulamaDosyalari.metin('guncelleme_izleme');
    if (m == null) return null;
    try {
      return json(jsonDecode(m) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}
