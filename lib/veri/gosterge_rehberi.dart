import '../bicim.dart';
import 'koordinasyon.dart';
import 'kritik.dart';
import 'strateji.dart';

/// Rehber kaydının açılacağı ekran.
enum RehberEkran { kokpitGostergeler, kokpitStrateji, veriMutabakat }

const rehberEkranAdi = {
  RehberEkran.kokpitGostergeler: 'Yönetim Kokpiti › Göstergeler',
  RehberEkran.kokpitStrateji: 'Yönetim Kokpiti › Strateji ve Hedefler',
  RehberEkran.veriMutabakat: 'Veri Kontrol Merkezi › Mutabakat ve Kapanış',
};

/// Gösterge Rehberi kaydı: göstergenin ne olduğu, nereden geldiği, güncel değeri ve hangi ekranda bulunduğu.
/// Değerler uygulamanın mevcut hesaplarından alınır; rehber yeni rakam üretmez.
class RehberKaydi {
  const RehberKaydi({required this.ad, required this.tanim, required this.kaynak, required this.siklik, required this.deger, required this.ekran});
  final String ad, tanim, kaynak, siklik, deger;
  final RehberEkran ekran;
}

/// Birbiriyle karıştırılan gösterge çiftleri: (ad parçası, ad parçası, fark açıklaması).
const karistirilanlar = [
  ('Satılamayan süt', 'antibiyotikli süt oranı',
      'Satılamayan süt iki şubenin toplamıdır, haftalık değerlendirilir ve sağılan − satılan farkının tamamını (buzağıya içirilen süt dahil) kapsar. '
          'Antibiyotikli süt oranı şube bazındadır ve şube raporundaki satışa gitmeyen sütün son 14 gündeki payıdır.'),
  ('Süt başına yem maliyeti', 'Süt litre maliyeti',
      'Süt başına yem maliyeti yalnızca yem (hammadde) giderinin litreye bölümüdür. Süt litre maliyeti ise muhasebenin toplam birim maliyetidir.'),
  ('Üretilen süt', 'günlük süt',
      'Üretilen süt (aylık) muhasebenin aylık üretim miktarıdır. Günlük süt, şube raporlarının son 14 günlük ortalamasıdır.'),
  ('Sağmal hayvan', 'Sağmal sayısı',
      'Sağmal hayvan (ay ortalaması) şube günlük raporlarından aylık ortalamadır. Sağmal sayısı sürü sağlığı ve üreme arşivinden haftalık değerdir.'),
];

String _k(String t) => t
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

/// Kaydın karıştırıldığı göstergeler: (diğer gösterge adı, fark açıklaması).
List<(String, String)> karistirmaNotlari(RehberKaydi r, List<RehberKaydi> tum) {
  final ad = _k(r.ad), l = <(String, String)>[];
  for (final (a, b, not) in karistirilanlar) {
    final (bu, diger) = ad.contains(_k(a)) ? (a, b) : ad.contains(_k(b)) ? (b, a) : ('', '');
    if (bu.isEmpty) continue;
    for (final x in tum) {
      if (_k(x.ad).contains(_k(diger)) && !l.any((y) => y.$1 == x.ad)) l.add((x.ad, not));
    }
  }
  return l;
}

/// Aramaya uyan kayıtlar (ad, tanım ve kaynakta; Türkçe karakterden bağımsız, tüm kelimeler aranır).
List<RehberKaydi> rehberAra(List<RehberKaydi> tum, String sorgu) {
  final kel = _k(sorgu).split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (kel.isEmpty) return tum;
  return [
    for (final r in tum)
      if (kel.every(_k('${r.ad} ${r.tanim} ${r.kaynak}').contains)) r,
  ];
}

/// Rehber kayıtları: Kritik Göstergeler, ortak gösterge tanımları (resmi kaynak, son kapanan ay) ve strateji ölçümleri.
List<RehberKaydi> rehberKayitlari({KritikSonuc? kritik, OrtakVeriMerkezi? merkez, List<Olcum> olcumler = const []}) {
  final l = <RehberKaydi>[
    for (final g in kritik?.gostergeler ?? const <KGosterge>[])
      RehberKaydi(
          ad: g.ad,
          tanim: g.yorum,
          kaynak: g.kaynak,
          siklik: g.siklik,
          deger: g.alt.isEmpty ? g.deger : '${g.deger} · ${g.alt}',
          ekran: RehberEkran.kokpitGostergeler),
  ];
  for (final g in ortakGostergeler) {
    final degerler = <String>[];
    if (merkez != null) {
      for (final c in ortakCiftlikler) {
        final a = merkez.aylar(c, gostergeler: {g.anahtar}).where(merkez.kapali).firstOrNull; // en yeni kapanmış ay
        if (a == null) continue;
        final o = merkez.resmi(g.anahtar, c, a.yil, a.ay);
        if (o != null) degerler.add('$c ${sayi(o.deger, ondalik: g.ondalik)} ${g.birim} (${a.ay}.${a.yil})');
      }
    }
    l.add(RehberKaydi(
        ad: g.ad,
        tanim: g.esas,
        kaynak: 'Resmi kaynak: ${g.resmi.ad} (${g.resmi.kaynak})',
        siklik: 'Aylık',
        deger: degerler.isEmpty ? '—' : degerler.join(' · '),
        ekran: RehberEkran.veriMutabakat));
  }
  for (final o in olcumler) {
    l.add(RehberKaydi(
        ad: o.ad,
        tanim: o.not,
        kaynak: o.anahtar.startsWith('net|') ? 'Gelir tablosu' : 'Şube günlük raporları',
        siklik: 'Güncel',
        deger: '${sayi(o.deger, ondalik: o.birim == '%' ? 1 : 0)} ${o.birim}',
        ekran: RehberEkran.kokpitStrateji));
  }
  return l;
}
