/// Birleşik Panel › Denge kontrolleri (17.12.2026): "açılış + girenler − çıkanlar = kapanış" tutuyor mu?
///
/// * Sürü dengesi: şube günlük raporu (ay başı + doğum + giriş + nakille gelen − ölüm − kesim − satış − nakille
///   giden = ay sonu), ay geçişi (ay sonu = sonraki ay başı) ve SAP (önceki ay sonu ± MB51 canlı hayvan
///   hareketleri = ay sonu).
/// * Yem dengesi: önceki ay stok sayımı ± MB51 yem hareketleri (mal girişi, tüketim, nakil, hurda, sayım farkı
///   kaydı) = bu ayın stok sayımı.
/// * Veri tazeliği: her kaynağın her çiftlik için son dolu ayı ve kapanmış aylardan eksik olanlar.
///
/// KVKK: yalnızca çiftlik, üretim yeri, malzeme ve ay bazında toplam sayı ve miktarlar; kişi, küpe, belge yok.
library;

import '../bicim.dart' show sayi;
import 'birlesik_panel.dart';
import 'koordinasyon.dart';
import 'mb51_ozet.dart';
import 'rasyon.dart' show RsOzet, rasyonAnahtari;
import 'senaryo.dart';
import 'stok_suru.dart' show StokSayimi;
import 'suru_envanteri.dart';

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// SAP üretim yeri kodu → çiftlik (denge kontrolleri için).
const dengeUretimYerleri = {'1613': 'Şekersüt', '1614': 'Pan-Gev', '1605': 'Aslım', '1604': 'Taşağıl'};

/// Bir denge satırı: açılış + hareketler = beklenen kapanış; kayıtlı kapanışla farkı.
class DengeSatiri {
  const DengeSatiri({
    required this.tur,
    required this.ciftlik,
    required this.yil,
    required this.ay,
    required this.kaynak,
    required this.birim,
    this.kalem = '',
    this.acilis,
    this.acilisAdi = 'Açılış',
    this.hareketler = const [],
    this.kapanis,
    this.kapanisAdi = 'Kayıtlı kapanış',
    this.tolerans = 0,
    this.eksik = '',
    this.not = '',
  });

  /// "Sürü dengesi" ya da "Yem dengesi".
  final String tur;
  final String ciftlik, kalem, kaynak, birim, acilisAdi, kapanisAdi, not;
  final int yil, ay;
  final double? acilis, kapanis;

  /// (kalem adı, işaretli miktar): giriş artı, çıkış eksi.
  final List<(String, double)> hareketler;

  /// Mutlak tolerans (aynı birimde).
  final double tolerans;

  /// Hesap yapılamıyorsa nedeni (ör. "Ay başı sayısı girilmemiş").
  final String eksik;

  String get donem => ay == 0 ? '$yil yılı (birikimli)' : '${_aylar[(ay - 1).clamp(0, 11)]} $yil';

  /// Yıllık (birikimli) satır yılın en sonunda sıralanır.
  int get siraNo => yil * 12 + (ay == 0 ? 12 : ay);
  bool get hesaplanir => eksik.isEmpty && acilis != null && kapanis != null;
  double get hareketToplami => hareketler.fold(0.0, (s, h) => s + h.$2);
  double? get beklenen => acilis == null ? null : acilis! + hareketToplami;
  double? get fark => hesaplanir ? kapanis! - beklenen! : null;
  bool get acikAy => panelAcikAy(yil, ay);
  bool get tutarsiz => hesaplanir && !acikAy && fark!.abs() > tolerans;
}

(int, int)? _ay(String k) {
  final p = k.split('-');
  if (p.length < 2) return null;
  final y = int.tryParse(p[0]), a = int.tryParse(p[1]);
  return y == null || a == null ? null : (y, a);
}

/// Sürü dengesi satırları. [merkez] SAP ay sonu varlığı için; [mb51] canlı hayvan hareketleri için (yoksa SAP satırı
/// şube raporunun hareketleriyle kurulur).
/// Bilinen ve açıklanmış sürü dengesi farkları (çiftlik|yıl|ay → not).
const suruDengesiAciklamalari = {
  'Şekersüt|2026|7': 'Açıklama: İthal Holstein besi danaları Temmuz 2026\'da Fethiye şube raporuna eklendi; '
      'giriş hareketi olarak yazılmadığından fark bu nedenle oluşur (rapor düzeni değişikliği).',
};

List<DengeSatiri> suruDengesi({SuruEnvanteri? suru, OrtakVeriMerkezi? merkez, Mb51Ozet? mb51}) {
  final l = <DengeSatiri>[];
  const tur = 'Sürü dengesi', kaynak = 'Şube günlük raporu';
  List<(String, double)> hareket(Map<String, double> d) => [
        if ((d['dogum'] ?? 0) != 0) ('Doğum', d['dogum']!),
        if ((d['giris'] ?? 0) != 0) ('Dışarıdan giriş', d['giris']!),
        if ((d['nakilGelen'] ?? 0) != 0) ('Nakille gelen', d['nakilGelen']!),
        if ((d['olum'] ?? 0) != 0) ('Ölüm', -d['olum']!),
        if ((d['kesim'] ?? 0) != 0) ('Kesim', -d['kesim']!),
        if ((d['satis'] ?? 0) != 0) ('Satış', -d['satis']!),
        if ((d['nakilGiden'] ?? 0) != 0) ('Nakille giden', -d['nakilGiden']!),
      ];
  final gunluk = <String, Map<(int, int), Map<String, double>>>{};
  for (final cf in suru?.gunluk.entries ?? const <MapEntry<String, Map<String, Map<String, double>>>>[]) {
    final c = koordinasyonCiftligi(cf.key);
    if (c == null) continue;
    for (final a in cf.value.entries) {
      if (_ay(a.key) case final k?) (gunluk[c] ??= {})[k] = a.value;
    }
  }
  for (final e in gunluk.entries) {
    final c = e.key;
    for (final a in e.value.entries) {
      final (y, m) = a.key;
      final d = a.value;
      // Ay başı: önceki ayın son raporundaki mevcut. Ayın 1'inin gün sonu sayısı o günün hareketlerini zaten
      // içerdiğinden kullanılmaz (hareketler iki kez sayılırdı); önceki ay yoksa mecburen o sayı alınır.
      final (oy, om) = m == 1 ? (y - 1, 12) : (y, m - 1);
      final onceki = e.value[(oy, om)]?['son'];
      final ilk = onceki ?? d['ilk'], son = d['son'];
      final aciklama = suruDengesiAciklamalari['$c|$y|$m'];
      l.add(DengeSatiri(
        tur: tur,
        ciftlik: c,
        yil: y,
        ay: m,
        kaynak: kaynak,
        birim: 'baş',
        acilis: ilk,
        acilisAdi: onceki != null ? '${_aylar[om - 1]} sonu mevcudu' : 'Ay başı mevcudu (ayın ilk raporu)',
        hareketler: hareket(d),
        kapanis: son,
        kapanisAdi: 'Ay sonu mevcudu',
        eksik: ilk == null || son == null ? 'Raporda ay başı / ay sonu mevcudu girilmemiş; yalnızca hareketler var.' : '',
        not: aciklama ?? '',
      ));
    }
  }
  // SAP: önceki ay sonu ± hareketler = ay sonu.
  if (merkez != null) {
    final kodu = {for (final e in dengeUretimYerleri.entries) e.value: e.key};
    for (final c in merkez.ciftlikler) {
      for (final a in merkez.aylar(c, gostergeler: {G.hayvan})) {
        final simdi = merkez.bolumDegeri(G.hayvan, Bolum.suruEnvanteri, c, a.yil, a.ay);
        final o = OrtakVeriMerkezi.onceki(a);
        final once = merkez.bolumDegeri(G.hayvan, Bolum.suruEnvanteri, c, o.yil, o.ay);
        if (simdi == null || once == null) continue;
        final uy = kodu[c];
        final mh = <String, double>{};
        for (final h in mb51?.hareketler ?? const <Mb51Hareket>[]) {
          if (h.uretimYeri != uy || h.yil != a.yil || h.ay != a.ay) continue;
          final ad = mb51?.malzeme[h.kod]?.$1 ?? '';
          if (!_katlaBuyuk(ad).contains('CANLI HAYVAN')) continue;
          mh.update(mb51Grubu(h.tur), (v) => v + h.miktar, ifAbsent: () => h.miktar);
        }
        final d = gunluk[c]?[(a.yil, a.ay)];
        final mbVar = mh.isNotEmpty;
        if (!mbVar && d == null) continue;
        // MB51 dökümündeki canlı hayvan hareketleri doğum, kesim ve nakilleri tam içermediğinden (18.12.2026 incelemesi)
        // şube raporu varsa hareketler şube raporundan alınır; MB51 yalnızca şube raporu olmayan aylarda kullanılır.
        final subeden = d != null;
        l.add(DengeSatiri(
          tur: tur,
          ciftlik: c,
          yil: a.yil,
          ay: a.ay,
          kaynak: subeden ? 'SAP envanteri + şube raporu hareketleri' : 'SAP (envanter + MB51 canlı hayvan hareketleri)',
          birim: 'baş',
          acilis: once.deger,
          acilisAdi: 'SAP önceki ay sonu',
          hareketler: subeden ? hareket(d) : [for (final x in mh.entries) (x.key, x.value)],
          kapanis: simdi.deger,
          kapanisAdi: 'SAP ay sonu',
          not: subeden
              ? 'Hareketler şube günlük raporlarından; fark, SAP envanteri ile şube kayıtlarının uyuşmadığını gösterir.'
              : 'SAP\'taki canlı hayvan malzeme hareketleri (şube raporu yok).',
        ));
      }
    }
  }
  return l;
}

String _katlaBuyuk(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Yem dengesi: önceki ay sayımı ± MB51 yem hareketleri = bu ayın sayımı (üretim yeri × malzeme).
/// Yalnızca yem malzemeleri (kod 11…) ve iki ardışık ayın sayımı olan kalemler.
/// Yığın veya tankta duran, tartılmadan hacimden tahmin edilerek sayılan kalemler.
const _yiginAnahtarlari = {'mısır silajı', 'karışım silajı', '4lü karışım', 'saman', 'yonca', 'mısır sapı', 'melas', 'pancar posası'};

bool yiginKalem(String ad) {
  final a = ad.toUpperCase();
  return _yiginAnahtarlari.contains(rasyonAnahtari(ad)) || a.contains('SİLAJ') || a.contains('SILAJ') || a.contains('BALYA');
}

/// Yem dengesi: önceki ay sayımı ± SAP MB51 hareketleri = bu ay sayımı. Yığın kalemlerde (silaj, balya, melas) sayım
/// tahmini olduğundan tolerans %10; çuvallı / paketli kalemlerde sayım adetle yapıldığından %5 (18.12.2026 kararı). Rasyon dosyası varsa rasyona göre beklenen aylık tüketim notta
/// gösterilir ve rasyonda kullanılıp SAP'ta tüketim kaydı olmayan kalem uyarılır.
List<DengeSatiri> yemDengesi({List<StokSayimi> sayimlar = const [], Mb51Ozet? mb51, List<RsOzet> rasyonlar = const []}) {
  final l = <DengeSatiri>[];
  // Çiftlik|yıl|ay → rasyon hammadde anahtarı → aylık kg.
  final beklenen = <String, Map<String, double>>{};
  for (final r in rasyonlar) {
    final c = koordinasyonCiftligi(r.ciftlik), d = r.detay;
    if (c == null || d == null) continue;
    final m = beklenen.putIfAbsent('$c|${r.yil}|${r.ay}', () => {});
    for (final e in d.hammaddeler.entries) {
      m.update(e.key, (v) => v + e.value.$2 * r.gunSayisi, ifAbsent: () => e.value.$2 * r.gunSayisi);
    }
  }
  final tuketimGrubu = mb51Grubu('261');
  final ayli = {for (final s in sayimlar) if (s.donemNo > 0) s.donemNo: s};
  for (final s in ayli.values) {
    final oy = s.ay == 1 ? s.yil - 1 : s.yil, oa = s.ay == 1 ? 12 : s.ay - 1;
    final once = ayli[oy * 100 + oa];
    if (once == null) continue;
    for (final uy in dengeUretimYerleri.keys) {
      final simdiK = _kodlar(s, uy), onceK = _kodlar(once, uy);
      for (final kod in {...simdiK.keys, ...onceK.keys}) {
        final yeni = simdiK[kod], eski = onceK[kod];
        final mh = <String, double>{};
        for (final h in mb51?.hareketler ?? const <Mb51Hareket>[]) {
          if (h.uretimYeri == uy && h.kod == kod && h.yil == s.yil && h.ay == s.ay) {
            mh.update(mb51Grubu(h.tur), (v) => v + h.miktar, ifAbsent: () => h.miktar);
          }
        }
        final a = eski?.sayim, k = yeni?.sayim;
        if ((a ?? 0) == 0 && (k ?? 0) == 0 && mh.isEmpty) continue;
        final ad = yeni?.ad ?? eski?.ad ?? mb51?.malzeme[kod]?.$1 ?? kod;
        final birim = (yeni?.birim.isNotEmpty ?? false) ? yeni!.birim : (eski?.birim ?? 'KG');
        final ust = [a ?? 0, k ?? 0].reduce((x, y) => x > y ? x : y);
        final oran = yiginKalem(ad) ? 0.10 : 0.05;
        final rb = beklenen['${dengeUretimYerleri[uy]}|${s.yil}|${s.ay}']?[rasyonAnahtari(ad)];
        final notlar = [
          'Üretim yeri $uy',
          yiginKalem(ad) ? 'Yığın kalem: sayım tahmini, tolerans %10' : 'Çuvallı / paketli kalem: tolerans %5',
          if (rb != null && rb > 0) 'Rasyona göre beklenen tüketim ${sayi(rb)} ${birim.isEmpty ? 'KG' : birim}',
          if (rb != null && rb > 0 && mb51 != null && !mb51.bos && !mh.containsKey(tuketimGrubu))
            'Uyarı: Rasyonda kullanılıyor, SAP\'ta bu ay tüketim kaydı yok',
        ];
        l.add(DengeSatiri(
          tur: 'Yem dengesi',
          ciftlik: dengeUretimYerleri[uy]!,
          kalem: ad,
          yil: s.yil,
          ay: s.ay,
          kaynak: 'Stok sayım tutanağı + SAP MB51',
          birim: birim,
          acilis: a,
          acilisAdi: '${_aylar[oa - 1]} sayımı',
          hareketler: [for (final e in mh.entries) (e.key, e.value)],
          kapanis: k,
          kapanisAdi: '${_aylar[s.ay - 1]} sayımı',
          // Yuvarlama ve kantar farkı için sayılan miktarın %1'i (yığın kalemde %10; en az 1 birim).
          tolerans: ust * oran < 1 ? 1 : ust * oran,
          eksik: mb51 == null || mb51.bos
              ? 'SAP hareket dökümü (MB51 özeti) henüz yok: girişler ve tüketim bilinmiyor.'
              : a == null || k == null
                  ? 'Sayım tutanağında bu kalemin miktarı boş.'
                  : '',
          not: notlar.join(' · '),
        ));
      }
    }
  }
  return l;
}

/// Çiftlik Raporları gelir tablosu adı → panel çiftliği.
String senaryoCiftligi(String ad) {
  final k = ad.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  if (k.contains('çiftliklerimiz') || k.contains('konsolide')) return kBirimToplami;
  if (k.contains('tarımsal') || k.contains('tarimsal')) return 'Tarımsal Alan';
  return koordinasyonCiftligi(ad) ?? ad;
}

/// Kâr/zarar dengesi (gelir tablosu): net satışlar − satışların maliyeti − faaliyet giderleri + faaliyet dışı net
/// = dönem net kârı/zararı. Her çiftlik, ay ve değerleme (maliyet bazlı ve piyasa bazlı "2" sayfası) için; ayrıca
/// yılın birikimli toplamı. Birim toplamı satırı ESK-Taşağıl hariçtir.
List<DengeSatiri> karZararDengesi(Senaryo? s) {
  final l = <DengeSatiri>[];
  for (final c in s?.ciftlikler ?? const <SenaryoCiftlik>[]) {
    final cf = senaryoCiftligi(c.ciftlik);
    for (final d in c.donemler.values) {
      final aylar = d.doluAylar;
      if (aylar.isEmpty) continue;
      for (final (sn, ad) in [(1, 'Maliyet bazlı'), (2, 'Piyasa bazlı')]) {
        final sayfa = c.sayfa.isEmpty ? '' : (sn == 1 ? ' (${c.sayfa})' : ' (${c.sayfa} 2)');
        DengeSatiri satir(int ay, double Function(String) v) => DengeSatiri(
              tur: 'Kâr/zarar dengesi',
              ciftlik: cf,
              kalem: ad,
              yil: d.yil,
              ay: ay,
              kaynak: 'Gelir tablosu – $ad$sayfa',
              birim: '₺',
              acilis: v('Net satışlar'),
              acilisAdi: 'Net satışlar',
              hareketler: [
                ('Satışların maliyeti', -v('Satışların maliyeti')),
                ('Faaliyet giderleri', -v('Faaliyet giderleri')),
                ('Finansman giderleri', -v('Finansman giderleri')),
                ('Faaliyet dışı net', v('Faaliyet dışı net')),
              ],
              kapanis: v('Dönem net kârı/zararı'),
              kapanisAdi: 'Dönem net kârı/zararı',
              // Tabloda tutarlar tam liraya yuvarlanmış; birikimli toplamda yuvarlama farkı ay sayısıyla büyür.
              tolerans: ay == 0 ? 5.0 * aylar.length : 5.0,
              not: ay == 0 ? 'Ocak–${_aylar[aylar.last - 1]} ${d.yil} birikimli' : '',
            );
        for (final a in aylar) {
          l.add(satir(a, (k) => d.ay(a, k, sn)));
        }
        l.add(satir(0, (k) => d.toplam(k, sn, ayaKadar: aylar.last)));
      }
    }
  }
  return l;
}

/// Bir üretim yerinin yem kalemleri, malzeme koduna göre (aynı malzeme birden çok depoda sayıldıysa toplanır).
Map<String, ({String ad, String birim, double? sayim})> _kodlar(StokSayimi s, String uy) {
  final m = <String, ({String ad, String birim, double? sayim})>{};
  for (final k in s.sayfalar[uy] ?? const []) {
    if (!k.kod.startsWith('11')) continue;
    final o = m[k.kod];
    final t = o?.sayim == null && k.sayim == null ? null : (o?.sayim ?? 0) + (k.sayim ?? 0);
    m[k.kod] = (ad: o?.ad ?? k.ad, birim: (o?.birim.isNotEmpty ?? false) ? o!.birim : k.birim, sayim: t);
  }
  return m;
}

/// Veri tazeliği: kaynak × çiftlik için son dolu ay ve kapanmış aylardan eksik olanlar (yıl başından).
class TazelikSatiri {
  const TazelikSatiri({required this.kaynak, required this.ciftlik, required this.sonYil, required this.sonAy, required this.eksikAylar, required this.geride});
  final String kaynak, ciftlik;
  final int sonYil, sonAy;

  /// Son dolu aydan önceki, verisi olmayan aylar (içinde bulunulan yıl).
  final List<int> eksikAylar;

  /// Son kapanmış aya göre kaç ay geride.
  final int geride;

  String get sonDonem => '${_aylar[(sonAy - 1).clamp(0, 11)]} $sonYil';
}

List<TazelikSatiri> veriTazeligi(Iterable<PanelDegeri> degerler, DateTime simdi, {int? yil}) {
  // Yıl verilirse yalnızca o yıl: açık yılda son kapanmış ay, geçmiş yılda Aralık esas alınır.
  final y = yil ?? simdi.year;
  final kapali = y < simdi.year ? y * 12 + 12 : simdi.year * 12 + simdi.month - 1; // son kapanmış ay (ay no)
  final m = <String, Set<int>>{};
  for (final d in degerler) {
    if (d.ay == 0 || d.bilgi || (yil != null && d.yil != yil)) continue;
    (m['${d.kaynak}|${d.ciftlik}'] ??= {}).add(d.yil * 12 + d.ay);
  }
  final l = <TazelikSatiri>[];
  for (final e in m.entries) {
    final p = e.key.split('|');
    final aylar = e.value.where((n) => n <= kapali).toList()..sort();
    if (aylar.isEmpty) continue;
    final son = aylar.last;
    final sy = (son - 1) ~/ 12, sa = (son - 1) % 12 + 1;
    final yilBasi = y * 12 + 1;
    final ilk = aylar.first < yilBasi ? yilBasi : aylar.first;
    final eksik = <int>[for (var n = ilk; n < son; n++) if (!e.value.contains(n) && (n - 1) ~/ 12 == y) (n - 1) % 12 + 1];
    l.add(TazelikSatiri(kaynak: p[0], ciftlik: p.sublist(1).join('|'), sonYil: sy, sonAy: sa, eksikAylar: eksik, geride: kapali - son));
  }
  l.sort((a, b) {
    final g = b.geride.compareTo(a.geride);
    return g != 0 ? g : '${a.kaynak}${a.ciftlik}'.compareTo('${b.kaynak}${b.ciftlik}');
  });
  return l;
}
