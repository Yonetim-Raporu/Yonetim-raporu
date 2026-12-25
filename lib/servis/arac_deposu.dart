import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../veri/arac_takip.dart';
import '../veri/puantaj.dart';
import 'veri_servisi.dart';

/// Aracım kayıtları: telefonda tutulur ve sahibin Drive'ındaki "Aracım – Km ve Akaryakıt" dosyasına yedeklenir.
/// Hazır veriye ve paylaşımlara eklenmez.
class AracDeposu extends ChangeNotifier {
  AracDeposu._();
  static final ben = AracDeposu._();

  static const _anahtar = 'aracim_v1';
  List<KmKaydi> km = [];
  List<YakitKaydi> yakit = [];
  List<CezaKaydi> ceza = [];
  List<BordroKesinti> bordro = [];
  List<Surus> surus = [];

  /// Aracın şirkette bırakıldığı (kullanılmadığı) günler, 'yyyy-MM-dd'.
  Set<String> sirkette = {};

  /// Gönderilen kullanım bildirimleri: bordro ayı ('yyyy-MM') → gönderim günü ('yyyy-MM-dd').
  Map<String, String> bildirimler = {};

  /// Şirketin özel kullanım km başı birim fiyatı (TL/km); girilmediyse null.
  double? kmFiyat;

  /// Teslim alındığındaki kilometre ve depo hacmi (L): teslimden bu yana genel ortalama için.
  double? teslimKm, depoHacmi;
  bool yuklendi = false;

  /// Drive dosyasıyla eşitleme durumu: null (henüz yok), 'tamam' ya da hata metni.
  String? drive;

  Future<void> yukle() async {
    if (yuklendi) return;
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_anahtar);
    if (s != null) {
      final j = jsonDecode(s) as Map<String, dynamic>;
      km = (j['km'] as List? ?? const []).map(KmKaydi.oku).whereType<KmKaydi>().toList();
      yakit = (j['yakit'] as List? ?? const []).map(YakitKaydi.oku).whereType<YakitKaydi>().toList();
      ceza = (j['ceza'] as List? ?? const []).map(CezaKaydi.oku).whereType<CezaKaydi>().toList();
      bordro = (j['bordro'] as List? ?? const []).map(BordroKesinti.oku).whereType<BordroKesinti>().toList();
      kmFiyat = _fiyat(j['kmFiyat']);
      teslimKm = j['teslimKm'] is num ? (j['teslimKm'] as num).toDouble() : null;
      depoHacmi = _fiyat(j['depo']);
      surus = (j['surus'] as List? ?? const []).map(Surus.oku).whereType<Surus>().toList();
      sirkette = {for (final x in (j['sirkette'] as List? ?? const [])) '$x'};
      bildirimler = {for (final e in ((j['bildirim'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'};
    }
    ceza.sort((a, b) => a.tarih.compareTo(b.tarih));
    km.sort((a, b) => a.zaman.compareTo(b.zaman));
    yakit.sort((a, b) => a.tarih.compareTo(b.tarih));
    yuklendi = true;
    notifyListeners();
    await _driveEsitle();
  }

  String _durumJson() => jsonEncode({
        'km': [for (final k in km) k.json()],
        'yakit': [for (final y in yakit) y.json()],
        'ceza': [for (final c in ceza) c.json()],
        'bordro': [for (final b in bordro) b.json()],
        if (kmFiyat != null) 'kmFiyat': kmFiyat!,
        if (teslimKm != null) 'teslimKm': teslimKm!,
        if (depoHacmi != null) 'depo': depoHacmi!,
        'surus': [for (final x in surus) x.json()],
        'sirkette': (sirkette.toList()..sort()),
        'bildirim': bildirimler,
      });

  static double? _fiyat(Object? v) => v is num && v > 0 ? v.toDouble() : null;

  bool get _sunucuVar => VeriDeposu.ben.link != null && !VeriDeposu.ben.paylasimLinki;

  /// Açılışta Drive dosyası ile telefondaki kayıtlar birleştirilir: dosyaya eklenmiş (ör. başka cihazdan ya da
  /// dosyaya doğrudan girilmiş) kayıtlar telefona alınır, sonra birleşik durum dosyaya yazılır.
  Future<void> _driveEsitle() async {
    if (!_sunucuVar) return;
    try {
      final j = await VeriDeposu.ben.aracOku();
      String dk(DateTime t) => '${t.year}-${t.month}-${t.day}-${t.hour}-${t.minute}';
      var degisti = false;
      List<T> birlestir<T>(List<T> yerel, List<T> uzak, String Function(T) anahtar) {
        final var_ = {for (final x in yerel) anahtar(x)};
        final yeni = [for (final x in uzak) if (!var_.contains(anahtar(x))) x];
        if (yeni.isNotEmpty) degisti = true;
        return [...yerel, ...yeni];
      }

      km = birlestir(km, (j['km'] as List? ?? const []).map(KmKaydi.oku).whereType<KmKaydi>().toList(),
          (k) => '${dk(k.zaman)}|${k.km}');
      // Akaryakıt alımı gün + litre + tutar ile tanınır (aynı gün aynı tutarda ikinci alım olmaz); saat farkı olan
      // kopyalar tek kayda indirilir, saati girilmiş olan tutulur.
      String yk(YakitKaydi y) =>
          '${y.tarih.year}-${y.tarih.month}-${y.tarih.day}|${y.litre.toStringAsFixed(2)}|${y.tutar.toStringAsFixed(2)}';
      bool saatli(YakitKaydi y) => y.tarih.hour != 0 || y.tarih.minute != 0;
      final tekil = <String, YakitKaydi>{};
      for (final y in [...yakit, ...(j['yakit'] as List? ?? const []).map(YakitKaydi.oku).whereType<YakitKaydi>()]) {
        final o = tekil[yk(y)];
        if (o == null || (!saatli(o) && saatli(y)) || (o.km == null && y.km != null)) tekil[yk(y)] = y;
      }
      if (tekil.length != yakit.length || !tekil.values.every(yakit.contains)) degisti = true;
      yakit = tekil.values.toList();
      final uzakCeza = (j['ceza'] as List? ?? const []).map(CezaKaydi.oku).whereType<CezaKaydi>().toList();
      String ck(CezaKaydi c) => '${dk(c.tarih)}|${c.tur}|${c.tutar.toStringAsFixed(2)}';
      // Ödeme bilgisi Drive dosyasında girilmiş, telefonda boş olan ceza güncellenir.
      final odenen = {for (final c in uzakCeza) if (c.odendi) ck(c): c};
      ceza = [
        for (final c in ceza)
          if (!c.odendi && odenen[ck(c)] != null) () {
            degisti = true;
            return odenen[ck(c)]!;
          }() else
            c
      ];
      ceza = birlestir(ceza, uzakCeza, ck);
      final uzakBordro =
          (j['bordro'] as List? ?? const []).map(BordroKesinti.oku).whereType<BordroKesinti>().toList();
      // Aylık birim fiyat ve dönem tarihleri Drive dosyasında girilmiş, telefonda boşsa alınır.
      final uzak = {for (final b in uzakBordro) b.ay: b};
      bordro = [
        for (final b in bordro)
          if (uzak[b.ay] != null &&
              ((b.kmFiyat == null && uzak[b.ay]!.kmFiyat != null) ||
                  (b.donemBas == null && uzak[b.ay]!.donemBas != null) ||
                  (b.donemBit == null && uzak[b.ay]!.donemBit != null))) () {
            degisti = true;
            return b.kopya(
                kmFiyat: b.kmFiyat ?? uzak[b.ay]!.kmFiyat,
                donemBas: b.donemBas ?? uzak[b.ay]!.donemBas,
                donemBit: b.donemBit ?? uzak[b.ay]!.donemBit);
          }() else
            b
      ];
      bordro = birlestir(bordro, uzakBordro, (b) => b.ay);
      surus = birlestir(surus, (j['surus'] as List? ?? const []).map(Surus.oku).whereType<Surus>().toList(),
          (x) => x.anahtar);
      for (final e in ((j['bildirim'] as Map?) ?? const {}).entries) {
        if (!bildirimler.containsKey('${e.key}')) {
          bildirimler['${e.key}'] = '${e.value}';
          degisti = true;
        }
      }
      final uzakSirkette = {for (final x in (j['sirkette'] as List? ?? const [])) '$x'};
      if (!sirkette.containsAll(uzakSirkette)) {
        sirkette = {...sirkette, ...uzakSirkette};
        degisti = true;
      }
      if (kmFiyat == null && _fiyat(j['kmFiyat']) != null) {
        kmFiyat = _fiyat(j['kmFiyat']);
        degisti = true;
      }
      if (teslimKm == null && j['teslimKm'] is num) {
        teslimKm = (j['teslimKm'] as num).toDouble();
        degisti = true;
      }
      if (depoHacmi == null && _fiyat(j['depo']) != null) {
        depoHacmi = _fiyat(j['depo']);
        degisti = true;
      }
      if (degisti) await _yerelYaz();
      await VeriDeposu.ben.aracKaydet(_durumJson());
      drive = 'tamam';
    } catch (e) {
      drive = '$e';
    }
    notifyListeners();
  }

  Future<void> _yerelYaz() async {
    km.sort((a, b) => a.zaman.compareTo(b.zaman));
    yakit.sort((a, b) => a.tarih.compareTo(b.tarih));
    ceza.sort((a, b) => a.tarih.compareTo(b.tarih));
    surus.sort((a, b) => a.bas.compareTo(b.bas));
    final p = await SharedPreferences.getInstance();
    await p.setString(_anahtar, _durumJson());
  }

  Future<void> _kaydet() async {
    await _yerelYaz();
    notifyListeners();
    if (!_sunucuVar) return;
    try {
      await VeriDeposu.ben.aracKaydet(_durumJson());
      drive = 'tamam';
    } catch (e) {
      drive = '$e';
    }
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

  Future<void> yakitGuncelle(YakitKaydi eski, YakitKaydi yeni) async {
    final i = yakit.indexOf(eski);
    if (i < 0) return;
    yakit[i] = yeni;
    await _kaydet();
  }

  Future<void> yakitSil(YakitKaydi y) async {
    yakit.remove(y);
    await _kaydet();
  }

  Future<void> cezaEkle(CezaKaydi c) async {
    ceza.add(c);
    await _kaydet();
  }

  Future<void> cezaGuncelle(CezaKaydi eski, CezaKaydi yeni) async {
    final i = ceza.indexOf(eski);
    if (i < 0) return;
    ceza[i] = yeni;
    await _kaydet();
  }

  Future<void> cezaSil(CezaKaydi c) async {
    ceza.remove(c);
    await _kaydet();
  }

  BordroKesinti? bordroAy(String ay) {
    for (final b in bordro) {
      if (b.ay == ay) return b;
    }
    return null;
  }

  /// Ayın bordro kesintisini yazar; iki kalem de sıfırsa kaydı kaldırır.
  Future<void> bordroYaz(BordroKesinti b) async {
    bordro.removeWhere((x) => x.ay == b.ay);
    if (b.yakit > 0 || b.ceza > 0) bordro.add(b);
    bordro.sort((a, c) => a.ay.compareTo(c.ay));
    await _kaydet();
  }

  Future<void> bildirimKaydet(String ay) async {
    bildirimler[ay] = gunAnahtari(DateTime.now());
    await _kaydet();
  }

  /// Aracın şirkette kaldığı günleri ekler ya da kaldırır.
  Future<void> sirketteYaz(DateTime bas, DateTime son, {bool kaldir = false}) async {
    for (var g = DateTime(bas.year, bas.month, bas.day); !g.isAfter(son); g = DateTime(g.year, g.month, g.day + 1)) {
      kaldir ? sirkette.remove(gunAnahtari(g)) : sirkette.add(gunAnahtari(g));
    }
    await _kaydet();
  }

  Future<void> ayarYaz({double? fiyat, double? teslim, double? depo}) async {
    kmFiyat = fiyat != null && fiyat > 0 ? fiyat : null;
    teslimKm = teslim != null && teslim >= 0 ? teslim : null;
    depoHacmi = depo != null && depo > 0 ? depo : null;
    await _kaydet();
  }

  /// En son bilinen gösterge değeri (km okumaları ve akaryakıt alımları).
  int? get guncelKm {
    final l = [for (final k in km) k.km, for (final y in yakit) if (y.km != null) y.km!];
    return l.isEmpty ? null : l.reduce((a, b) => a > b ? a : b);
  }

  /// En son bilinen gösterge değerinin okunduğu zaman.
  DateTime? get guncelZaman {
    final l = [for (final k in km) (k.km, k.zaman), for (final y in yakit) if (y.km != null) (y.km!, y.tarih)];
    return l.isEmpty ? null : l.reduce((a, b) => a.$1 > b.$1 ? a : b).$2;
  }

  // Puantaj (izin / resmî tatil) günleri: şirket kuralına göre varsayılan kullanım türü için.
  final Map<String, PuantajGunu> _pj = {};
  final Set<String> _pjAylar = {};

  PuantajGunu? puantajGunu(DateTime t) =>
      _pj['${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}'];

  /// Ayın puantajını bir kez okur; okunamazsa (sunucu yok vb.) yalnızca saat / hafta sonu kuralı uygulanır.
  Future<void> puantajYukle(DateTime ay) async {
    final a = ayAnahtari(ay);
    if (!_sunucuVar || !_pjAylar.add(a)) return;
    try {
      final j = await VeriDeposu.ben.puantajOku(a);
      for (final x in (j['satirlar'] as List? ?? const []).map(PuantajGunu.json).whereType<PuantajGunu>()) {
        final t = x.tarih;
        _pj['${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}'] = x;
      }
      notifyListeners();
    } catch (_) {
      _pjAylar.remove(a);
    }
  }

  // --- Şirket aracı bağlantısı (Bluetooth / Android Auto) -------------------
  // Android tarafındaki alıcı, seçilen aracın bağlanma / kopma anlarını "flutter.arac_bt_olaylar" anahtarına yazar.
  static const _kanal = MethodChannel('yonetim/arac_baglanti');
  List<AracBaglanti> baglantilar = [];
  String? baglantiAdi;

  Future<void> baglantiYukle() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    baglantiAdi = p.getString('arac_bt_ad');
    baglantilar = baglantiAraliklari(p.getString('arac_bt_olaylar') ?? '');
    notifyListeners();
  }

  /// Telefonla eşleşmiş Bluetooth cihazları; izin verilmediyse 'izin' hatası fırlatır.
  Future<List<({String ad, String adres})>> eslesmisCihazlar() async {
    final l = await _kanal.invokeListMethod<Map>('cihazlar') ?? const [];
    return [for (final m in l) (ad: '${m['ad']}', adres: '${m['adres']}')];
  }

  Future<void> aracSec(({String ad, String adres})? c) async {
    final p = await SharedPreferences.getInstance();
    if (c == null) {
      await p.remove('arac_bt_ad');
      await p.remove('arac_bt_adres');
    } else {
      await p.setString('arac_bt_ad', c.ad);
      await p.setString('arac_bt_adres', c.adres);
    }
    await baglantiYukle();
  }

  // --- Zaman Çizelgesi sürüşleri ------------------------------------------
  /// İçe aktarılan dosyadaki dönem için sürüşleri yeniler; önceki "şirket aracı değil" işaretleri korunur.
  Future<List<Surus>> surusAktar(List<Surus> yeni) async {
    if (yeni.isEmpty) return const [];
    await baglantiYukle();
    final isaret = {for (final x in surus) x.anahtar: x.sirket};
    final bas = yeni.first.bas, bit = yeni.last.bit;
    final l = [
      for (final x in yeni)
        isaret.containsKey(x.anahtar) ? x.degis(isaret[x.anahtar]!) : sirketAraciMi(x, baglantilar)
    ];
    surus = [
      ...surus.where((x) => x.bas.isBefore(bas) || x.bas.isAfter(bit)),
      ...l,
    ];
    await _kaydet();
    return l;
  }

  Future<void> surusIsaretle(Surus x, bool sirket) async {
    final i = surus.indexWhere((s) => s.anahtar == x.anahtar);
    if (i < 0) return;
    surus[i] = x.degis(sirket);
    await _kaydet();
  }

  /// Son km okuması (yeni okumada makul aralık için).
  int? get sonKm => km.isEmpty ? null : km.last.km;
}

/// Fotoğraftaki metni telefonun içinde okur (Google ML Kit); fotoğraf hiçbir yere gönderilmez.
/// Web'de boş metin döner (değer elle girilir). Okuma hatası, nedeni görülsün diye yukarı iletilir.
Future<String> fotograftanMetin(String yol) async {
  if (kIsWeb) return '';
  final okuyucu = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final r = await okuyucu.processImage(InputImage.fromFilePath(yol));
    return r.text;
  } finally {
    await okuyucu.close();
  }
}
