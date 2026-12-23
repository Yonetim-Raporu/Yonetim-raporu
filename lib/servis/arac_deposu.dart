import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../veri/arac_takip.dart';

/// Aracım kayıtları: yalnızca bu telefonda tutulur, sunucuya gönderilmez.
class AracDeposu extends ChangeNotifier {
  AracDeposu._();
  static final ben = AracDeposu._();

  static const _anahtar = 'aracim_v1';
  List<KmKaydi> km = [];
  List<YakitKaydi> yakit = [];
  MesaiAyari mesai = const MesaiAyari();
  bool yuklendi = false;

  Future<void> yukle() async {
    if (yuklendi) return;
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_anahtar);
    if (s != null) {
      final j = jsonDecode(s) as Map<String, dynamic>;
      km = (j['km'] as List? ?? const []).map(KmKaydi.oku).whereType<KmKaydi>().toList();
      yakit = (j['yakit'] as List? ?? const []).map(YakitKaydi.oku).whereType<YakitKaydi>().toList();
      mesai = MesaiAyari.oku(j['mesai']);
    }
    km.sort((a, b) => a.zaman.compareTo(b.zaman));
    yakit.sort((a, b) => a.tarih.compareTo(b.tarih));
    yuklendi = true;
    notifyListeners();
  }

  Future<void> _kaydet() async {
    km.sort((a, b) => a.zaman.compareTo(b.zaman));
    yakit.sort((a, b) => a.tarih.compareTo(b.tarih));
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _anahtar,
        jsonEncode({
          'km': [for (final k in km) k.json()],
          'yakit': [for (final y in yakit) y.json()],
          'mesai': mesai.json(),
        }));
    notifyListeners();
  }

  Future<void> kmEkle(KmKaydi k) async {
    km.add(k);
    await _kaydet();
  }

  Future<void> yakitEkle(YakitKaydi y) async {
    yakit.add(y);
    await _kaydet();
  }

  Future<void> kmSil(KmKaydi k) async {
    km.remove(k);
    await _kaydet();
  }

  Future<void> yakitSil(YakitKaydi y) async {
    yakit.remove(y);
    await _kaydet();
  }

  Future<void> mesaiAyarla(MesaiAyari m) async {
    mesai = m;
    await _kaydet();
  }

  /// Son km okuması (yeni okumada makul aralık için).
  int? get sonKm => km.isEmpty ? null : km.last.km;
}

/// Fotoğraftaki metni telefonun içinde okur (Google ML Kit); fotoğraf hiçbir yere gönderilmez.
/// Web'de ve okuma başarısızsa boş metin döner; değer elle girilir.
Future<String> fotograftanMetin(String yol) async {
  if (kIsWeb) return '';
  final okuyucu = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final r = await okuyucu.processImage(InputImage.fromFilePath(yol));
    return r.text;
  } catch (_) {
    return '';
  } finally {
    await okuyucu.close();
  }
}
