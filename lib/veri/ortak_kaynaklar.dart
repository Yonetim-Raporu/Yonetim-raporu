import 'dart:convert';

import 'dosyalar.dart';

/// Ortak drive kaynakları (sunucu: OrtakKaynaklar.gs → ortak_kaynaklar.json). Bölümler: kabaYem, besiKesim, analizler,
/// satislar, motorin, duranVarlik, sutKontrol, oranlar, butce. KVKK: dosyada kişi adı, plaka, küpe ve firma bilgisi yoktur.
class OrtakKaynaklar {
  OrtakKaynaklar._(this._j);
  final Map<String, dynamic> _j;

  /// Son çözümlenen metin ve sonucu: dosya değişmedikçe büyük JSON her ekran çiziminde yeniden çözümlenmez.
  static String? _sonMetin;
  static OrtakKaynaklar? _son;

  static OrtakKaynaklar? yukle() {
    final m = UygulamaDosyalari.metin('ortak_kaynaklar');
    if (m == null) return null;
    if (identical(m, _sonMetin)) return _son;
    OrtakKaynaklar? o;
    try {
      final j = jsonDecode(m);
      o = j is Map<String, dynamic> ? OrtakKaynaklar._(j) : null;
    } catch (_) {
      o = null;
    }
    _sonMetin = m;
    _son = o;
    return o;
  }

  /// Sunucunun son okuma zamanı ("2026-12-16T06:30").
  String get zaman => '${_j['zaman'] ?? ''}'.replaceFirst('T', ' ');

  /// Okunamayan bölümler (bölüm: hata).
  List<String> get hatalar => [for (final h in (_j['hatalar'] as List? ?? const [])) '$h'];

  /// Yazı tanımayla okunmayı bekleyen PDF sayısı.
  int get ocrKalan => (_j['ocrKalan'] as num?)?.toInt() ?? 0;

  Map<String, dynamic> bolum(String ad) => _j[ad] is Map<String, dynamic> ? _j[ad] as Map<String, dynamic> : const {};

  /// [bolum] içindeki [alan] listesi (Map öğeleri). [bolum] boşsa üst düzeydeki liste.
  List<Map<String, dynamic>> liste(String bolumAdi, [String? alan]) {
    final x = alan == null ? _j[bolumAdi] : bolum(bolumAdi)[alan];
    return haritalar(x);
  }
}

List<Map<String, dynamic>> haritalar(Object? x) => [for (final e in (x is List ? x : const [])) if (e is Map<String, dynamic>) e];

double? sayiAl(Object? x) => x is num ? x.toDouble() : null;

String metinAl(Object? x) => x == null ? '' : '$x';

/// Toprak analiz raporundaki bir parsel bloğu (Ortak › Toprak ve Su Analizleri; Tarla Haritası parsellerinde de gösterilir).
class ToprakAnalizi {
  const ToprakAnalizi({required this.tarih, required this.ciftlik, required this.parsel, required this.degerler});
  final String tarih, ciftlik, parsel;

  /// (ad, değer, birim, değerlendirme)
  final List<(String, double?, String, String)> degerler;

  static OrtakKaynaklar? _kaynak;
  static List<ToprakAnalizi> _liste = const [];

  static List<ToprakAnalizi> hepsi([OrtakKaynaklar? k]) {
    final v = k ?? OrtakKaynaklar.yukle();
    if (v == null) return const [];
    if (identical(v, _kaynak)) return _liste;
    _kaynak = v;
    return _liste = [
      for (final x in haritalar(v.bolum('analizler')['toprak']))
        ToprakAnalizi(
          tarih: metinAl(x['tarih']),
          ciftlik: metinAl(x['ciftlik']),
          parsel: metinAl(x['parsel']),
          degerler: [
            for (final d in haritalar(x['degerler']))
              (metinAl(d['ad']), sayiAl(d['deger']), metinAl(d['birim']), metinAl(d['degerlendirme'])),
          ],
        ),
    ]..sort((a, b) => a.parsel.compareTo(b.parsel));
  }

  /// Parsel adı karşılaştırma anahtarı: "PARSEL 4" ve "Parsel 4" → "4", "SOL 1" → "SOL1".
  static String parselAnahtari(String p) =>
      p.toUpperCase().replaceAll('İ', 'I').replaceAll('ı', 'I').replaceAll(RegExp(r'PARSEL'), '').replaceAll(RegExp(r'[^A-Z0-9ÇĞÖŞÜ]'), '');

  /// Değerlendirmesi "az / çok az / fazla / çok fazla" olan değerler (dikkat gerektiren).
  List<(String, double?, String, String)> get dikkat =>
      [for (final d in degerler) if (RegExp(r'^(ÇOK AZ|AZ|FAZLA|ÇOK FAZLA)$').hasMatch(d.$4.toUpperCase())) d];
}

/// TMO'ya teslim edilen buğday tablosu (kontrol kaynağı): [yil] içindeki toplam kg ve tutar.
(double, double)? tmoBugday(int yil, [OrtakKaynaklar? k]) {
  final v = k ?? OrtakKaynaklar.yukle();
  if (v == null) return null;
  var kg = 0.0, tutar = 0.0, n = 0;
  for (final x in haritalar(v.bolum('satislar')['tmoBugday'])) {
    if (!metinAl(x['tarih']).startsWith('$yil')) continue;
    kg += sayiAl(x['kg']) ?? 0;
    tutar += sayiAl(x['tutar']) ?? 0;
    n++;
  }
  return n == 0 ? null : (kg, tutar);
}
