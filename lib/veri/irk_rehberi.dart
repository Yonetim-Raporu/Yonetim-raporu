/// Irk Rehberi: Et ve Süt Kurumu (ESK) Bilgi Bankası'ndaki sığır ırkı sayfalarının kurumsal özeti (22.12.2026).
/// Metinler kaynak sayfalardan özetlenmiştir; sayısal değerler yalnızca kaynakta yer alanlardır.
library;

enum IrkGrubu { etci, yerli, kombine }

extension IrkGrubuAd on IrkGrubu {
  String get ad => switch (this) {
        IrkGrubu.etci => 'Etçi',
        IrkGrubu.yerli => 'Yerli',
        IrkGrubu.kombine => 'Kombine',
      };
}

class Irk {
  const Irk(this.ad, this.grup, {required this.koken, required this.ozellikler, this.sayisal = const [], required this.besi});
  final String ad;
  final IrkGrubu grup;
  final String koken;
  final List<String> ozellikler;

  /// Kaynakta geçen sayısal değerler (etiket, değer).
  final List<(String, String)> sayisal;

  /// Besi alımı açısından kaynakta öne çıkan nitelik.
  final String besi;
}

const irkKaynak = 'Kaynak: Et ve Süt Kurumu (ESK) Bilgi Bankası – Kırmızı Et';

const irklar = <Irk>[
  Irk('Angus', IrkGrubu.etci,
      koken: 'İskoçya',
      ozellikler: ['Et kalitesi ve mermerleşmesi (kas içi yağ dağılımı) üstün', 'ABD etçi sığır varlığının çoğunluğu', 'Boynuzsuz'],
      sayisal: [('Et yağ oranı', '%6–7 (diğer ırklarda %35–36\'ya kadar)')],
      besi: 'Düşük yağlı, yüksek kaliteli karkas'),
  Irk('Brangus', IrkGrubu.etci,
      koken: 'ABD (1912)',
      ozellikler: ['Angus karkas özelliği ile Brahman dayanıklılığını birleştirir', 'Yüksek döl verimi, gelişmiş annelik', 'Siyah veya kırmızı; doğuştan boynuzsuz'],
      sayisal: [('Kan oranı', '5/8 Angus, 3/8 Brahman')],
      besi: 'Angus düzeyinde karkas, zor koşullara dayanıklı'),
  Irk('Brahman', IrkGrubu.etci,
      koken: 'Hindistan (Bos indicus)',
      ozellikler: ['Az beslenme, hastalık, zor iklim ve bakımsızlığa çok dayanıklı', 'Boyun üstünde belirgin hörgüç', 'Çoğunlukla gri; köklü boynuzlu'],
      besi: 'Zor koşullarda yaşama ve verim kabiliyeti'),
  Irk('Hereford', IrkGrubu.etci,
      koken: 'İngiltere (Herefordshire)',
      ozellikler: ['Kırmızı–kahverengi; baş, boyun altı, göbek altı, ayak eklemleri ve kuyruk ucu beyaz', 'Boynuzlu ve boynuzsuz tipleri var', 'Dünyada yaygın yetiştirilir'],
      besi: 'Yaygın ve uyum yeteneği yüksek etçi ırk'),
  Irk('Limousine', IrkGrubu.etci,
      koken: 'Fransa (Limousin)',
      ozellikler: ['Açık–koyu kızıl; ağız ve göz çevresi açık', 'Sakin yapılı, sürüye uygun', 'Doğum kolaylığı öncelikli; Avrupa\'nın üst genetik ırkı kabul edilir'],
      besi: 'Et bağlama olağanüstü, az yağlı et, yüksek randıman'),
  Irk('Charolais', IrkGrubu.etci,
      koken: 'Fransa (Charolais)',
      ozellikler: ['Sarımsı beyaz renk; boynuzlu ve boynuzsuz tipler', 'Zor şartlara dayanıklı, uzun ömürlü', 'Süt ırklarıyla melezlemede buzağıda kas artışı'],
      sayisal: [('Günlük canlı ağırlık artışı', '1.400 g'), ('Belirgin yağlanma başlangıcı', '~750 kg üzeri'), ('İyi bakımla ömür boyu buzağı', '12')],
      besi: 'Yüksek günlük artış, geç yağlanma; melezleme için uygun'),
  Irk('Shorthorn', IrkGrubu.etci,
      koken: 'İngiltere (Durham–York)',
      ozellikler: ['Hem etçi hem sütçü yönü var', 'Kırmızı–beyaz tonlar; sakin, sağlam tırnaklı', 'Yüksek döl verimi, kolay doğum'],
      besi: 'Zor şartlara uygun; Kırmızı Holstein melezinde süt artar'),
  Irk('Piedmontese', IrkGrubu.etci,
      koken: 'Kuzeybatı İtalya',
      ozellikler: ['Çift kas geni: kuvvetli kas yapısı', 'Yağlanmayı önleyen gen özelliği', 'Beyaz–gri; göz, ağız, kulak çevresi siyah; süt verimi zayıf değil'],
      besi: 'Az yağlı ve en yumuşak ete sahip ırklardan'),
  Irk('Belçika Mavisi', IrkGrubu.etci,
      koken: 'Belçika',
      ozellikler: ['Çift kaslı (kas lifi sayısı artışı – hiperplazi)', 'Gri–mavi alaca; beyazdan siyaha değişebilir'],
      besi: 'Yemi kasa çevirmede üstün, düşük yağlı et'),
  Irk('Macar Grisi', IrkGrubu.etci,
      koken: 'Macaristan',
      ozellikler: ['Ekstansif yetiştiriciliğe çok uygun', 'Dinç, kolay yavrulayan, uzun ömürlü', 'Gümüş beyazdan kül rengine; uzun, yukarı eğimli boynuz'],
      sayisal: [('Öküz', '800–900 kg, 145–155 cm'), ('İnek', '500–600 kg, 135–140 cm')],
      besi: 'Mera ağırlıklı (ekstansif) sistem'),
  Irk('Boz Irk', IrkGrubu.yerli,
      koken: 'Trakya, Güney Marmara, Kuzey Ege, batı İç Anadolu',
      ozellikler: ['Düşük kaliteli yemi iyi değerlendirir; gelişmiş sindirim', 'İklim, açlık, hastalık ve parazitlere dayanıklı', 'Sayısı oldukça azalmış'],
      besi: 'Düşük girdili, dayanıklı yerli ırk'),
  Irk('Yerli Kara', IrkGrubu.yerli,
      koken: 'Orta Anadolu',
      ozellikler: ['Anadolu ırkları içinde en küçük yapılı', 'Çok uysal; ilkel bakım koşullarına uyumlu', 'Süt verimi oldukça düşük'],
      besi: 'Küçük cüsse; besi verimi sınırlı'),
  Irk('Doğu Anadolu Kırmızısı (DAK)', IrkGrubu.yerli,
      koken: 'Doğu Anadolu yüksek rakımlı alanlar',
      ozellikler: ['Sert kış, yetersiz bakım ve hastalıklara dayanıklı', 'Yılın yaklaşık 6 ayı merada', 'Dar göğüs; makineli sağıma uygun değil'],
      sayisal: [('Ergin dişi canlı ağırlık', '300–350 kg'), ('Laktasyon süresi', '205 gün')],
      besi: 'Kaliteli olmayan yemi iyi değerlendirir'),
  Irk('Güney Anadolu Kırmızısı (GAK)', IrkGrubu.yerli,
      koken: 'Akdeniz ve Güneydoğu Anadolu',
      ozellikler: ['En iri yapılı ve süt verimi en yüksek yerli ırk', 'Sıcak iklim, kene ve kan parazitlerine dayanıklı', 'Alt gruplar: Halep, Kilis, Çukurova, Dörtyol'],
      besi: 'Yerli ırklar içinde en iri cüsse'),
  Irk('Simental', IrkGrubu.kombine,
      koken: 'İsviçre',
      ozellikler: ['Süt ve et için kombine ırk', 'Sarı–beyaz veya kırmızı–beyaz alaca'],
      sayisal: [('Ergin inek', '600–650 kg'), ('Boğa', '700–900 kg (Türkiye\'de 1.100 kg\'a ulaşan görülmüş)')],
      besi: 'Ağır boğa canlı ağırlığı; iki verim yönü'),
  Irk('Sarı Alaca (Fleckvieh)', IrkGrubu.kombine,
      koken: 'İsviçre',
      ozellikler: ['Sağlam yapılı, iri cüsseli', 'Baş genellikle beyaz', 'Sütçü ırk dişileriyle çiftleştirmede besiye uygun materyal'],
      sayisal: [('İnek canlı ağırlık', '650–800 kg'), ('Süt verimi', '4.000–5.000 kg')],
      besi: 'Erkeklerin besi yeteneği yüksek'),
  Irk('Montofon (Brown Swiss)', IrkGrubu.kombine,
      koken: 'İsviçre Alpleri',
      ozellikler: ['Dünyanın en büyük süt ırklarından', 'Koyu veya gri kahverengi; ağız kenarı açık', 'Erkek ve dişiler boynuzlu'],
      besi: 'Güçlü kas yapısı'),
];

/// Sığırlarda dişlere göre yaş tayini (ESK kaynağında yer alan aşamalar).
const yasTayini = <(String, String)>[
  ('Genel', 'Ergin sığırda 32 diş vardır. Üst çenede kesici diş yoktur; alt çenede 8 kesici diş bulunur.'),
  ('1 aylık', 'Diş etleri çekilmiş, bütün süt dişleri görünür.'),
  ('1,5 yaş', 'Geçici ön kesiciler düşmek üzere veya düşmüş.'),
  ('2 yaş', 'Kalıcı ön kesiciler tamamen büyümüş.'),
];
