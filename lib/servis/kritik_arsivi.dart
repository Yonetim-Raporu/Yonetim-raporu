import 'package:shared_preferences/shared_preferences.dart';

import '../pdf/kritik_pdf.dart';
import '../veri/model.dart';
import 'kritik_servisi.dart';
import 'veri_servisi.dart';

/// Haftalık Kritik Göstergeler Raporu: pazartesi ya da haftanın ilk açılışında önceki haftanın raporu
/// Kritik Göstergeler ekranıyla aynı hesaptan PDF olarak hazırlanır ve Drive › "Kritik Göstergeler Raporları"
/// klasörüne kaydedilir. Haftada bir kez denenir; o haftanın raporu klasörde zaten varsa yenisi yazılmaz.
/// KVKK: yalnızca çiftlik toplamları; klasör paylaşılmaz.
class KritikArsivi {
  KritikArsivi._();

  static bool _calisiyor = false;
  static const _anahtar = 'kritik_rapor_hafta';

  /// Son denemenin sonucu.
  static String? sonDurum;

  static Future<void> guncelle(RaporVerisi v) async {
    final d = VeriDeposu.ben;
    if (_calisiyor || d.link == null || v.paylasim != null) return;
    _calisiyor = true;
    try {
      final p = await SharedPreferences.getInstance();
      final pazartesi = haftaBasi(DateTime.now()).subtract(const Duration(days: 7));
      final k = '${pazartesi.year}-${pazartesi.month}-${pazartesi.day}';
      if (p.getString(_anahtar) == k) return;
      final h = await KritikServisi.hazirla(v);
      final pdf = await kritikRaporPdf(h.sonuc, pazartesi, h.zaman);
      sonDurum = await d.kritikRaporKaydet(kritikDosyaAdi(pazartesi), pdf);
      await p.setString(_anahtar, k);
    } catch (e) {
      sonDurum = 'Kritik Göstergeler raporu kaydedilemedi: $e';
    } finally {
      _calisiyor = false;
    }
  }
}
