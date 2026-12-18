/// Birleşik Panel (16.12.2026): Hayvancılık, Tarım ve Mali göstergelerini tek ekranda, bütün kaynak dosyalardaki
/// değerleriyle yan yana toplar.
///
/// Kurallar:
/// * Hiçbir kaynak "esas" alınmaz (kullanıcı kararı). Aynı gösterge, çiftlik, dönem ve kalem için birden fazla kaynak
///   değer veriyorsa hepsi gösterilir; en büyük ile en küçük arasındaki fark toleransı aşarsa satır tutarsız sayılır.
/// * Panel yalnızca okur; kaynak dosyalara ve mevcut menülere dokunmaz.
/// * Hesaplar cihazda yapılır; yalnızca tutarsızlık listesi kontrol için uygulamanın kendi veri klasörüne yazılır
///   (panel_tutarsizlik.json, 18.12.2026 kararı).
///
/// KVKK: yalnızca çiftlik, dönem ve ürün bazında toplam sayı ve tutarlar alınır. Kişi adı, küpe numarası, plaka,
/// tedarikçi, fatura numarası ve personel bilgisi alınmaz.
library;

import 'dart:convert';

import 'ciftlik_rapor.dart';
import 'denge.dart';
import 'gelir_gider.dart';
import 'koordinasyon.dart';
import 'maliyet_takip.dart';
import 'model.dart' show CksParsel;
import 'ortak_kaynaklar.dart';
import 'rasyon.dart' show RsOzet;
import 'rasyon_sap.dart';
import 'faaliyet_raporu.dart';
import 'senaryo.dart';
import 'stok_suru.dart' show SuruHareketleri;
import 'uretim_karlilik.dart';

enum PanelAlani {
  hayvancilik('Hayvancılık'),
  tarim('Tarım'),
  mali('Mali');

  const PanelAlani(this.ad);
  final String ad;
}

/// Bir kaynak dosyanın bir gösterge için verdiği tek değer. [ay] = 0 ise yıllık değerdir.
class PanelDegeri {
  const PanelDegeri({
    required this.alan,
    required this.gosterge,
    required this.birim,
    required this.ciftlik,
    required this.yil,
    required this.ay,
    required this.kaynak,
    required this.deger,
    this.kalem = '',
    this.not = '',
    this.tolerans = 0.01,
    this.ondalik = 0,
    this.bilgi = false,
    this.altKume = false,
    this.karsilastirmaDisi = false,
    this.ustSinir,
  });

  final PanelAlani alan;

  /// Bilgi satırı: kaynakların farklı olması beklenir (ör. maliyet bazlı ve piyasa bazlı değerleme); tutarsızlık
  /// aranmaz, fark yalnızca gösterilir.
  final bool bilgi;

  /// Alt küme değeri: satırdaki diğer kaynakların bir parçasıdır (ör. rasyona tabi hayvanlar, toplam hayvan
  /// varlığının bir kısmıdır). Diğerlerinden az olması beklenir; yalnızca fazla olması tutarsızlıktır.
  final bool altKume;

  /// Yalnızca bilgi için gösterilen kaynak (ör. ÇKS beyanı, 17.12.2026 kararı): tutarsızlık hesabına girmez.
  final bool karsilastirmaDisi;

  /// Aralık değeri: kaynak tek bir sayı değil, [deger] ile [ustSinir] arasında bir tutar verir (ör. 602 hesabına bazen
  /// satış faturası da yazıldığından toplam gelir "net satış − 602" ile "net satış" arasındadır). Diğer kaynaklar bu
  /// aralıktaysa tutarlı sayılır.
  final double? ustSinir;
  final String gosterge, birim, ciftlik, kalem, kaynak, not;
  final int yil, ay;
  final double deger, tolerans;
  final int ondalik;

  /// Gösterge satırının anahtarı (kaynak hariç).
  String get anahtar => '${alan.name}|$gosterge|$ciftlik|$kalem|$yil|$ay';

  /// Değerin kendi anahtarı (değişiklik takibi için).
  String get kaynakAnahtari => '$anahtar|$kaynak';
}

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// Bugünün tarihi (testlerde değiştirilebilir).
DateTime Function() panelBugun = DateTime.now;

/// Ay henüz kapanmadı (bu ay ya da ileri): veriler tamamlanmadığından tutarsızlık sayılmaz (17.12.2026 kararı).
bool panelAcikAy(int yil, int ay) {
  if (ay == 0) return false;
  final b = panelBugun();
  return yil * 12 + ay >= b.year * 12 + b.month;
}

String panelDonemi(int yil, int ay) => ay == 0 ? '$yil yılı' : '${_aylar[(ay - 1).clamp(0, 11)]} $yil';

/// Aynı gösterge, çiftlik, dönem ve kalem için bütün kaynakların değerleri.
class PanelSatiri {
  PanelSatiri(List<PanelDegeri> l) : degerler = List.unmodifiable(l);
  final List<PanelDegeri> degerler;

  PanelDegeri get _ilk => degerler.first;
  PanelAlani get alan => _ilk.alan;
  String get gosterge => _ilk.gosterge;
  String get birim => _ilk.birim;
  String get ciftlik => _ilk.ciftlik;
  String get kalem => _ilk.kalem;
  int get yil => _ilk.yil;
  int get ay => _ilk.ay;
  int get ondalik => _ilk.ondalik;
  bool get bilgi => _ilk.bilgi;
  double get tolerans => _ilk.tolerans;
  String get donem => panelDonemi(yil, ay);
  int get siraNo => yil * 13 + ay;

  /// Karşılaştırmaya giren değerler (karşılaştırma dışı kaynaklar hariç).
  List<PanelDegeri> get _kiyas => [for (final d in degerler) if (!d.karsilastirmaDisi) d];
  double get enBuyuk => (_kiyas.isEmpty ? degerler : _kiyas).map((d) => d.deger).reduce((a, b) => a > b ? a : b);
  double get enKucuk => (_kiyas.isEmpty ? degerler : _kiyas).map((d) => d.deger).reduce((a, b) => a < b ? a : b);

  /// En büyük ile en küçük arasındaki fark, en büyüğe oranla.
  double get farkOrani {
    final b = enBuyuk.abs() > enKucuk.abs() ? enBuyuk.abs() : enKucuk.abs();
    return b == 0 ? 0 : (enBuyuk - enKucuk) / b;
  }

  bool get karsilastirilir => _kiyas.length >= 2;
  bool get acikAy => panelAcikAy(yil, ay);

  bool get tutarsiz {
    if (!karsilastirilir || bilgi || acikAy) return false;
    final ar = _kiyas.where((d) => d.ustSinir != null).toList();
    if (ar.isNotEmpty) {
      final a = ar.first, lo = a.deger < a.ustSinir! ? a.deger : a.ustSinir!, hi = a.deger < a.ustSinir! ? a.ustSinir! : a.deger;
      final pay = tolerans * (hi.abs() > lo.abs() ? hi.abs() : lo.abs());
      return _kiyas.any((d) => !identical(d, a) && (d.deger < lo - pay || d.deger > hi + pay));
    }
    final alt = _kiyas.where((d) => d.altKume).toList();
    if (alt.isNotEmpty) {
      final digerleri = _kiyas.where((d) => !d.altKume).map((d) => d.deger).toList();
      if (digerleri.isEmpty) return false;
      final ust = digerleri.reduce((a, b) => a > b ? a : b);
      return alt.any((d) => d.deger > ust * (1 + tolerans));
    }
    return tolerans == 0 ? enBuyuk != enKucuk : farkOrani > tolerans;
  }

  /// Bilinen olası farklılık nedeni (kararı kullanıcıya bırakan açıklama).
  String get olasiNeden => panelOlasiNeden(gosterge, kalem, [for (final d in degerler) d.kaynak]);

  /// Esas kaynak: göstergenin resmi kaynağı satırda varsa o, yoksa öncelik sırasındaki ilk kaynak.
  PanelDegeri? get esas {
    if (_kiyas.isEmpty) return null;
    for (final g in ortakGostergeler) {
      if (g.ad == gosterge) {
        for (final d in _kiyas) {
          if (d.kaynak == g.resmi.ad) return d;
        }
      }
    }
    int sira(PanelDegeri d) {
      final i = panelKaynakOnceligi.indexWhere((k) => d.kaynak.startsWith(k));
      return i < 0 ? panelKaynakOnceligi.length : i;
    }

    final l = [..._kiyas]..sort((a, b) => sira(a).compareTo(sira(b)));
    return l.first;
  }

  /// Esas kaynaktan farklı olan (düzeltilmesi gereken) kaynaklar.
  List<PanelDegeri> get farkliKaynaklar {
    final e = esas;
    if (e == null) return const [];
    final lo = e.ustSinir == null ? e.deger : (e.deger < e.ustSinir! ? e.deger : e.ustSinir!);
    final hi = e.ustSinir == null ? e.deger : (e.deger < e.ustSinir! ? e.ustSinir! : e.deger);
    final l = <PanelDegeri>[];
    for (final d in _kiyas) {
      if (identical(d, e)) continue;
      final pay = tolerans * (d.deger.abs() > hi.abs() ? d.deger.abs() : hi.abs());
      final fark = d.altKume ? d.deger > hi + pay : (tolerans == 0 ? (d.deger < lo || d.deger > hi) : (d.deger < lo - pay || d.deger > hi + pay));
      if (fark) l.add(d);
    }
    return l;
  }

  /// Tutarsız satır için yapılacak iş: esas kaynak ve düzeltilmesi gereken kaynakların sorumlu dosyası (18.12.2026 kararı).
  String get neYapilmali {
    final e = esas;
    if (e == null) return '';
    final f = farkliKaynaklar;
    if (f.isEmpty) return 'Esas kaynak: ${e.kaynak}. Kaynaklar arasındaki fark küçük; ay kapanışında yeniden kontrol edilmeli.';
    final isler = [for (final d in f) '${d.kaynak} → ${panelKaynakSorumlusu(d.kaynak)} kontrol edilip düzeltilmeli'];
    return 'Esas kaynak: ${e.kaynak}. ${isler.join('; ')}.';
  }
}

/// Resmi kaynağı tanımlı olmayan göstergelerde esas kaynak öncelik sırası (muhasebe ve SAP önce, el ile tutulan dosyalar sonra).
const panelKaynakOnceligi = [
  'Çiftlik Sonuçları',
  'Mali Raporlar gelir dökümü',
  'Sürü Envanteri',
  'Muhasebe gider ve yem kayıtları',
  'SAP rasyon tüketimi',
  'Tarımsal Faaliyet',
  'Günlük raporlar',
  'Yem tüketimi dosyası',
  'Sağlık ve Veteriner',
  'Sürü Hareketleri',
  'Sayım Tutanakları',
  'Faaliyet raporu',
  'Maliyet Takip',
];

/// Kaynağın dayandığı dosya ya da kayıt (rol düzeyinde; kişi adı içermez).
String panelKaynakSorumlusu(String k) {
  for (final b in Bolum.values) {
    if (k == b.ad || k.startsWith('${b.ad} ·')) return '"${b.kaynak}"';
  }
  if (k == 'Mali Raporlar gelir dökümü') return 'SAP satış raporu (Mali Raporlar klasörü)';
  if (k == yemTuketimiKaynagi) return 'aylık YEM TÜKETİMİ dosyası';
  if (k == faaliyetKaynagi) return 'aylık faaliyet raporu';
  if (k == 'Süt kontrol dosyası') return 'süt kontrol dosyası';
  if (k == sapRasyonKaynagi) return 'SAP besi-düve yem tüketimi kaydı';
  if (k.startsWith('Tarımsal Faaliyet')) return 'Tarımsal Faaliyet dosyası';
  return k;
}

String panelOlasiNeden(String gosterge, String kalem, List<String> kaynaklar) {
  if (gosterge == sutSatisFiyati && kaynaklar.contains(Bolum.maliyetTakip.ad)) {
    return 'Maliyet Takip fiyatı SAP\'deki alacak belgelerini (süt satışından düşülen tutarlar) içermiyor olabilir.';
  }
  if ((gosterge == 'Süt satış geliri' || gosterge == sutSatisFiyati) && kaynaklar.contains('Mali Raporlar gelir dökümü') &&
      kaynaklar.contains(Bolum.ciftlikSonuclari.ad)) {
    return 'SAP satış raporu fatura tarihine, muhasebe ise kayıt dönemine göre toplanır; fiyat farkı ya da alacak belgesi ayrı ayda kaydedilmiş olabilir.';
  }
  if (gosterge == 'Toplam gelir') {
    return 'Gelir tablosundaki 602-Diğer gelirler (destek, sigorta vb.) karşılaştırmada net satıştan düşülür; kalan fark '
        'grup içi satışlardan ya da fatura ile muhasebe kaydının farklı aylara düşmesinden kaynaklanabilir.';
  }
  if (gosterge == rasyonaTabiHayvan) {
    return 'Rasyon yalnızca rasyonla beslenen grupları sayar; sütle beslenen buzağılar, revirdeki ve ayrı grubu olmayan '
        'hayvanlar hayvan varlığında yer alır. Rasyon sayısının hayvan varlığını aşması rasyon dosyasının güncel olmadığını gösterir.';
  }
  if (gosterge == 'Ekim alanı' && kaynaklar.contains('ÇKS beyanı')) {
    return 'ÇKS beyanı yalnızca bilgi için gösterilir, tutarsızlık hesabına girmez (tapu parseli bazındadır; işletme dosyaları fiilen ekilen alanı gösterir).';
  }
  return '';
}

/// Paneldeki bütün satırlar ve süzgeçler.
class BirlesikPanel {
  BirlesikPanel(Iterable<PanelDegeri> degerler, {this.hatalar = const {}, this.denge = const []}) {
    final g = <String, List<PanelDegeri>>{};
    for (final d in degerler) {
      final l = g.putIfAbsent(d.anahtar, () => []);
      // Aynı kaynak aynı satıra iki kez değer verirse toplanır (ör. aynı ayın iki faturası).
      final i = l.indexWhere((x) => x.kaynak == d.kaynak);
      if (i < 0) {
        l.add(d);
      } else {
        final o = l[i];
        l[i] = PanelDegeri(alan: o.alan, gosterge: o.gosterge, birim: o.birim, ciftlik: o.ciftlik, yil: o.yil, ay: o.ay,
            kaynak: o.kaynak, deger: o.deger + d.deger, kalem: o.kalem, not: o.not, tolerans: o.tolerans, ondalik: o.ondalik,
            bilgi: o.bilgi, altKume: o.altKume, karsilastirmaDisi: o.karsilastirmaDisi,
            ustSinir: o.ustSinir == null && d.ustSinir == null ? null : (o.ustSinir ?? o.deger) + (d.ustSinir ?? d.deger));
      }
    }
    satirlar = [for (final l in g.values) PanelSatiri(l)]
      ..sort((a, b) {
        final t = b.siraNo.compareTo(a.siraNo);
        if (t != 0) return t;
        final x = a.alan.index.compareTo(b.alan.index);
        if (x != 0) return x;
        final y = a.gosterge.compareTo(b.gosterge);
        if (y != 0) return y;
        final z = _ciftlikSirasi(a.ciftlik).compareTo(_ciftlikSirasi(b.ciftlik));
        return z != 0 ? z : a.kalem.compareTo(b.kalem);
      });
  }

  late final List<PanelSatiri> satirlar;

  /// Okunamayan kaynaklar (kaynak adı → hata).
  final Map<String, String> hatalar;

  /// Denge kontrolleri (sürü, yem), en yeni dönem önce.
  final List<DengeSatiri> denge;

  List<DengeSatiri> dengeSuz({String? tur, String? ciftlik, int? yil, int? ay, bool yalnizTutarsiz = false}) => [
        for (final d in denge)
          if ((tur == null || d.tur == tur) &&
              (ciftlik == null || d.ciftlik == ciftlik) &&
              (yil == null || d.yil == yil) &&
              (ay == null || d.ay == ay) &&
              (!yalnizTutarsiz || d.tutarsiz || d.eksik.isNotEmpty))
            d
      ]..sort((a, b) {
          final t = b.siraNo.compareTo(a.siraNo);
          if (t != 0) return t;
          final u = a.tur.compareTo(b.tur);
          if (u != 0) return u;
          final c = _ciftlikSirasi(a.ciftlik).compareTo(_ciftlikSirasi(b.ciftlik));
          if (c != 0) return c;
          final f = (b.fark ?? 0).abs().compareTo((a.fark ?? 0).abs());
          return f != 0 ? f : a.kaynak.compareTo(b.kaynak);
        });

  List<PanelDegeri> get degerler => [for (final s in satirlar) ...s.degerler];
  List<String> get ciftlikler => {for (final s in satirlar) s.ciftlik}.toList()..sort((a, b) => _ciftlikSirasi(a).compareTo(_ciftlikSirasi(b)));
  List<int> get yillar => {for (final s in satirlar) s.yil}.toList()..sort((a, b) => b.compareTo(a));

  /// [ay] = null: yılın bütün ayları ve yıllık satırlar; 0: yalnızca yıllık satırlar.
  List<PanelSatiri> suz({PanelAlani? alan, String? ciftlik, int? yil, int? ay, bool yalnizTutarsiz = false, bool yalnizKarsilastirilan = true}) => [
        for (final s in satirlar)
          if ((alan == null || s.alan == alan) &&
              (ciftlik == null || s.ciftlik == ciftlik) &&
              (yil == null || s.yil == yil) &&
              (ay == null || s.ay == ay) &&
              (!yalnizKarsilastirilan || s.karsilastirilir) &&
              (!yalnizTutarsiz || s.tutarsiz))
            s
      ];
}

/// Gelir tablosundaki "Çiftliklerimiz (ESK hariç)" toplamı: ESK-Taşağıl besi hizmeti dahil değildir.
const kBirimToplami = 'Çiftliklerimiz (ESK-Taşağıl hariç)';

const _ciftlikSira = ['Şekersüt', 'Pan-Gev', 'Aslım', 'Taşağıl', 'Fidanlık', 'Tarımsal Alan', kBirimToplami, 'Tüm çiftlikler'];
int _ciftlikSirasi(String c) {
  final i = _ciftlikSira.indexOf(c);
  return i < 0 ? 99 : i;
}

String _katla(String t) => t
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('i̇', 'i')
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

/// Çiftlik adı (Fidanlık dahil). Tanınmayan ad için null.
String? panelCiftligi(String ad) {
  if (_katla(ad).contains('fidan')) return 'Fidanlık';
  return koordinasyonCiftligi(ad);
}

/// Tarım ürün adı (ortak). Sap / saman balyası ayrı ürün sayılır; tanınmayan ad için null.
String? panelUrunu(String ad) {
  final s = _katla(ad);
  if (s.contains('yonca')) return 'Yonca';
  if (s.contains('sap') || s.contains('saman') || (s.contains('balya') && (s.contains('arpa') || s.contains('bugday')))) {
    return 'Sap balyası';
  }
  if (s.contains('pancar')) return 'Şeker pancarı';
  if (s.contains('patates')) return 'Patates';
  if (s.contains('silaj') || s.contains('misir')) return 'Mısır silajı';
  if (s.contains('tritikale') || s.contains("4'lu") || s.contains('4 lu') || s.contains('4lu')) return 'Tritikale';
  if (s.contains('arpa')) return 'Arpa';
  if (s.contains('bugday')) return 'Buğday';
  if (s.contains('hurda')) return 'Hurda';
  return null;
}

double? _tonaj(Object? x) {
  if (x is num) return x.toDouble();
  final s = '$x'.trim();
  if (s.isEmpty || s == '-') return null;
  // "3.956,300" (ton, binlik nokta) → 3 956 300 kg; "693.550" (kg, binlik nokta) → 693 550 kg.
  final virgul = s.contains(',');
  final v = double.tryParse(s.replaceAll('.', '').replaceAll(',', '.'));
  if (v == null) return null;
  return virgul ? v * 1000 : v;
}

// ---------------------------------------------------------------------------------------------------------------------
// Kurulum: kaynak verilerinden panel değerleri.

/// Ortak Veri Merkezi'nin (hayvancılık) olguları. Tutar (₺) göstergeleri Mali alanına alınır. Maliyet Takip
/// tablosundaki hayvan sayısı ay ortalaması olduğundan ay sonu varlığıyla değil, Sürü Hareketleri'nin ay
/// ortalamasıyla karşılaştırılır.
const rasyonaTabiHayvan = 'Rasyona tabi hayvan';

/// [sapAylari]: SAP rasyon tüketim raporu olan "çiftlik|yıl|ay" anahtarları (o aylarda da ay sonu varlık yanına konur).
List<PanelDegeri> merkezDegerleri(OrtakVeriMerkezi m, {Set<String> sapAylari = const {}}) {
  final l = <PanelDegeri>[];
  // Rasyon dosyası her ay kopyalanan plan/reçetedir (17.12.2026 kararı): hayvan sayısı yalnızca bilgi olarak, ay
  // ortalaması satırında gösterilir; gerçek grup sayıları YEM TÜKETİMİ dosyasından gelir (yemTuketimiDegerleri).
  for (final o in m.olgular) {
    if (o.gosterge != G.hayvan || o.bolum != Bolum.rasyonYem) continue;
    l.add(PanelDegeri(
        alan: PanelAlani.hayvancilik,
        gosterge: hayvanOrtalamasi,
        birim: 'baş',
        ciftlik: o.ciftlik,
        yil: o.yil,
        ay: o.ay,
        kaynak: 'Rasyon dosyası (plan)',
        deger: o.deger,
        not: 'Aylık rasyon planı; hayvan sayısı karşılaştırmaya girmez',
        tolerans: 0.03,
        karsilastirmaDisi: true));
  }
  for (final o in m.olgular) {
    if (o.gosterge == G.hayvan && o.bolum == Bolum.rasyonYem) continue;
    final g = gostergeTanimi(o.gosterge);
    final ortalama = o.gosterge == G.hayvan && o.bolum == Bolum.maliyetTakip;
    l.add(PanelDegeri(
        alan: g.birim == '₺' ? PanelAlani.mali : PanelAlani.hayvancilik,
        gosterge: ortalama ? hayvanOrtalamasi : g.ad,
        birim: g.birim,
        ciftlik: o.ciftlik,
        yil: o.yil,
        ay: o.ay,
        kaynak: o.bolum.ad,
        deger: o.deger,
        not: o.not,
        tolerans: ortalama ? 0.03 : g.tolerans,
        ondalik: g.ondalik));
    if (o.gosterge == G.hayvan && !ortalama && sapAylari.contains('${o.ciftlik}|${o.yil}|${o.ay}')) {
      l.add(PanelDegeri(
          alan: PanelAlani.hayvancilik,
          gosterge: rasyonaTabiHayvan,
          birim: 'baş',
          ciftlik: o.ciftlik,
          yil: o.yil,
          ay: o.ay,
          kaynak: o.bolum.ad,
          deger: o.deger,
          not: 'Toplam hayvan varlığı (ay sonu)',
          tolerans: 0.03));
    }
  }
  return l;
}

/// Sürü Hareketleri: "TÜM SÜRÜ" satırı (tabloda yazdığı gibi aylık ortalama).
List<PanelDegeri> suruOrtalamaDegerleri(SuruHareketleri sh) => [
      for (final ck in sh.veri.keys)
        if (koordinasyonCiftligi(ck) case final c?)
          for (final y in sh.veri[ck]!.keys)
            for (var a = 1; a <= 12; a++)
              if (sh.deger(ck, y, a, 'TÜM SÜRÜ') case final v? when v > 0)
                PanelDegeri(
                    alan: PanelAlani.hayvancilik,
                    gosterge: hayvanOrtalamasi,
                    birim: 'baş',
                    ciftlik: c,
                    yil: y,
                    ay: a,
                    kaynak: Bolum.suruHareketleri.ad,
                    deger: v,
                    not: 'SÜRÜ HAREKETLERİ tablosu (aylık ortalama)',
                    tolerans: 0.03),
    ];

const rasyonaTabiSagmalHaric = 'Rasyona tabi hayvan (sağmal hariç)';
const hayvanOrtalamasi = 'Hayvan sayısı (ay ortalaması)';
const yemTuketimiKaynagi = 'Yem tüketimi dosyası';
const faaliyetKaynagi = 'Faaliyet raporu';

/// YEM TÜKETİMİ dosyası (17.12.2026 kararı): "rasyona göre tüketim" tablosundaki grup sayıları ayın ortalamasıdır ve
/// rasyona tabi hayvanın kaynağıdır. Toplam ay ortalaması satırına, sağmal gruplar sağmal ortalaması satırına girer.
List<PanelDegeri> yemTuketimiDegerleri(List<RsOzet> tuketimler) {
  final l = <PanelDegeri>[];
  for (final t in tuketimler) {
    final c = koordinasyonCiftligi(t.ciftlik);
    if (c == null) continue;
    if (t.hayvan > 0) {
      l.add(PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: hayvanOrtalamasi, birim: 'baş', ciftlik: c, yil: t.yil, ay: t.ay,
          kaynak: yemTuketimiKaynagi, deger: t.hayvan, tolerans: 0.03, not: 'Rasyona göre tüketim tablosu (grupların ay ortalaması)'));
    }
    if (t.sagmalBas > 0) {
      final g = gostergeTanimi(G.sagmal);
      l.add(PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: g.ad, birim: g.birim, ciftlik: c, yil: t.yil, ay: t.ay,
          kaynak: yemTuketimiKaynagi, deger: t.sagmalBas, tolerans: 0.05, not: 'Sağmal (laktasyondaki) gruplar'));
    }
  }
  return l;
}

/// Aylık faaliyet raporu (17.12.2026 kararı): sağılan ortalama hayvan, doğum, ölüm ve kesim (normal + zorunlu +
/// inek-düve) çiftlik bazında kontrol kaynağıdır.
List<PanelDegeri> faaliyetDegerleri(FaaliyetRaporu? f) {
  final l = <PanelDegeri>[];
  for (final a in f?.aylar ?? const <FaaliyetAyi>[]) {
    for (final e in a.ciftlikler.entries) {
      final c = koordinasyonCiftligi(e.key) ?? e.key, v = e.value;
      void ekle(String anahtar, double? deger, String not) {
        if (deger == null) return;
        final g = gostergeTanimi(anahtar);
        l.add(PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: g.ad, birim: g.birim, ciftlik: c, yil: a.yil, ay: a.ay,
            kaynak: faaliyetKaynagi, deger: deger, tolerans: anahtar == G.sagmal ? 0.05 : g.tolerans, ondalik: g.ondalik, not: not));
      }

      if ((v['sagilanOrt'] ?? 0) > 0) ekle(G.sagmal, v['sagilanOrt'], 'Aylık sağılan ortalama hayvan sayısı');
      ekle(G.dogum, v['dogum'], 'Doğum ve ölümler tablosu');
      ekle(G.olum, v['olum'], 'Doğum ve ölümler tablosu (toplam ölüm)');
      final k = [v['kesimNormal'], v['kesimZorunlu'], v['kesimInekDuve']].whereType<double>();
      if (k.isNotEmpty) ekle(G.kesim, k.fold<double>(0, (t, x) => t + x), 'Normal + zorunlu besi kesimi + inek-düve kesimi');
    }
  }
  return l;
}

/// Süt kontrol dosyası (ortak drive "YIL SÜT ORTALAMASI" sayfası): çiftlik bazında aylık sağılan hayvan sayısı.
List<PanelDegeri> sutKontrolSagilanDegerleri(OrtakKaynaklar? o) {
  final l = <PanelDegeri>[];
  final sk = o?.bolum('sutKontrol');
  if (sk == null || sk.isEmpty) return l;
  final yil = int.tryParse(RegExp(r'(20\d{2})').firstMatch('${sk['sayfa'] ?? ''}')?.group(1) ?? '');
  if (yil == null) return l;
  final g = gostergeTanimi(G.sagmal);
  for (final r in (sk['satirlar'] is List ? sk['satirlar'] as List : const [])) {
    if (r is! Map || '${r['gosterge']}'.trim() != 'Sağılan Hayvan Sayısı' || r['aylar'] is! List) continue;
    final c = koordinasyonCiftligi('${r['blok']}');
    if (c == null) continue;
    final aylar = r['aylar'] as List;
    for (var i = 0; i < aylar.length && i < 12; i++) {
      if (aylar[i] is num && (aylar[i] as num) > 0) {
        l.add(PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: g.ad, birim: g.birim, ciftlik: c, yil: yil, ay: i + 1,
            kaynak: 'Süt kontrol dosyası', deger: (aylar[i] as num).toDouble(), tolerans: 0.05, not: '${sk['sayfa']} · sağılan hayvan sayısı'));
      }
    }
  }
  return l;
}
const sapRasyonKaynagi = 'SAP rasyon tüketimi';

/// Rasyon dosyasında sağmal (laktasyon, kuru, close-up) grubu: SAP rasyon raporunda bu gruplar yoktur.
bool sagmalGrubu(String ad) {
  final a = ad.toUpperCase();
  return ['SAĞMAL', 'SAGMAL', 'VERİM', 'VERIM', 'CLOSE', 'KURU', 'TAZE', 'İNEK', 'INEK', 'LAKTASYON'].any(a.contains);
}

/// SAP Çiftlik Rasyon Tüketim Raporu: aylık farklı hayvan sayısı (besi, düve, buzağı). İki göstergede yer alır:
/// "Rasyona tabi hayvan" (ay sonu varlığın alt kümesi) ve "sağmal hariç" (YEM TÜKETİMİ dosyasının sağmal dışı grupları;
/// dosyada kuru/close-up grupları da olduğundan SAP sayısı bunların alt kümesidir).
List<PanelDegeri> rasyonSapDegerleri({RasyonSap? sap, List<RsOzet> tuketimler = const []}) {
  final l = <PanelDegeri>[];
  if (sap == null) return l;
  for (final e in sap.hayvan.entries) {
    final p = e.key.split('|'), c = dengeUretimYerleri[p[0]];
    final y = int.parse(p[1]), a = int.parse(p[2]);
    if (c == null || e.value <= 0) continue;
    final gr = [for (final g in sap.gruplar) if (g.uretimYeri == p[0] && g.yil == y && g.ay == a) '${g.cins} ${g.hayvan}'];
    final not = 'Besi, düve ve buzağı (sağmal hariç)${gr.isEmpty ? '' : ': ${gr.join(', ')}'}';
    PanelDegeri d(String g) => PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: g, birim: 'baş', ciftlik: c, yil: y, ay: a,
        kaynak: sapRasyonKaynagi, deger: e.value.toDouble(), not: not, tolerans: 0.05, altKume: true);
    l.add(d(rasyonaTabiHayvan));
    l.add(d(rasyonaTabiSagmalHaric));
  }
  for (final t in tuketimler) {
    final c = koordinasyonCiftligi(t.ciftlik);
    if (c == null || t.hayvan <= 0) continue;
    final uy = dengeUretimYerleri.entries.where((e) => e.value == c).firstOrNull?.key;
    if (uy == null || !sap.hayvan.containsKey('$uy|${t.yil}|${t.ay}')) continue;
    l.add(PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: rasyonaTabiSagmalHaric, birim: 'baş', ciftlik: c, yil: t.yil, ay: t.ay,
        kaynak: yemTuketimiKaynagi, deger: t.hayvan - t.sagmalBas, tolerans: 0.05,
        not: 'Sağmal dışı gruplar (kuru/close-up dahil; grupların ay ortalaması)'));
  }
  return l;
}

const sutSatisFiyati = 'Süt satış fiyatı';

/// Süt satışı (18.12.2026 kararı): SAP satış raporu (Mali Raporlar gelir dökümü) ana kaynaktır; ÇİFTLİKLER SATIŞ › SÜT
/// SATIŞI e-faturaları güncel tutulmadığından kullanılmaz. Tutar: teslim faturaları + fiyat farkı − alacak belgeleri
/// (KDV hariç); litre: yalnızca teslim faturaları (sunucu sürüm 3; eski veride dekont miktarı litreyi şişirdiğinden
/// litre ve fiyat alınmaz); fiyat = tutar / litre. Çiftlik Sonuçları (muhasebe) ile karşılaştırılır.
List<PanelDegeri> sutSatisDegerleri({CiftlikRaporu? rapor, GelirGider? gg}) {
  final l = <PanelDegeri>[];
  PanelDegeri d(String g, String birim, String c, int y, int a, String k, double v, String not) => PanelDegeri(
      alan: g == 'Süt satış geliri' ? PanelAlani.mali : PanelAlani.hayvancilik,
      gosterge: g,
      birim: birim,
      ciftlik: c,
      yil: y,
      ay: a,
      kaynak: k,
      deger: v,
      not: not,
      tolerans: 0.01);
  for (final b in rapor?.birim ?? const <BirimAy>[]) {
    final c = b.urun.startsWith('Süt') ? koordinasyonCiftligi(b.urun) : null;
    if (c == null || b.tutarsiz) continue;
    if (b.satisMiktar > 0) l.add(d('Süt satışı', 'L', c, b.yil, b.ayNo, Bolum.ciftlikSonuclari.ad, b.satisMiktar, 'Satılan mamul maliyeti satış miktarı'));
    if (b.satisTl > 0) l.add(d('Süt satış geliri', '₺', c, b.yil, b.ayNo, Bolum.ciftlikSonuclari.ad, b.satisTl, 'Gelir tablosu'));
  }
  const k = 'Mali Raporlar gelir dökümü';
  for (final e in (gg?.sutAylari() ?? const {}).entries) {
    final (ad, y, a) = e.key;
    final (tutar, litre) = e.value;
    final c = koordinasyonCiftligi(ad);
    if (c == null) continue;
    if (tutar != 0) l.add(d('Süt satış geliri', '₺', c, y, a, k, tutar, 'SAP satış raporu (KDV hariç; fiyat farkı ve alacak belgeleri dahil)'));
    if (gg!.teslimMiktari && litre > 0) {
      l.add(d('Süt satışı', 'L', c, y, a, k, litre, 'SAP satış raporu: teslim faturaları'));
      l.add(PanelDegeri(alan: PanelAlani.hayvancilik, gosterge: sutSatisFiyati, birim: '₺/L', ciftlik: c, yil: y, ay: a, kaynak: k,
          deger: tutar / litre, tolerans: 0.03, ondalik: 2, not: 'SAP satış raporu: net tutar / teslim litresi'));
    }
  }
  return l;
}

/// Tarım ürün satışları (Mali): aylık muhasebe satış detayı ↔ Mali Raporlar dökümü; yıllık Çiftlik Sonuçları ↔ Mali
/// Raporlar (Çiftlik Sonuçları'nın kapsadığı aylarla). ÇİFTLİKLER SATIŞ e-faturaları güncel tutulmadığından
/// kullanılmaz (18.12.2026 kararı).
List<PanelDegeri> urunSatisDegerleri({CiftlikRaporu? rapor, GelirGider? gg}) {
  final l = <PanelDegeri>[];
  const tum = 'Tüm çiftlikler';
  PanelDegeri d(String g, String birim, String u, int y, int a, String k, double v, String not) => PanelDegeri(
      alan: PanelAlani.mali, gosterge: g, birim: birim, ciftlik: tum, kalem: u, yil: y, ay: a, kaynak: k, deger: v, not: not, tolerans: 0.01);
  // Çiftlik Sonuçları'nın kapsadığı son ay (yıl bazında).
  final son = <int, int>{};
  for (final b in rapor?.birim ?? const <BirimAy>[]) {
    if (b.ayNo > (son[b.yil] ?? 0)) son[b.yil] = b.ayNo;
  }
  for (final t in rapor?.tarim ?? const <TarimUrun>[]) {
    final u = panelUrunu(t.urun), s = son[t.yil];
    if (u == null || s == null) continue;
    final not = 'Ocak–${_aylar[s - 1]} ${t.yil}';
    if (t.satisKg > 0) l.add(d('Ürün satış miktarı', 'kg', u, t.yil, 0, Bolum.ciftlikSonuclari.ad, t.satisKg, not));
    if (t.satisTl > 0) l.add(d('Ürün satış geliri', '₺', u, t.yil, 0, Bolum.ciftlikSonuclari.ad, t.satisTl, not));
  }
  // Muhasebe satış detayı (Çiftlik Raporları › Satış): aylık, ürün bazında; SAP satış raporuyla karşılaştırılır (18.12.2026).
  for (final x in rapor?.satis ?? const <CrSatisSatiri>[]) {
    final u = x.tesvik ? null : panelUrunu(x.ad);
    if (u == null) continue;
    if (x.kg > 0) l.add(d('Ürün satış miktarı', 'kg', u, x.yil, x.ay, Bolum.ciftlikSonuclari.ad, x.kg, 'Muhasebe satış detayı (net kg)'));
    if (x.tl != 0) l.add(d('Ürün satış geliri', '₺', u, x.yil, x.ay, Bolum.ciftlikSonuclari.ad, x.tl, 'Muhasebe satış detayı (net tutar)'));
  }
  for (final g in gg?.gelir ?? const <GelirSatiri>[]) {
    final u = panelUrunu(g.urun);
    if (u == null) continue;
    if (_katla(g.birim) == 'kg' && g.miktar > 0) {
      l.add(d('Ürün satış miktarı', 'kg', u, g.yil, g.ay, 'Mali Raporlar gelir dökümü', g.miktar, 'SAP gelir dökümü'));
    }
    if (g.net != 0) l.add(d('Ürün satış geliri', '₺', u, g.yil, g.ay, 'Mali Raporlar gelir dökümü', g.net, 'SAP gelir dökümü (KDV hariç)'));
    final s = son[g.yil];
    if (s != null && g.ay <= s) {
      final not = 'Ocak–${_aylar[s - 1]} ${g.yil}';
      if (_katla(g.birim) == 'kg' && g.miktar > 0) l.add(d('Ürün satış miktarı', 'kg', u, g.yil, 0, 'Mali Raporlar gelir dökümü', g.miktar, not));
      if (g.net != 0) l.add(d('Ürün satış geliri', '₺', u, g.yil, 0, 'Mali Raporlar gelir dökümü', g.net, not));
    }
  }
  return l;
}

/// Tarım: ekim alanı ve üretim (hasat yılı bazında, çiftlik × ürün).
List<PanelDegeri> tarimDegerleri({
  TarimsalUretim? tf,
  OrtakKaynaklar? ortak,
  MaliyetTakip? mt,
  int? mtYili,
  List<CksParsel> cks = const [],
}) {
  final l = <PanelDegeri>[];
  PanelDegeri d(String g, String birim, String c, String u, int y, String k, double v, String not, double tol) => PanelDegeri(
      alan: PanelAlani.tarim, gosterge: g, birim: birim, ciftlik: c, kalem: u, yil: y, ay: 0, kaynak: k, deger: v, not: not, tolerans: tol);
  const alan = 'Ekim alanı', uretim = 'Üretim';
  final tfYil = int.tryParse(tf?.yilBasligi ?? '');
  if (tf != null && tfYil != null) {
    final k = 'Tarımsal Faaliyet (${tf.dosya.trim()})';
    for (final c in tf.ciftlikler) {
      final cf = panelCiftligi(c.ciftlik);
      if (cf == null) continue;
      for (final u in c.urunler) {
        final ur = panelUrunu(u.ad);
        if (ur == null) continue;
        if (u.dekar > 0) l.add(d(alan, 'da', cf, ur, tfYil, k, u.dekar, u.alt, 0.01));
        if (u.toplamVerim > 0) l.add(d(uretim, 'kg', cf, ur, tfYil, k, u.toplamVerim, u.alt, 0.01));
      }
    }
  }
  if (ortak != null) {
    // Kantar kayıtları panelde gösterilmez (18.12.2026 kararı); yalnızca ÖZET satırının hasat yılını bulmak için okunur.
    final yilBul = <String, int>{};
    for (final x in ortak.liste('kabaYem', 'kantar')) {
      if (x['disAlim'] == true) continue;
      final ay = '${x['ay'] ?? ''}', y = int.tryParse(ay.split('-').first);
      final c = panelCiftligi('${x['ciftlik'] ?? ''}'), u = panelUrunu('${x['urun'] ?? ''}'), kg = sayiAl(x['kg']);
      if (y == null || y < 2000 || c == null || u == null || kg == null || kg <= 0) continue;
      final ky = '$c|$u';
      if (y > (yilBul[ky] ?? 0)) yilBul[ky] = y;
    }
    for (final x in ortak.liste('kabaYem', 'ozet')) {
      final c = panelCiftligi('${x['ciftlik'] ?? ''}'), u = panelUrunu('${x['urun'] ?? ''}');
      if (c == null || u == null) continue;
      // ÖZET sayfasında yıl yazmaz: aynı çiftlik ve ürünün en son kantar yılı; kantar yoksa Tarımsal Faaliyet yılı.
      final y = yilBul['$c|$u'] ?? tfYil;
      if (y == null) continue;
      const k = 'Kaba Yem İcmali (ÖZET)';
      // ÖZET sayfasındaki dekarlar güncellenmiyor (17.12.2026 kullanıcı tespiti): yalnızca bilgi, karşılaştırmaya girmez.
      if (sayiAl(x['dekar']) case final v? when v > 0) {
        l.add(PanelDegeri(alan: PanelAlani.tarim, gosterge: alan, birim: 'da', ciftlik: c, kalem: u, yil: y, ay: 0, kaynak: k, deger: v,
            tolerans: 0.01, karsilastirmaDisi: true, not: 'ÖZET sayfası dekarı güncel değil (bilgi; karşılaştırmaya girmez)'));
      }
      // Tonajlar da güncel olmayabilir; gerçek tonaj Tarımsal Faaliyet dosyasındadır (17.12.2026 kullanıcı kararı).
      if (_tonaj(x['tonaj']) case final v? when v > 0) {
        l.add(PanelDegeri(alan: PanelAlani.tarim, gosterge: uretim, birim: 'kg', ciftlik: c, kalem: u, yil: y, ay: 0, kaynak: k, deger: v,
            tolerans: 0.01, karsilastirmaDisi: true, not: 'ÖZET sayfası tonajı güncel olmayabilir (bilgi; esas: Tarımsal Faaliyet)'));
      }
    }
  }
  if (mt != null && mtYili != null) {
    for (final e in mt.ekilis) {
      final c = panelCiftligi(e.ciftlik), u = panelUrunu(e.urun);
      if (c == null || u == null || (e.dekar ?? 0) <= 0) continue;
      l.add(d(alan, 'da', c, u, mtYili, 'Maliyet Takip', e.dekar!, 'MALİYET ÖZET TARIM', 0.01));
    }
  }
  for (final p in cks) {
    final y = int.tryParse(p.sezon.split('-').last), c = panelCiftligi(p.ciftlik), u = panelUrunu(p.urun);
    if (y == null || c == null || u == null || (p.alan ?? 0) <= 0) continue;
    final x = d(alan, 'da', c, u, y, 'ÇKS beyanı', p.alan!, 'ÇKS ${p.sezon} (bilgi; karşılaştırmaya girmez)', 0.01);
    l.add(PanelDegeri(alan: x.alan, gosterge: x.gosterge, birim: x.birim, ciftlik: x.ciftlik, yil: x.yil, ay: x.ay, kaynak: x.kaynak,
        deger: x.deger, kalem: x.kalem, not: x.not, tolerans: x.tolerans, ondalik: x.ondalik, karsilastirmaDisi: true));
  }
  return l;
}

/// Değerleme (Çiftlik Raporları): her birim sayfası maliyet bazlıdır (grup içi ürün maliyet bedeliyle aktarılır);
/// aynı adın "2" uzantılı sayfası piyasa bazlıdır (grup içi ürün dışarı satılsaydı piyasa satış fiyatıyla,
/// dışarıdan alınsaydı piyasa alış fiyatıyla). İki değer yan yana gösterilir; tutarsızlık aranmaz.
const panelDegerlemeKalemleri = ['Net satışlar', 'Satışların maliyeti', 'Dönem net kârı/zararı'];

List<PanelDegeri> degerlemeDegerleri(Senaryo? s) {
  final l = <PanelDegeri>[];
  for (final c in s?.ciftlikler ?? const <SenaryoCiftlik>[]) {
    final k0 = _katla(c.ciftlik);
    final cf = k0.contains('ciftliklerimiz') || k0.contains('konsolide')
        ? kBirimToplami
        : k0.contains('tarimsal')
            ? 'Tarımsal Alan'
            : koordinasyonCiftligi(c.ciftlik) ?? c.ciftlik;
    final s1 = c.sayfa.isEmpty ? 'Maliyet bazlı' : 'Maliyet bazlı (${c.sayfa})';
    final s2 = c.sayfa.isEmpty ? 'Piyasa bazlı' : 'Piyasa bazlı (${c.sayfa} 2)';
    for (final d in c.donemler.values) {
      for (final ay in d.doluAylar) {
        for (final k in panelDegerlemeKalemleri) {
          for (final (sn, ad) in [(1, s1), (2, s2)]) {
            l.add(PanelDegeri(
                alan: PanelAlani.mali,
                gosterge: 'Değerleme: $k',
                birim: '₺',
                ciftlik: cf,
                yil: d.yil,
                ay: ay,
                kaynak: ad,
                deger: d.ay(ay, k, sn),
                not: 'Çiftlik Raporları gelir tablosu',
                bilgi: true));
          }
        }
      }
    }
  }
  return l;
}

/// Toplam gelir: Çiftlik Raporları gelir tablosu (net satışlar, maliyet bazlı) ile Mali Raporlar gelir dökümü
/// (kesilen satış faturaları) çiftlik × ay. Birim toplamı satırı (kBirimToplami) ESK-Taşağıl hariçtir.
const diger602 = 'Diğer gelirler (602)';

List<PanelDegeri> toplamGelirDegerleri({Senaryo? s, GelirGider? gg}) {
  final l = <PanelDegeri>[];
  PanelDegeri d(String c, int y, int a, String k, double v, String not) => PanelDegeri(
      alan: PanelAlani.mali, gosterge: 'Toplam gelir', birim: '₺', ciftlik: c, yil: y, ay: a, kaynak: k, deger: v, not: not, tolerans: 0.01);
  final yillar = <int>{};
  for (final c in s?.ciftlikler ?? const <SenaryoCiftlik>[]) {
    final cf = senaryoCiftligi(c.ciftlik);
    for (final dn in c.donemler.values) {
      yillar.add(dn.yil);
      for (final a in dn.doluAylar) {
        // 602-Diğer gelirler (destek, sigorta vb.) SAP satış raporunda yer almaz: karşılaştırmada net satıştan düşülür,
        // tutarı bilgi olarak gösterilir (18.12.2026 kararı). Eski veride 602 satırı yoksa net satış olduğu gibi alınır.
        final varMi = dn.aylar[a - 1].containsKey('$diger602|1');
        final d602 = dn.ay(a, diger602, 1);
        // 602 hesabına bazen satış faturası da yazıldığından (ör. Aslım Temmuz 2026, 13.875 ₺) karşılaştırma aralıkla
        // yapılır: SAP tutarı "net satış − 602" ile "net satış" arasındaysa tutarlıdır (18.12.2026 kararı).
        final net = dn.ay(a, 'Net satışlar', 1);
        l.add(PanelDegeri(alan: PanelAlani.mali, gosterge: 'Toplam gelir', birim: '₺', ciftlik: cf, yil: dn.yil, ay: a,
            kaynak: Bolum.ciftlikSonuclari.ad, deger: net - d602, ustSinir: d602 != 0 ? net : null, tolerans: 0.01,
            not: varMi ? 'Gelir tablosu net satışlar − 602 Diğer gelirler (maliyet bazlı)' : 'Gelir tablosu net satışlar (maliyet bazlı)'));
        if (d602 != 0) {
          l.add(PanelDegeri(alan: PanelAlani.mali, gosterge: 'Toplam gelir', birim: '₺', ciftlik: cf, yil: dn.yil, ay: a,
              kaynak: '${Bolum.ciftlikSonuclari.ad} · 602 Diğer gelirler', deger: d602, tolerans: 0.01, karsilastirmaDisi: true,
              not: 'Destek, sigorta vb. fatura dışı gelirler (bilgi; karşılaştırmaya girmez)'));
        }
      }
    }
  }
  for (final g in gg?.gelir ?? const <GelirSatiri>[]) {
    if (!yillar.contains(g.yil) || g.net == 0) continue;
    final c = senaryoCiftligi(g.ciftlik);
    const k = 'Mali Raporlar gelir dökümü', not = 'Kesilen satış faturaları (KDV hariç)';
    l.add(d(c, g.yil, g.ay, k, g.net, not));
    if (c != 'Taşağıl') l.add(d(kBirimToplami, g.yil, g.ay, k, g.net, not));
  }
  return l;
}

/// Tutarsızlık listesi (sunucuya kontrol için yazılır): yalnızca gösterge, çiftlik, dönem, kaynak adı ve sayılar.
String panelTutarsizJson(BirlesikPanel p) {
  final t = [for (final s in p.satirlar) if (s.tutarsiz) s];
  return jsonEncode({
    'karsilastirilan': p.satirlar.where((s) => s.karsilastirilir).length,
    'tutarsiz': t.length,
    'satirlar': [
      for (final s in t)
        {
          'alan': s.alan.ad,
          'gosterge': s.gosterge,
          'ciftlik': s.ciftlik,
          'kalem': s.kalem,
          'donem': s.donem,
          'birim': s.birim,
          'fark': double.parse((s.farkOrani * 100).toStringAsFixed(1)),
          'degerler': [for (final d in s.degerler) {'kaynak': d.kaynak, 'deger': d.deger, 'not': d.not, 'bilgi': d.karsilastirmaDisi}],
          'olasiNeden': s.olasiNeden,
          'neYapilmali': s.neYapilmali,
        },
    ],
  });
}
