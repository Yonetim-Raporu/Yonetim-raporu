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

/// Sığırlarda dişlere göre yaş tayini (ESK – Hayvanlarda Yaş ve Kilo Tespiti).
const yasTayini = <(String, String)>[
  ('Genel', 'Ergin sığırda 32 diş vardır. Üst çenede kesici diş yoktur; alt çenede 8 kesici diş bulunur.'),
  ('1 aylık', 'Diş etleri çekilmiş, bütün süt dişleri görünür.'),
  ('1,5 yaş', 'Geçici ön kesiciler düşmek üzere veya düşmüş.'),
  ('2 yaş', 'Kalıcı ön kesiciler tamamen büyümüş.'),
  ('2,5 yaş', 'Geçici birinci orta kesiciler düşmek üzere veya düşmüş.'),
  ('3 yaş', 'Kalıcı birinci orta kesiciler tamamen büyümüş.'),
  ('3,5 yaş', 'Geçici ikinci orta kesiciler düşmek üzere veya düşmüş.'),
  ('4 yaş', 'Kalıcı ikinci orta kesiciler tamamen büyümüş.'),
  ('4,5 yaş', 'Geçici son kesiciler düşmek üzere veya düşmüş.'),
  ('5 yaş', 'Kalıcı son kesiciler tamamen büyümüş.'),
  ('Sınır', 'Dişlerle yaş tayini 6 yaşa kadar güvenilirdir; 6 yaştan sonra güvenilirliği düşer.'),
];

/// Besi performansı (ESK): 1 kg canlı ağırlık artışı için tüketilen yem ile ölçülür.
const besiPerformansiNotu =
    'Besi performansı, 1 kg canlı ağırlık artışı için tüketilen yem miktarıyla ölçülür. Kantar yoksa göğüs çevresinden '
    'canlı ağırlık tahmin edilebilir. Besideki hayvanlar belirli aralıklarla (örneğin ayda bir) tartılarak besi '
    'tutmayanlar erken ayrılmalıdır.';

/// Göğüs çevresinden (cm) canlı ağırlık tahmini (kg) – ESK tablosu. 146 cm ve üzerinde (normal, besili) ayrı verilir.
/// Not: Kaynak tabloda 189 cm satırı "199" olarak basılmıştır; sıralamaya göre 189 cm kabul edilmiştir.
const _gc65 = [35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 53, 55, 57, 59, 61, 63, 65, 67, 69, 71,
  73, 75, 77, 79, 81, 83, 85, 87, 89, 92, 95, 98, 100, 104];
const _gc106 = [107, 110, 113, 116, 119, 122, 125, 128, 131, 135, 138, 140, 143, 146, 150, 154, 158, 162, 166, 170, 174,
  178, 182, 186, 190, 194, 198, 202, 206, 210, 215, 220, 225, 230, 235, 240, 243, 246, 247, 248];
const _gc146 = [(249, 268), (253, 273), (257, 279), (264, 285), (272, 291), (276, 296), (280, 308), (290, 313), (296, 320),
  (303, 328), (308, 333), (314, 340), (320, 345), (325, 349), (330, 356), (335, 361), (340, 367), (348, 375), (358, 386),
  (364, 393), (370, 399), (378, 408), (384, 414), (390, 421), (400, 432), (408, 440), (414, 446), (420, 453), (426, 460),
  (432, 466), (438, 473), (447, 482), (457, 493), (466, 503), (475, 510), (480, 518), (487, 526), (496, 535), (504, 544),
  (512, 553), (520, 561), (530, 572), (540, 583), (551, 595), (560, 607),
  (568, 618), (578, 624), (587, 634), (599, 647), (608, 656), (613, 662), (621, 671), (630, 680), (640, 691), (649, 701),
  (658, 710), (669, 720), (680, 734), (690, 745), (702, 758), (710, 767), (721, 779), (731, 789), (742, 800), (750, 810),
  (759, 819), (768, 829), (770, 841), (790, 853), (800, 864), (811, 875), (821, 886), (832, 896), (842, 909), (851, 919),
  (861, 929), (871, 943), (882, 952), (893, 964), (904, 976), (920, 994), (933, 1007), (946, 1021), (961, 1037),
  (972, 1049), (986, 1069), (1000, 1080)];

/// (normal, besili) kg; 146 cm altında tek değer (iki alan aynı). Tablo dışı (65 altı / 232 üstü) ise null.
(int, int)? gogusCevresiAgirlik(int cm) {
  if (cm >= 65 && cm <= 105) return (_gc65[cm - 65], _gc65[cm - 65]);
  if (cm >= 106 && cm <= 145) return (_gc106[cm - 106], _gc106[cm - 106]);
  if (cm >= 146 && cm <= 232) return _gc146[cm - 146];
  return null;
}

/// ESK fiyat listeleri (Aralık 2026). Geçerlilik dışında ekranda uyarı gösterilir.
final eskFiyatGecerlilik = (DateTime(2026, 12, 3), DateTime(2027, 1, 4));

const eskFiyatlari = <(String, List<(String, String)>)>[
  ('İthal besilik sığır satış (TL/canlı kg + KDV)', [
    ('Geri alımsız · 200 baş ve üzeri · 161–300 kg', '450,00'),
    ('Geri alımsız · 200 baş ve üzeri · 301–399 kg', '415,00'),
    ('Geri alımlı (sözleşmeli) · 200 baş ve üzeri', '365,00'),
    ('Geri alımlı (sözleşmeli) · 200 başın altında', '340,00'),
  ]),
  ('Karkas geri alım (TL/kg, KDV hariç)', [
    ('Geri alımlı (sözleşmeli) · 200 baş ve üzeri', '605,00'),
    ('Geri alımlı (sözleşmeli) · 200 başın altında', '605,00'),
  ]),
  ('"Bir Sürü Olsun" projesi hayvan satışı (TL + KDV)', [
    ('Gebe düve', '160.000,00'),
    ('Erkek hayvan', '160.000,00'),
  ]),
];

const eskDuyurular = <(String, String)>[
  ('18.12.2026', '2027 yılı ithal besilik sığır satışı ve kesimlik sığır temini: besi ahırı kapasitesi 200 başın altındaki '
      'işletmeler için 2027_12 numaralı sözleşmeye davet listesi ve ödeme takvimi yayımlandı.'),
];

/// Süt ile ilgili mevzuat (ESK listesi): ad, Resmî Gazete tarihi ve sayısı (varsa).
const sutMevzuati = <(String, String)>[
  ('Veteriner Hizmetleri, Bitki Sağlığı, Gıda ve Yem Kanunu', 'RG 13.06.2010 / 27610'),
  ('Okul Sütü Programı Uygulama Esasları Hakkında Karar (2013/5171)', 'RG 17.08.2013 / 28738'),
  ('Ulusal Süt Konseyi Kuruluş ve Çalışma Esasları Hakkında Yönetmelik', ''),
  ('Ulusal Kırmızı Et Konseyi Kuruluş, Çalışma, Usul ve Esasları Hakkında Yönetmelik', 'RG 08.06.2013 / 28671'),
  ('Hayvansal Gıdalar İçin Özel Hijyen Kuralları Yönetmeliği', 'RG 27.12.2011 / 28155'),
  ('Okul Sütü Programı Uygulama Tebliği (2017/28)', 'RG 12.08.2017 / 30152'),
  ('GAP Eylem Planı kapsamındaki illerde süt sığırcılığı yatırımlarının desteklenmesi tebliği (2009/57)', 'RG 20.11.2009 / 27412'),
  ('TGK Koyulaştırılmış Süt ve Süt Tozlarının Kimyasal Analizi İçin Numune Alma Metotları Tebliği (2012/3)', 'RG 04.01.2012 / 28163'),
  ('Çiğ Sütün Değerlendirilmesine Yönelik Destekleme Uygulama Esasları Tebliği (2016/6)', 'RG 01.02.2016 / 29611'),
  ('Çiğ Sütün Sözleşmeli Usulde Alım Satımına İlişkin Yönetmelik', 'RG 16.04.2015 / 29328'),
  ('TGK Fermente Süt Ürünleri Tebliği (2009/25)', 'RG 16.02.2009 / 27143'),
  ('TGK Tereyağı, Diğer Süt Yağı Esaslı Sürülebilir Ürünler ve Sadeyağ Tebliği (2005/19)', 'RG 12.04.2005 / 25784'),
  ('TGK Koyulaştırılmış Süt ve Süt Tozu Tebliği (2005/18)', 'RG 12.04.2005 / 25784'),
  ('Hayvancılık Desteklemeleri Hakkında Uygulama Esasları Tebliği (2013/29)', 'RG 25.05.2013 / 28657'),
  ('Kırsal kalkınma kapsamında makine ve ekipman alımlarının desteklenmesi tebliği (2012/36)', 'RG 03.07.2012 / 28342'),
  ('Çiğ Sütün Değerlendirilmesine Yönelik Destekleme Uygulama Esasları Tebliği (2012/52)', 'RG 03.07.2012 / 28342'),
  ('AB\'ye Süt Ürünleri İhracatı Genelgesi (2012-18)', ''),
  ('Su Ürünleri, Kanatlı Hayvan ve Etleri, Bal ve Çiğ Sütte Kalıntı İzleme Genelgesi (2006/05)', ''),
  ('Süt ve Süt Ürünlerinin AB Pazarına Girişinin Sağlanması Talimatı', ''),
];
