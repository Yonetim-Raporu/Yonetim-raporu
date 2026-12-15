/// Arşiv yılı (15.12.2026 kararı): 2025 çalışma yılı değildir; "2025 – Tarım ve Hayvancılık Arşivi" tablosundaki
/// toplu göstergeler, uygulamanın aynı sekmelerinde salt okunur gösterilir. Kaynağı olmayan bölümde "2025 kaynağı yok" yazar.
library;

import 'model.dart' show GecmisVeri;

/// Arşiv yılında sekme sırası (ana ekrandaki alt menüyle aynı).
const arsivSekmeAdlari = ['Günlük', 'Haftalık', 'Tarım', 'Rapor', 'Asistan'];

/// Bir sekmedeki arşiv bölümü: hangi arşiv sayfalarından ve (önceki kayıtlar sayfasında) hangi konulardan beslenir.
class ArsivBolumTanimi {
  const ArsivBolumTanimi(this.ad, this.sekme, this.sayfalar, [this.konular = const {}]);
  final String ad;
  final int sekme;
  final Set<String> sayfalar;
  final Set<String> konular;
}

/// Diğer bölümlere girmeyen kayıtlar bu bölümde toplanır (veri kaybolmaz).
const arsivDigerBolum = 'Diğer arşiv kayıtları';

const arsivBolumleri = [
  ArsivBolumTanimi('Süt ve süt kalitesi', 0, {'Süt ve Günlük Özet'}, {'Süt', 'Süt kalite'}),
  ArsivBolumTanimi('Sürü, sürü hareketleri ve kesim', 0, {'Sürü Hareketleri ve Kesim'}, {'Sürü', 'Sürü hareketi', 'Kesim'}),
  ArsivBolumTanimi('Sürü sağlığı', 0, {'Sağlık'}, {'Sağlık'}),
  ArsivBolumTanimi('Üreme', 0, {'Üreme'}, {'Üreme'}),
  ArsivBolumTanimi('Stok ve sayım', 0, {'Stok ve Sayım'}),
  ArsivBolumTanimi('Faaliyet raporları', 1, {'Faaliyet Raporları'}, {'Genel durum', 'Karar bekleyen', 'Personel'}),
  ArsivBolumTanimi('Rasyon ve yem', 1, {'Rasyon ve Yem'}),
  ArsivBolumTanimi('Veteriner ve diğer alımlar', 1, {'Veteriner Alımları'}, {'Alım'}),
  ArsivBolumTanimi('Makine ve yakıt', 1, {'Makine ve Yakıt'}),
  ArsivBolumTanimi('Ziraat', 2, {'Ziraat'}, {'Tarım', 'Arazi'}),
  ArsivBolumTanimi('Mali ve maliyet', 3, {'Mali ve Maliyet'}, {'Maliyet', 'Kâr/zarar', 'Yatırım', 'Varlık'}),
  ArsivBolumTanimi(arsivDigerBolum, 3, {}),
];

/// Ay sıralaması: aylar, yıllık, sonra diğer dönem yazımları.
const arsivAylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
const arsivYillikEtiket = 'Yıllık';
const arsivDonemsizEtiket = 'Dönem belirtilmemiş';

String arsivDonem(GecmisVeri x) => x.ay.trim().isEmpty ? arsivDonemsizEtiket : x.ay.trim();

int _donemSira(String d) {
  final i = arsivAylar.indexOf(d);
  if (i >= 0) return i;
  if (d == arsivYillikEtiket) return 12;
  if (d == arsivDonemsizEtiket) return 14;
  return 13;
}

class ArsivBolumu {
  const ArsivBolumu(this.tanim, this.kayitlar);
  final ArsivBolumTanimi tanim;
  final List<GecmisVeri> kayitlar;

  /// Kayıtlardaki dönemler (aylar, yıllık, diğer).
  List<String> get donemler => ({for (final k in kayitlar) arsivDonem(k)}.toList()
    ..sort((a, b) {
      final f = _donemSira(a) - _donemSira(b);
      return f != 0 ? f : a.compareTo(b);
    }));

  List<String> get alanlar => ({for (final k in kayitlar) k.alan}.toList()..sort());

  /// Açılışta gösterilecek dönem: yıllık varsa yıllık, yoksa en son ay (aşağı kaydırmayı azaltmak için).
  String get varsayilanDonem {
    final d = donemler;
    if (d.contains(arsivYillikEtiket)) return arsivYillikEtiket;
    final aylar = d.where(arsivAylar.contains).toList();
    return aylar.isNotEmpty ? aylar.last : d.first;
  }

  List<GecmisVeri> suz({String? donem, String? alan}) => [
        for (final k in kayitlar)
          if ((donem == null || arsivDonem(k) == donem) && (alan == null || k.alan == alan)) k,
      ];
}

/// Sunucudan gelen arşiv yılı: { yil, tarih, sayfalar: [{ ad, satirlar: [[9 sütun]] }] }.
class ArsivYili {
  ArsivYili({required this.yil, required this.tarih, required this.bolumler});

  final int yil;
  final String tarih;

  /// Tanım sırasıyla bütün bölümler (kaydı olmayanlar boş listeyle).
  final List<ArsivBolumu> bolumler;

  List<ArsivBolumu> sekme(int i) => [for (final b in bolumler) if (b.tanim.sekme == i) b];

  int get kayitSayisi => bolumler.fold<int>(0, (t, b) => t + b.kayitlar.length);

  factory ArsivYili.json(Map<String, dynamic> j) {
    final gruplar = {for (final t in arsivBolumleri) t.ad: <GecmisVeri>[]};
    final sayfalar = j['sayfalar'];
    if (sayfalar is List) {
      for (final s in sayfalar) {
        if (s is! Map) continue;
        final ad = '${s['ad'] ?? ''}'.trim();
        final satirlar = s['satirlar'];
        if (satirlar is! List) continue;
        for (final r in satirlar) {
          final k = GecmisVeri.oku(r);
          if (k == null) continue;
          gruplar[bolumBul(ad, k.konu)]!.add(k);
        }
      }
    }
    return ArsivYili(
      yil: int.tryParse('${j['yil']}') ?? 0,
      tarih: '${j['tarih'] ?? ''}',
      bolumler: [for (final t in arsivBolumleri) ArsivBolumu(t, gruplar[t.ad]!)],
    );
  }
}

/// Kaydın bölümü: önce arşiv sayfası, eşleşmezse (önceki kayıtlar sayfası) konu, o da yoksa "Diğer arşiv kayıtları".
String bolumBul(String sayfa, String konu) {
  for (final t in arsivBolumleri) {
    if (t.sayfalar.contains(sayfa)) return t.ad;
  }
  for (final t in arsivBolumleri) {
    if (t.konular.contains(konu)) return t.ad;
  }
  return arsivDigerBolum;
}
