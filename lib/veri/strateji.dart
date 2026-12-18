// Strateji ve Sunum: yöneticinin gözlem, öneri, hedef, karar ve istekleri ile uygulama verisinden güncel durum
// ölçümleri ve asistan önerileri. Kayıtlar Özel Notlar dosyasının Yönetici Gelişimi sayfasında tutulur (yalnızca
// sahibi görür). Öneriler yalnızca uygulamadaki gerçek verilerden üretilir; veri yoksa öneri çıkmaz.
// KVKK: kayıtlara kişi adı yazılmaz; öneriler süreç ve birim düzeyindedir.
import '../bicim.dart';
import 'detay.dart';
import 'gelisim.dart';
import 'model.dart';
import 'senaryo.dart';

const stratejiGozlem = 'Strateji gözlemi',
    stratejiOneri = 'Strateji önerisi',
    stratejiHedef = 'Strateji hedefi',
    stratejiKarar = 'Karar',
    stratejiIstek = 'Yönetimden istek';
const stratejiTurleri = [stratejiGozlem, stratejiOneri, stratejiHedef, stratejiKarar, stratejiIstek];
const stratejiAlanlari = ['Hayvancılık', 'Tarım', 'Mali', 'Organizasyon'];

/// Uygulama verisinden ölçülen güncel durum değeri.
class Olcum {
  const Olcum(this.anahtar, this.ad, this.deger, this.birim, {this.not = '', this.dusukIyi = false, this.alan = 'Hayvancılık'});
  final String anahtar, ad, birim, not, alan;
  final double deger;

  /// Hedefte daha düşük değer iyidir (ör. antibiyotikli süt oranı).
  final bool dusukIyi;
}

/// Şube günlük raporlarından son [gun] günün sağılan ve antibiyotikli (satışa gitmeyen) sütü.
({double sut, double antibiyotik, int gun})? subeSut(RaporVerisi v, String isletme, {int gun = 14}) {
  final sut = <DateTime, double>{}, ant = <DateTime, double>{};
  for (final d in v.detay) {
    if (d.isletme != isletme) continue;
    final b = kucuk(d.bolum), g = kucuk(d.gosterge);
    if (b != 'lt' && b != 'kg') continue;
    if (g == 'sagilan sut') sut[gunu(d.tarih)] = d.deger;
    if (g.startsWith('antibiyot')) ant[gunu(d.tarih)] = d.deger;
  }
  if (sut.isEmpty) return null;
  final gunler = (sut.keys.toList()..sort()).reversed.take(gun).toList();
  return (
    sut: gunler.fold(0.0, (t, x) => t + sut[x]!),
    antibiyotik: gunler.fold(0.0, (t, x) => t + (ant[x] ?? 0)),
    gun: gunler.length,
  );
}

/// Güncel durum ölçümleri: süt, antibiyotikli süt oranı, çiftliklerin dönem net sonucu, atıl kapasite, kayıt tutarsızlığı.
List<Olcum> durumOlcumleri(RaporVerisi v, {Senaryo? senaryo, int? tutarsiz}) {
  final l = <Olcum>[];
  for (final (isl, birim) in [('Fethiye Şube', 'L'), ('Erentepe Şube', 'kg')]) {
    final s = subeSut(v, isl);
    if (s == null || s.sut <= 0) continue;
    final kisa = isl.split(' ').first;
    l.add(Olcum('sut|$isl', '$kisa günlük süt', s.sut / s.gun, birim, not: 'Son ${s.gun} günün ortalaması (şube raporu)'));
    l.add(Olcum('antibiyotik|$isl', '$kisa antibiyotikli süt oranı', s.antibiyotik / s.sut * 100, '%',
        not: 'Satışa gitmeyen süt / sağılan süt, son ${s.gun} gün', dusukIyi: true));
  }
  for (final c in senaryo?.ciftlikler ?? const <SenaryoCiftlik>[]) {
    if (c.ciftlik == kSenaryoToplam || c.kalemler.isEmpty) continue;
    l.add(Olcum('net|${c.ciftlik}', '${c.ciftlik} dönem net sonucu', c.net1, '₺',
        not: '${senaryo!.donem}, gelir tablosu (maliyet bazlı)', alan: 'Mali'));
  }
  final son = v.sonGun;
  if (son != null) {
    final oz = canliHayvanOzeti(v, son, son);
    for (final s in oz.satirlar) {
      if (!s.ad.contains('Aslım') && !s.ad.contains('Pankent')) continue;
      if (s.hayvan == 0 && s.personel + s.taseron > 0) {
        l.add(Olcum('atil|${s.ad}', '${s.ad.replaceAll(' Besi Danası', '')}: hayvansız, kayıtlı personel', s.personel + s.taseron, 'kişi',
            not: 'Canlı hayvan özeti, ${tarihKisa(son)}', dusukIyi: true, alan: 'Organizasyon'));
      }
    }
  }
  if (tutarsiz != null) {
    l.add(Olcum('tutarsizlik', 'Kayıt tutarsızlığı (Birleşik Panel)', tutarsiz.toDouble(), 'adet',
        not: 'Göstergeler ve dengelerde tutmayan satır', dusukIyi: true, alan: 'Organizasyon'));
  }
  return l;
}

class AsistanOnerisi {
  const AsistanOnerisi(this.kod, this.alan, this.baslik, this.gerekce, this.oneri, {this.etki = '', this.gosterge, this.hedef});
  final String kod, alan, baslik, gerekce, oneri, etki;

  /// Kabul edilirse hedefe bağlanacak ölçüm ve hedef değer.
  final String? gosterge;
  final double? hedef;
}

/// Asistan önerileri: yalnızca ölçümlerden ve yöneticinin hedeflerinden; kabul edilen ya da son 30 günde reddedilen
/// öneri yeniden gösterilmez.
List<AsistanOnerisi> asistanOnerileri(List<Olcum> olcumler, List<GelisimKaydi> kayitlar, DateTime bugun) {
  final kapali = <String>{
    for (final k in kayitlar)
      if (k.alan('Öneri').isNotEmpty &&
          (k.durum != 'Reddedildi' || (k.tarih != null && bugun.difference(k.tarih!).inDays < 30)) &&
          k.durum != 'İptal')
        k.alan('Öneri'),
  };
  final l = <AsistanOnerisi>[];
  Olcum? bul(String a) => olcumler.where((o) => o.anahtar == a).firstOrNull;
  for (final o in olcumler) {
    if (o.anahtar.startsWith('antibiyotik|') && o.deger > 5) {
      final isl = o.anahtar.split('|')[1], sut = bul('sut|$isl'), kisa = isl.split(' ').first;
      final diger = olcumler.where((x) => x.anahtar.startsWith('antibiyotik|') && x != o).firstOrNull;
      final litre = sut == null ? null : (o.deger - 3) / 100 * sut.deger * 30;
      l.add(AsistanOnerisi(
        o.anahtar, 'Hayvancılık', '$kisa: satışa gitmeyen süt oranını düşürmek',
        '$kisa\'de antibiyotikli süt oranı %${sayi(o.deger, ondalik: 1)}'
            '${diger == null ? '' : '; ${diger.ad.split(' ').first} %${sayi(diger.deger, ondalik: 1)}'} (${o.not}).',
        'Mastitis ve tedavi protokolü, sağım hijyeni ve kuru dönem uygulamaları veterinerle gözden geçirilmeli; hedef %3\'ün altı.',
        etki: litre == null ? '' : 'Oran %3\'e inerse ayda yaklaşık ${sayi(litre)} ${sut!.birim} süt satışa kazandırılır (hesap).',
        gosterge: o.anahtar, hedef: 3,
      ));
    }
    if (o.anahtar.startsWith('net|') && o.deger < 0) {
      final c = o.anahtar.split('|')[1];
      l.add(AsistanOnerisi(
        o.anahtar, 'Mali', '$c: zararın kaynağını kalem kalem çıkarmak',
        '$c dönem net sonucu ${sayi(o.deger)} ₺ (${o.not}).',
        'Satış maliyeti bileşenleri (yem, işçilik, enerji, amortisman) aylık ve birim başına izlenmeli; en büyük iki kalem için '
            'düzeltici eylem ve birim maliyet hedefi belirlenmeli.',
        gosterge: o.anahtar,
      ));
    }
    if (o.anahtar.startsWith('atil|')) {
      l.add(AsistanOnerisi(
        o.anahtar, 'Organizasyon', '${o.ad.split(':').first}: atıl kapasiteyi değerlendirmek',
        '${o.ad}: ${sayi(o.deger)} ${o.birim} (${o.not}).',
        'Kayıtlı personelin fiilen çalıştığı iş ve birim netleştirilmeli; tesisin ek sermaye gerektirmeyen kullanımı '
            '(besi, düve büyütme, kiralama) için karar dosyası hazırlanmalı.',
      ));
    }
    if (o.anahtar == 'tutarsizlik' && o.deger > 0) {
      l.add(AsistanOnerisi(
        o.anahtar, 'Organizasyon', 'Kayıt disiplini: tek sorumlu, tek teslim saati',
        'Birleşik Panel\'de ${sayi(o.deger)} tutmayan satır var (${o.not}).',
        'Her kaynak dosya için tek kayıt sorumlusu ve günlük teslim saati belirlenmeli; ay kapanışı ayın 5\'ine kadar tamamlanmalı.',
        gosterge: o.anahtar, hedef: 0,
      ));
    }
  }
  // Hedef sapması: takip tarihi geçmiş ve ölçüme göre tutturulmamış hedefler.
  for (final h in kayitlar) {
    if (h.tur != stratejiHedef || !h.acik || h.takip == null || h.takip!.isAfter(bugun)) continue;
    final o = bul(h.alan('Gösterge')), hedef = double.tryParse(h.alan('Hedef').replaceAll(',', '.'));
    if (o == null || hedef == null) continue;
    final tuttu = o.dusukIyi ? o.deger <= hedef : o.deger >= hedef;
    if (tuttu) continue;
    l.add(AsistanOnerisi(
      'sapma|${h.konu}', h.alan('Alan').isEmpty ? o.alan : h.alan('Alan'), 'Hedefin gerisinde: ${h.konu}',
      'Takip tarihi ${tarihKisa(h.takip!)} geçti; ${o.ad} ${sayi(o.deger, ondalik: 1)} ${o.birim}, hedef ${sayi(hedef, ondalik: 1)}.',
      'Neden tutturulamadığı ve yeni eylem belirlenmeli; gerekirse takip tarihi güncellenmeli.',
    ));
  }
  return [for (final x in l) if (!kapali.contains(x.kod)) x];
}

/// Hedef kaydının ölçümle güncel durumu: (gerçekleşen, hedef, tuttu mu); bağlı ölçüm yoksa null.
({double gercek, double hedef, bool tuttu, Olcum olcum})? hedefDurumu(GelisimKaydi h, List<Olcum> olcumler) {
  final o = olcumler.where((x) => x.anahtar == h.alan('Gösterge')).firstOrNull;
  final hedef = double.tryParse(h.alan('Hedef').replaceAll(',', '.'));
  if (o == null || hedef == null) return null;
  return (gercek: o.deger, hedef: hedef, tuttu: o.dusukIyi ? o.deger <= hedef : o.deger >= hedef, olcum: o);
}

/// Başlangıç taslağı (18.12.2026 değerlendirmesi): yönetici düzeltir, siler ya da yenilerini ekler.
/// (tür, alan, yön, konu, açıklama, gösterge, hedef, kaç gün sonra takip)
const stratejiTaslagi = <(String, String, String, String, String, String, String, int)>[
  (stratejiGozlem, 'Tarım', 'Olumlu', 'Tarımsal üretim kâr eden birim',
      'Gelir tablosuna göre Tarımsal Alan 2025\'i kârla kapattı; ürün ve parsel bazında kârlılık korunmalı.', '', '', 0),
  (stratejiGozlem, 'Hayvancılık', 'Olumlu', 'Günlük raporlama altyapısı mevcut',
      'Şube günlük raporlarında süt, doğum, ölüm ve kesim düzenli giriliyor; ölçüme dayalı yönetim için temel hazır.', '', '', 0),
  (stratejiGozlem, 'Hayvancılık', 'Olumsuz', 'Süt işletmeleri zarar ediyor',
      'Şekersüt ve Pan-Gev gelir tablosunda dönem net zararı veriyor.', '', '', 0),
  (stratejiGozlem, 'Hayvancılık', 'Olumsuz', 'Satışa gitmeyen süt oranı yüksek',
      'Fethiye\'de antibiyotikli süt oranı Erentepe\'nin belirgin üzerinde.', '', '', 0),
  (stratejiGozlem, 'Organizasyon', 'Olumsuz', 'Atıl kapasite',
      'Aslım ve Pankent\'te hayvan yok; Aslım\'da kayıtlı personel var.', '', '', 0),
  (stratejiGozlem, 'Organizasyon', 'Olumsuz', 'Kayıt disiplini zayıf',
      'Aynı veri farklı dosyalarda farklı; SAP kayıtları (nakil, kesim) gecikiyor; stok sayımları ile kayıtlar arasında büyük farklar.', '', '', 0),
  (stratejiHedef, 'Hayvancılık', '', 'Fethiye antibiyotikli süt oranı %3\'ün altına',
      'Sağım hijyeni, mastitis tedavi protokolü ve veteriner takibi.', 'antibiyotik|Fethiye Şube', '3', 90),
  (stratejiHedef, 'Mali', '', 'Stok sayım–kayıt farkı %5\'in altına',
      'Silaj ve balyada tartım / hacim ölçüm standardı; aylık sayım ile SAP kaydının karşılaştırılması.', '', '', 90),
  (stratejiHedef, 'Organizasyon', '', 'Aslım ve Pankent için değerlendirme karar dosyası',
      'Ek sermaye gerektirmeyen seçenekler: besi kapasitesi, düve büyütme, kiralama.', '', '', 60),
  (stratejiHedef, 'Organizasyon', '', 'Personel dağılımı ve fazla mesai–taşeron karşılaştırması',
      'Çiftlik ve iş bazında personel dağılımı ve maliyet karşılaştırması.', '', '', 30),
  (stratejiHedef, 'Organizasyon', '', 'Kayıt tutarsızlıklarını sıfıra yakın tutmak',
      'Her verinin tek sorumlusu ve teslim saati; ay kapanışı ayın 5\'ine kadar.', 'tutarsizlik', '0', 90),
  (stratejiIstek, 'Organizasyon', '', 'Kayıt sorumluları ve teslim saatleri için yetki', '', '', '', 0),
  (stratejiIstek, 'Organizasyon', '', 'Aylık sonuç toplantısı', '', '', '', 0),
  (stratejiIstek, 'Organizasyon', '', 'Atıl çiftlikler için karar süreci', '', '', '', 0),
];
