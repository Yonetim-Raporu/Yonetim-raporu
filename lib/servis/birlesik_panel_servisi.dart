// Birleşik Panel: bölümlerin verilerini bir kez yükler, paneli kurar ve kaynaklarda sonradan değişen değerleri
// (ör. 10 yazılan bir hücrenin 15 yapılması) cihazda saklanan son görüntüyle karşılaştırarak bildirir.
//
// KVKK: cihazda yalnızca gösterge, çiftlik, dönem, kaynak dosya adı ve sayısal değer saklanır; değişikliği yapan kişi
// bilinmez ve kaydedilmez. Veri dışarıya gönderilmez.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../veri/birlesik_panel.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/denge.dart';
import '../veri/dosyalar.dart';
import '../veri/maliyet_takip.dart';
import '../veri/mb51_ozet.dart';
import '../veri/model.dart';
import '../veri/ortak_kaynaklar.dart';
import '../veri/rasyon_sap.dart';
import '../veri/faaliyet_raporu.dart';
import '../veri/satis_fatura.dart';
import 'donem.dart';
import 'koordinasyon_servisi.dart';
import 'veri_servisi.dart';

class BirlesikPanelServisi {
  BirlesikPanelServisi._();

  static Future<BirlesikPanel>? _f;
  static RaporVerisi? _v;

  /// Panel (aynı rapor verisi için önbellekten). [yenile] ile bölümler yeniden okunur.
  static Future<BirlesikPanel> hazirla({bool yenile = false}) {
    final v = VeriDeposu.ben.veri;
    if (!yenile && _f != null && identical(v, _v)) return _f!;
    _v = v;
    final f = _kur(v, yenile).then((p) async {
      await PanelDegisiklikServisi.ben.karsilastir(p);
      return p;
    });
    _f = f;
    f.catchError((Object _) {
      if (identical(_f, f)) _f = null;
      return BirlesikPanel(const []);
    });
    return f;
  }

  static bool _arkaPlanBasladi = false;

  /// Ana menü açıldığında değişiklik kontrolü (en fazla 6 saatte bir, ana ekranı bekletmeden). Yalnızca yayın
  /// sürümünde çalışır (testlerde ve geliştirmede arka plan yüklemesi yapılmaz).
  static Future<void> arkaPlanKontrol() async {
    if (_arkaPlanBasladi || !kReleaseMode) return;
    _arkaPlanBasladi = true;
    await PanelDegisiklikServisi.ben.yukle();
    try {
      final p = await SharedPreferences.getInstance();
      final son = p.getInt('birlesik_panel_son_kontrol') ?? 0;
      if (DateTime.now().millisecondsSinceEpoch - son < 6 * 3600 * 1000) return;
      await Future<void>.delayed(const Duration(seconds: 20));
      await hazirla();
      await p.setInt('birlesik_panel_son_kontrol', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {/* kontrol yapılamazsa panel açıldığında yapılır */}
  }

  static Future<BirlesikPanel> _kur(RaporVerisi? v, bool yenile) async {
    final hatalar = <String, String>{};
    T? dene<T>(String ad, T? Function() f) {
      try {
        return f();
      } catch (e) {
        hatalar[ad] = '$e';
        return null;
      }
    }

    final merkez = await KoordinasyonServisi.hazirla(yenile: yenile);
    for (final d in merkez.durum.values) {
      if (d.hata != null) hatalar[d.bolum.ad] = d.hata!;
    }
    CiftlikRaporu? rapor;
    try {
      rapor = await CiftlikRaporu.yukle();
    } catch (e) {
      hatalar['Çiftlik Sonuçları'] = '$e';
    }
    final fatura = dene('Satış faturaları', SutSatisFaturalari.yukle);
    final ortak = dene('Ortak drive kaynakları', OrtakKaynaklar.yukle);
    final mt = rapor?.mt ??
        dene('Maliyet Takip', () {
          final m = UygulamaDosyalari.metin('maliyet_takip_${Donem.yil}');
          return m == null ? null : MaliyetTakip.coz(m);
        });
    final mtYili = int.tryParse(RegExp(r'(20\d\d)').firstMatch(mt?.kaynak ?? '')?[1] ?? '');
    final gg = v?.mali.gelirGider;
    final mb51 = dene('SAP MB51 hareket özeti', Mb51Ozet.yukle);
    final rsap = dene('SAP rasyon tüketimi', RasyonSap.yukle);
    final faaliyet = dene('Faaliyet raporu', FaaliyetRaporu.yukle);
    final sapAylari = {
      for (final k in rsap?.hayvan.keys ?? const <String>[])
        if (dengeUretimYerleri[k.split('|').first] case final c?) '$c|${k.split('|')[1]}|${k.split('|')[2]}'
    };
    final denge = [
      ...suruDengesi(suru: merkez.suru, merkez: merkez, mb51: mb51),
      if (v != null) ...yemDengesi(sayimlar: [v.stokSayimi, ...v.stokSayimlari], mb51: mb51, rasyonlar: merkez.rasyon?.aylar ?? const []),
      ...karZararDengesi(rapor?.senaryo),
    ];
    return BirlesikPanel(sutFiyatiDuzenle([
      ...merkezDegerleri(merkez, sapAylari: sapAylari),
      ...rasyonSapDegerleri(sap: rsap, tuketimler: merkez.rasyon?.tuketimler ?? const []),
      ...yemTuketimiDegerleri(merkez.rasyon?.tuketimler ?? const []),
      ...faaliyetDegerleri(faaliyet),
      ...sutKontrolSagilanDegerleri(ortak),
      if (v != null) ...suruOrtalamaDegerleri(v.suruHareketleri),
      ...sutSatisDegerleri(rapor: rapor, fatura: fatura, gg: gg),
      ...urunSatisDegerleri(rapor: rapor, fatura: fatura, gg: gg),
      ...tarimDegerleri(tf: v?.tarimsalUretim, ortak: ortak, mt: mt, mtYili: mtYili, cks: v?.cks ?? const []),
      ...degerlemeDegerleri(rapor?.senaryo),
      ...toplamGelirDegerleri(s: rapor?.senaryo, gg: gg),
    ]), hatalar: hatalar, denge: denge);
  }
}

/// Kaynak dosyada sonradan değişen tek bir değer.
class PanelDegisikligi {
  const PanelDegisikligi({
    required this.zaman,
    required this.alan,
    required this.gosterge,
    required this.birim,
    required this.ciftlik,
    required this.kalem,
    required this.donem,
    required this.kaynak,
    required this.eski,
    required this.yeni,
    this.gorulmedi = true,
  });

  /// Değişikliğin uygulamada ilk fark edildiği an (kaynakta yapıldığı an değil).
  final DateTime zaman;
  final String alan, gosterge, birim, ciftlik, kalem, donem, kaynak;

  /// null: değer kaynaktan silinmiş (eski) ya da yeni eklenmiş (yeni) değil; silinen değerde [yeni] null olur.
  final double? eski, yeni;
  final bool gorulmedi;

  PanelDegisikligi gorulduIsaretle() => PanelDegisikligi(
      zaman: zaman, alan: alan, gosterge: gosterge, birim: birim, ciftlik: ciftlik, kalem: kalem, donem: donem, kaynak: kaynak,
      eski: eski, yeni: yeni, gorulmedi: false);

  Map<String, dynamic> json() => {
        'z': zaman.toIso8601String(),
        'a': alan,
        'g': gosterge,
        'b': birim,
        'c': ciftlik,
        'k': kalem,
        'd': donem,
        's': kaynak,
        'e': eski,
        'y': yeni,
        'n': gorulmedi,
      };

  static PanelDegisikligi? oku(Object? j) {
    if (j is! Map) return null;
    final z = DateTime.tryParse('${j['z']}');
    if (z == null) return null;
    double? d(Object? x) => x is num ? x.toDouble() : null;
    return PanelDegisikligi(
        zaman: z,
        alan: '${j['a'] ?? ''}',
        gosterge: '${j['g'] ?? ''}',
        birim: '${j['b'] ?? ''}',
        ciftlik: '${j['c'] ?? ''}',
        kalem: '${j['k'] ?? ''}',
        donem: '${j['d'] ?? ''}',
        kaynak: '${j['s'] ?? ''}',
        eski: d(j['e']),
        yeni: d(j['y']),
        gorulmedi: j['n'] == true);
  }
}

/// Önceki görüntü ile yeni değerleri karşılaştırır (saf fonksiyon; test edilebilir).
///
/// * Yalnızca kapanmış dönemler izlenir: aylık değerde içinde bulunulan aydan önceki aylar, yıllık değerde bütün
///   yıllar (açık ayın verisi her gün değiştiği için izlenmez).
/// * Önceki görüntüde olmayan değer (yeni ay, yeni dosya) değişiklik sayılmaz.
/// * Önceki görüntüde olup artık bulunmayan değer, ancak aynı kaynak bu yüklemede başka değer verdiyse (dosya okunduysa)
///   "silindi" olarak bildirilir; kaynak hiç okunamadıysa bildirilmez.
List<PanelDegisikligi> degisiklikleriBul(Map<String, double> onceki, Iterable<PanelDegeri> yeni, DateTime simdi) {
  if (onceki.isEmpty) return const [];
  final acik = simdi.year * 12 + simdi.month;
  bool izlenir(PanelDegeri d) => d.ay == 0 || d.yil * 12 + d.ay < acik;
  final l = <PanelDegisikligi>[];
  final gorulen = <String>{}, okunanKaynak = <String>{};
  final tanim = <String, PanelDegeri>{};
  for (final d in yeni) {
    okunanKaynak.add(d.kaynak);
    if (!izlenir(d)) continue;
    final k = d.kaynakAnahtari;
    gorulen.add(k);
    tanim[k] = d;
  }
  // Aynı satıra aynı kaynaktan gelen değerler panelde toplanır; karşılaştırma da toplam üzerinden yapılır.
  final toplam = <String, double>{};
  for (final d in yeni) {
    if (izlenir(d)) toplam.update(d.kaynakAnahtari, (v) => v + d.deger, ifAbsent: () => d.deger);
  }
  PanelDegisikligi yap(PanelDegeri d, double? e, double? y) => PanelDegisikligi(
      zaman: simdi,
      alan: d.alan.ad,
      gosterge: d.gosterge,
      birim: d.birim,
      ciftlik: d.ciftlik,
      kalem: d.kalem,
      donem: panelDonemi(d.yil, d.ay),
      kaynak: d.kaynak,
      eski: e,
      yeni: y);
  for (final e in toplam.entries) {
    final o = onceki[e.key];
    if (o == null) continue;
    if ((o - e.value).abs() > 0.005 + o.abs() * 1e-6) l.add(yap(tanim[e.key]!, o, e.value));
  }
  for (final e in onceki.entries) {
    if (gorulen.contains(e.key)) continue;
    final p = e.key.split('|');
    if (p.length < 7) continue;
    final kaynak = p.sublist(6).join('|');
    if (!okunanKaynak.contains(kaynak)) continue;
    final yil = int.tryParse(p[4]), ay = int.tryParse(p[5]);
    if (yil == null || ay == null || (ay != 0 && yil * 12 + ay >= acik)) continue;
    final alan = PanelAlani.values.where((a) => a.name == p[0]).firstOrNull;
    l.add(PanelDegisikligi(
        zaman: simdi,
        alan: alan?.ad ?? p[0],
        gosterge: p[1],
        birim: '',
        ciftlik: p[2],
        kalem: p[3],
        donem: panelDonemi(yil, ay),
        kaynak: kaynak,
        eski: e.value,
        yeni: null));
  }
  return l;
}

/// Değişiklik takibi: son görüntü ve değişiklik listesi cihazda saklanır.
class PanelDegisiklikServisi extends ChangeNotifier {
  PanelDegisiklikServisi._();
  static final ben = PanelDegisiklikServisi._();

  static const _imzaAnahtari = 'birlesik_panel_imza_v1', _listeAnahtari = 'birlesik_panel_degisiklik_v1';
  static const _enFazla = 500;

  List<PanelDegisikligi> liste = const [];
  bool _yuklendi = false;

  int get gorulmemis => liste.where((d) => d.gorulmedi).length;

  Future<void> yukle() async {
    if (_yuklendi) return;
    try {
      final p = await SharedPreferences.getInstance();
      final j = jsonDecode(p.getString(_listeAnahtari) ?? '[]');
      liste = [for (final x in (j is List ? j : const [])) if (PanelDegisikligi.oku(x) case final d?) d];
    } catch (_) {
      liste = const [];
    }
    _yuklendi = true;
    notifyListeners();
  }

  /// Yeni paneli son görüntüyle karşılaştırır, değişiklikleri listeye ekler ve görüntüyü günceller.
  Future<void> karsilastir(BirlesikPanel panel) async {
    await yukle();
    final p = await SharedPreferences.getInstance();
    Map<String, double> onceki = {};
    try {
      final j = jsonDecode(p.getString(_imzaAnahtari) ?? '{}');
      if (j is Map) onceki = {for (final e in j.entries) if (e.value is num) '${e.key}': (e.value as num).toDouble()};
    } catch (_) {}
    final simdi = DateTime.now();
    final yeni = degisiklikleriBul(onceki, panel.degerler, simdi);
    // Yeni görüntü: bu yüklemedeki değerler; okunamayan kaynakların önceki değerleri korunur.
    final okunan = {for (final d in panel.degerler) d.kaynak};
    final imza = <String, double>{
      for (final e in onceki.entries)
        if (!okunan.contains(e.key.split('|').skip(6).join('|'))) e.key: e.value,
    };
    for (final d in panel.degerler) {
      imza.update(d.kaynakAnahtari, (v) => v + d.deger, ifAbsent: () => d.deger);
    }
    await p.setString(_imzaAnahtari, jsonEncode(imza));
    if (yeni.isNotEmpty) {
      liste = [...yeni, ...liste].take(_enFazla).toList();
      await _kaydet(p);
    }
    notifyListeners();
  }

  Future<void> hepsiGoruldu() async {
    liste = [for (final d in liste) d.gorulmedi ? d.gorulduIsaretle() : d];
    await _kaydet(await SharedPreferences.getInstance());
    notifyListeners();
  }

  Future<void> _kaydet(SharedPreferences p) => p.setString(_listeAnahtari, jsonEncode([for (final d in liste) d.json()]));
}
