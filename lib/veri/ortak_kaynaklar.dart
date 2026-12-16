import 'dart:convert';

import 'dosyalar.dart';

/// Ortak drive kaynakları (sunucu: OrtakKaynaklar.gs → ortak_kaynaklar.json). Bölümler: kabaYem, besiKesim, analizler,
/// satislar, motorin, duranVarlik, sutKontrol, oranlar, butce. KVKK: dosyada kişi adı, plaka, küpe ve firma bilgisi yoktur.
class OrtakKaynaklar {
  OrtakKaynaklar._(this._j);
  final Map<String, dynamic> _j;

  static OrtakKaynaklar? yukle() {
    final m = UygulamaDosyalari.metin('ortak_kaynaklar');
    if (m == null) return null;
    try {
      final j = jsonDecode(m);
      return j is Map<String, dynamic> ? OrtakKaynaklar._(j) : null;
    } catch (_) {
      return null;
    }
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
