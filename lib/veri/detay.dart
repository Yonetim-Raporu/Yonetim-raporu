// İşletme günlük raporlarının (Fethiye, Erentepe, Aslım, ESK-Taşağıl)
// göstergelerini dönem için özetler: akış göstergeleri (süt, doğum, kesim,
// ölüm, giriş) toplanır, mevcut göstergeleri (hayvan sayıları, personel)
// dönemin son veri gününden, ortalamalar gün ortalaması olarak verilir.

import 'model.dart';

const detayIsletmeleri = [
  'Fethiye Şube',
  'Erentepe Şube',
  'Aslım Çiftliği',
  'ESK-Taşağıl Çiftliği',
];

const eskDetay = 'ESK-Taşağıl Çiftliği';

enum DetayTur { toplam, sonGun, ortalama }

class DetayGosterge {
  const DetayGosterge(this.etiket, this.deger);
  final String etiket;
  final double deger;
}

class DetayBolum {
  DetayBolum(this.ad, this.tur);
  final String ad;
  final DetayTur tur;
  final List<DetayGosterge> satirlar = [];

  String get turAciklama => switch (tur) {
        DetayTur.toplam => 'dönem toplamı',
        DetayTur.sonGun => 'son veri günü',
        DetayTur.ortalama => 'günlük ortalama',
      };
}

/// Türkçe küçük harf ve tek boşluk.
String kucuk(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

bool _icerir(String n, List<String> parcalar) => parcalar.any(n.contains);

bool personelMi(String gosterge) => _icerir(kucuk(gosterge),
    ['personel', 'pers.', 'işçi', 'isci', 'taşeron', 'taseron', 'güvenlik']);

bool cikisMi(String bolum) => _icerir(kucuk(bolum), ['cikan', 'çıkan']);

bool kayipMi(String gosterge) =>
    _icerir(kucuk(gosterge), ['ölen', 'olen', 'ölü', 'olu dog', 'atık', 'atik']);

bool girisMi(String gosterge) => _icerir(kucuk(gosterge),
    ['doğan', 'dogan', 'alınan', 'alinan', 'satın al', 'satin al']);

DetayTur detayTuru(String bolum, String gosterge) {
  final b = kucuk(bolum), g = kucuk(gosterge);
  if (personelMi(gosterge)) return DetayTur.sonGun;
  if (b.contains('ort') || g.contains('ort.') || g.startsWith('süt ort')) {
    return DetayTur.ortalama;
  }
  if (cikisMi(bolum) ||
      b.startsWith('sut (') ||
      b.startsWith('süt (') ||
      b == 'lt' ||
      b == 'kg' ||
      girisMi(gosterge) ||
      _icerir(g, ['kesilen', 'ölen', 'olen', 'giden', 'satılan', 'satilan'])) {
    return DetayTur.toplam;
  }
  return DetayTur.sonGun;
}

const _bolumAdlari = {
  'hayvan sayisi': 'Hayvan Sayıları',
  'hayvan sayısı': 'Hayvan Sayıları',
  'sut (lt)': 'Süt Üretimi (lt)',
  'sut (kg)': 'Süt Üretimi (kg)',
  'ort.sut verimi': 'Ortalama Süt Verimi',
  'lt': 'Süt Dağılımı (lt)',
  'kg': 'Süt Dağılımı (kg)',
  'suruden cikanlar': 'Sürüden Çıkanlar',
  'sürüden çıkanlar': 'Sürüden Çıkanlar',
  'disiler': 'Dişi Hayvanlar',
  'dişiler': 'Dişi Hayvanlar',
  'erkekler': 'Erkek Hayvanlar',
  'aslım çiftliği': 'Sürü Yapısı',
  'taşağıl çiftliği': 'Sürü Yapısı',
};

String bolumAdi(String bolum, String gosterge) {
  if (personelMi(gosterge)) return 'Personel Sayıları';
  final n = kucuk(bolum);
  return _bolumAdlari[n] ?? _buyukIlk(_kelimeDuzelt(n));
}

const _etiketler = {
  'toplam hayv.say.': 'Toplam hayvan',
  'sagılan hay.say.': 'Sağılan hayvan',
  'sagilan hay.say.': 'Sağılan hayvan',
  'sagilan hayvan sayisi': 'Sağılan hayvan',
  'buzag.ver.mama': 'Buzağıya verilen mama',
  'buzag.ver.süt': 'Buzağıya verilen süt',
  'buzag.ver.sut': 'Buzağıya verilen süt',
  'buzag.ver.kolostrum': 'Buzağıya verilen kolostrum',
  'dokulen kolostrum': 'Dökülen kolostrum',
  'antibiyot.sut': 'Antibiyotikli süt',
  'ant tank': 'Antibiyotik tankı',
  'calisan pers.says.': 'Çalışan personel',
  'teknik pers.': 'Teknik personel',
  'isci-hayvancılık': 'İşçi (hayvancılık)',
  'satilan sut': 'Satılan süt',
  'satilan sut (kg)': 'Satılan süt (kg)',
  'sagilan sut': 'Sağılan süt',
  'olu dogum': 'Ölü doğum',
  'ölü dogum': 'Ölü doğum',
  'atık buzagı': 'Atık buzağı',
  'atık buzagi': 'Atık buzağı',
  'sagilan': 'Sağılan',
};

const _kelimeler = {
  'sut': 'süt',
  'sagilan': 'sağılan',
  'yuksek': 'yüksek',
  'dusuk': 'düşük',
  'buzagi': 'buzağı',
  'buzagı': 'buzağı',
  'dogan': 'doğan',
  'dogum': 'doğum',
  'bugun': 'bugün',
  'disi': 'dişi',
  'duve': 'düve',
  'boga': 'boğa',
  'gebe': 'gebe',
  'bos': 'boş',
  'olen': 'ölen',
  'dısardan': 'dışarıdan',
  'dışardan': 'dışarıdan',
  'sutten': 'sütten',
  'cikan': 'çıkan',
  'satilan': 'satılan',
};

String _kelimeDuzelt(String n) =>
    n.split(' ').map((w) => _kelimeler[w] ?? w).join(' ');

String _buyukIlk(String s) {
  if (s.isEmpty) return s;
  final ilk = s[0] == 'i' ? 'İ' : s[0].toUpperCase();
  return '$ilk${s.substring(1)}';
}

/// Kaynak etiketini kurumsal yazıma çevirir.
String gostergeAdi(String gosterge) {
  final n = kucuk(gosterge);
  return _etiketler[n] ?? _buyukIlk(_kelimeDuzelt(n));
}

bool _arada(DateTime t, DateTime bas, DateTime son) =>
    !t.isBefore(gunu(bas)) && !t.isAfter(gunu(son));

/// Dönemde işletmenin verisi olan günler.
List<DateTime> detayGunleri(RaporVerisi v, String isletme, DateTime bas, DateTime son) {
  final s = <DateTime>{
    for (final d in v.detay)
      if (d.isletme == isletme && _arada(d.tarih, bas, son)) gunu(d.tarih)
  };
  return s.toList()..sort();
}

/// İşletmenin dönem özeti, bölümlere ayrılmış (kaynak sırasıyla).
List<DetayBolum> isletmeDetayi(
    RaporVerisi v, String isletme, DateTime bas, DateTime son) {
  final gunler = detayGunleri(v, isletme, bas, son);
  if (gunler.isEmpty) return const [];
  final sonGun = gunler.last;
  final sira = <String, (String, String)>{}; // anahtar → (bölüm, gösterge)
  final toplam = <String, double>{}, sonDeger = <String, double>{};
  final adet = <String, int>{};
  for (final d in v.detay) {
    if (d.isletme != isletme || !_arada(d.tarih, bas, son)) continue;
    final k = '${kucuk(d.bolum)}|${kucuk(d.gosterge)}';
    sira.putIfAbsent(k, () => (d.bolum, d.gosterge));
    toplam[k] = (toplam[k] ?? 0) + d.deger;
    adet[k] = (adet[k] ?? 0) + 1;
    if (gunu(d.tarih) == sonGun) sonDeger[k] = d.deger;
  }
  final bolumler = <String, DetayBolum>{};
  final personel = DetayBolum('Personel Sayıları', DetayTur.sonGun);
  for (final e in sira.entries) {
    final (b, g) = e.value;
    final tur = detayTuru(b, g);
    final deger = switch (tur) {
      DetayTur.toplam => toplam[e.key]!,
      DetayTur.sonGun => sonDeger[e.key] ?? 0,
      DetayTur.ortalama => toplam[e.key]! / adet[e.key]!,
    };
    if (deger == 0) continue;
    final hedef = personelMi(g)
        ? personel
        : bolumler.putIfAbsent('${bolumAdi(b, g)}|${tur.name}',
            () => DetayBolum(bolumAdi(b, g), tur));
    hedef.satirlar.add(DetayGosterge(gostergeAdi(g), deger));
  }
  return [
    ...bolumler.values.where((b) => b.satirlar.isNotEmpty),
    if (personel.satirlar.isNotEmpty) personel,
  ];
}

/// Dönemde işletme bazında sürüden çıkışlar ya da giriş/doğumlar
/// (gösterge → işletme → toplam). Yalnızca sıfırdan farklı satırlar.
Map<String, Map<String, double>> hareketTablosu(
    RaporVerisi v, DateTime bas, DateTime son, {required bool cikis}) {
  final t = <String, Map<String, double>>{};
  for (final d in v.detay) {
    if (!_arada(d.tarih, bas, son)) continue;
    final uygun = cikis
        ? cikisMi(d.bolum) && !kucuk(d.gosterge).startsWith('toplam')
        : !cikisMi(d.bolum) && girisMi(d.gosterge);
    if (!uygun) continue;
    final ad = gostergeAdi(d.gosterge);
    final s = t.putIfAbsent(ad, () => {});
    s[d.isletme] = (s[d.isletme] ?? 0) + d.deger;
  }
  return t;
}

/// Kayıplar (ölüm, ölü doğum, atık): toplam ve "Erentepe: ölen inek 1, ..."
/// açıklaması. ESK-Taşağıl [eskDahil] değilse hariç tutulur.
/// Dönemde işletme raporu verisi yoksa null döner.
({double toplam, String aciklama})? kayipOzeti(
    RaporVerisi v, DateTime bas, DateTime son, {bool eskDahil = false}) {
  final gunVar = v.detay.any((d) =>
      _arada(d.tarih, bas, son) && (eskDahil || d.isletme != eskDetay));
  if (!gunVar) return null;
  final ip = <String, Map<String, double>>{};
  for (final d in v.detay) {
    if (!_arada(d.tarih, bas, son)) continue;
    if (!eskDahil && d.isletme == eskDetay) continue;
    if (eskDahil && d.isletme != eskDetay) continue;
    if (!cikisMi(d.bolum) || !kayipMi(d.gosterge)) continue;
    final g = ip.putIfAbsent(d.isletme, () => {});
    final ad = gostergeAdi(d.gosterge).toLowerCase();
    g[ad] = (g[ad] ?? 0) + d.deger;
  }
  var toplam = 0.0;
  final parcalar = <String>[];
  for (final i in detayIsletmeleri) {
    final g = ip[i];
    if (g == null || g.isEmpty) continue;
    toplam += g.values.fold(0.0, (a, b) => a + b);
    final kisa = i.split(' ').first;
    parcalar.add('$kisa: ${g.entries.map((e) => '${e.key} ${e.value.round()}').join(', ')}');
  }
  return (toplam: toplam, aciklama: parcalar.isEmpty ? 'Kayıp yok' : parcalar.join(' · '));
}

// ---------------------------------------------------------------------------
// Şube günlük raporlarından günlük işletme özeti ve özet dosyası ile kontrol
// ---------------------------------------------------------------------------

/// Özet işletmesi → şube günlük raporu işletmesi.
const _ozetSube = {
  'Fethiye Şube': 'Fethiye Şube',
  'Erentepe Şube': 'Erentepe Şube',
  'Aslım Çiftliği Besi Danası': 'Aslım Çiftliği',
  eskBesi: eskDetay,
};

/// Özet olay sütunları (sunucudaki OLAY_KURAL_ ile aynı sıra ve kurallar).
final _olayKural = <(int, RegExp)>[
  (0, RegExp(r'bug[uü]n do[gğ]an')),
  (1, RegExp(r'kesilen (inek|d[uü]ve)|sat[ıi]lan (inek|d[uü]ve)')),
  (2, RegExp(r'(ölen|olen) buza[gğ]|buza[gğ][ıi] [öo]l[üu]m')),
  (3, RegExp(r'kesilen (dana|ithal|besi|erkek)')),
  (4, RegExp(r'(ölen|olen) inek|inek [öo]l[üu]m')),
  (5, RegExp(r'kesilen gen[cç]|sat[ıi]lan gen[cç]')),
  (6, RegExp(r'(ölen|olen) gen[cç]|gen[cç] [öo]l[üu]m')),
  (7, RegExp(r'at[ıi]k buza[gğ]|[öo]l[üu] do[gğ]um|yavru atma')),
  (8, RegExp(r'(ölen|olen) (ithal|dana|besi|erkek)')),
  (9, RegExp(r'd[ıi][sş]ardan al[ıi]nan .*besi')),
  (10, RegExp(r'sat[ıi]lan dana|transfer')),
];

class _SubeGun {
  _SubeGun(this.satir, this.bulunan, this.holstein);
  final OzetSatir satir;

  /// Raporda bulunan sayım göstergeleri: hayvan, sagilan, sut, personel.
  final Set<String> bulunan;

  /// Fethiye: Holstein besi (erkekler › holstein dana + dışarıdan alınan ithal).
  final double? holstein;
}

/// Bir günün şube raporu satırları ([satirlar] yalnızca o güne ait).
Map<String, _SubeGun> _subeGunu(List<DetaySatir> satirlar, DateTime gun) {
  final sonuc = <String, _SubeGun>{};
  for (final e in _ozetSube.entries) {
    double? genelToplam, toplamHayvan, sagilan, sut, calisan, holstein;
    var taseron = 0.0, var_ = false;
    final olay = List<double>.filled(11, 0);
    for (final d in satirlar) {
      if (d.isletme != e.value) continue;
      var_ = true;
      final b = kucuk(d.bolum), g = kucuk(d.gosterge);
      if (b == 'erkekler' && (g.contains('holstein') || g.contains('ithal'))) {
        holstein = (holstein ?? 0) + d.deger;
      }
      if (e.key == eskBesi) {
        if (g.startsWith('ithal besi danas')) {
          toplamHayvan = d.deger;
          continue;
        }
      } else if (g == 'genel toplam') {
        genelToplam = d.deger;
        continue;
      } else if (b.startsWith('hayvan say') && g.startsWith('toplam hay')) {
        toplamHayvan = d.deger;
        continue;
      }
      if (b.startsWith('hayvan say') && g.startsWith('sag') && g.contains('hay')) {
        sagilan = d.deger;
        continue;
      }
      if ((b.startsWith('sut (') || b.startsWith('süt (')) && g == 'sagilan') {
        sut = d.deger;
        continue;
      }
      if (personelMi(d.gosterge)) {
        if (g.contains('çalışan') || g.contains('calisan')) {
          calisan = d.deger;
        } else if (g.contains('taşeron') || g.contains('taseron')) {
          taseron += d.deger;
        }
        continue;
      }
      if (g.contains('toplam')) continue;
      for (final (i, re) in _olayKural) {
        if (re.hasMatch(g)) {
          olay[i] += d.deger;
          break;
        }
      }
    }
    if (!var_) continue;
    final hayvan = genelToplam ?? toplamHayvan;
    sonuc[e.key] = _SubeGun(
      OzetSatir(
        tarih: gunu(gun),
        isletme: e.key,
        personel: calisan == null ? 0 : calisan - taseron,
        taseron: taseron,
        hayvan: hayvan ?? 0,
        sagilan: sagilan ?? 0,
        sut: sut ?? 0,
        dogan: olay[0],
        kesimSatis: olay[1],
        buzagiOlum: olay[2],
        kesilenDana: olay[3],
        inekOlum: olay[4],
        gencKesim: olay[5],
        gencOlum: olay[6],
        yavruAtma: olay[7],
        olenDana: olay[8],
        alinan: olay[9],
        satilanDana: olay[10],
      ),
      {
        if (hayvan != null) 'hayvan',
        if (sagilan != null) 'sagilan',
        if (sut != null) 'sut',
        if (calisan != null) 'personel',
      },
      e.key == 'Fethiye Şube' ? holstein : null,
    );
  }
  return sonuc;
}

Map<DateTime, List<DetaySatir>> _gunlereGore(List<DetaySatir> detay) {
  final m = <DateTime, List<DetaySatir>>{};
  for (final d in detay) {
    (m[gunu(d.tarih)] ??= []).add(d);
  }
  return m;
}

OzetSatir _kopya(OzetSatir s, {double? personel, double? taseron, double? hayvan, double? sagilan, double? sut}) =>
    OzetSatir(
      tarih: s.tarih,
      isletme: s.isletme,
      personel: personel ?? s.personel,
      taseron: taseron ?? s.taseron,
      hayvan: hayvan ?? s.hayvan,
      sagilan: sagilan ?? s.sagilan,
      sut: sut ?? s.sut,
      dogan: s.dogan,
      kesimSatis: s.kesimSatis,
      buzagiOlum: s.buzagiOlum,
      kesilenDana: s.kesilenDana,
      inekOlum: s.inekOlum,
      gencKesim: s.gencKesim,
      gencOlum: s.gencOlum,
      yavruAtma: s.yavruAtma,
      olenDana: s.olenDana,
      alinan: s.alinan,
      satilanDana: s.satilanDana,
    );

/// Özet dosyası satırlarını şube günlük raporlarıyla birleştirir (18.12.2026
/// kararı): şube raporu olan işletmelerde hayvan, sağılan, süt ve olaylar şube
/// raporundan; personel ve taşeron o gün özet dosyası varsa ondan. Şube
/// raporunda olmayan işletmeler (Pankent, güvenlik, merkez, yönetici) ve şube
/// raporu olmayan günler özet dosyasından olduğu gibi alınır.
List<OzetSatir> subeIleBirlestir(List<OzetSatir> ozet, List<DetaySatir> detay) {
  if (detay.isEmpty) return [...ozet];
  final gunler = _gunlereGore(detay);
  final ozetGun = <DateTime, List<OzetSatir>>{};
  for (final o in ozet) {
    (ozetGun[gunu(o.tarih)] ??= []).add(o);
  }
  final sonuc = <OzetSatir>[];
  for (final g in {...ozetGun.keys, ...gunler.keys}) {
    final oz = ozetGun[g] ?? const <OzetSatir>[];
    final sube = gunler[g] == null ? const <String, _SubeGun>{} : _subeGunu(gunler[g]!, g);
    OzetSatir? ozBul(String ad) {
      for (final o in oz) {
        if (o.isletme == ad) return o;
      }
      return null;
    }

    final islenen = <String>{};
    for (final e in sube.entries) {
      final s = e.value, o = ozBul(e.key), b = s.bulunan;
      final fethiye = e.key == 'Fethiye Şube';
      final hol = fethiye ? ozBul('Fethiye Şube Holstein Besi') : null;
      final holSayi = fethiye && b.contains('hayvan') ? (s.holstein ?? hol?.hayvan ?? 0) : null;
      sonuc.add(_kopya(
        s.satir,
        personel: o?.personel ?? (oz.isEmpty ? s.satir.personel : 0),
        taseron: o?.taseron ?? (oz.isEmpty ? s.satir.taseron : 0),
        hayvan: b.contains('hayvan') ? s.satir.hayvan - (holSayi ?? 0) : (o?.hayvan ?? 0),
        sagilan: b.contains('sagilan') ? null : (o?.sagilan ?? 0),
        sut: b.contains('sut') ? null : (o?.sut ?? 0),
      ));
      islenen.add(e.key);
      if (holSayi != null) {
        sonuc.add(OzetSatir(
            tarih: s.satir.tarih,
            isletme: 'Fethiye Şube Holstein Besi',
            personel: hol?.personel ?? 0,
            taseron: hol?.taseron ?? 0,
            hayvan: holSayi));
        islenen.add('Fethiye Şube Holstein Besi');
      }
    }
    for (final o in oz) {
      if (!islenen.contains(o.isletme)) sonuc.add(o);
    }
  }
  return sonuc;
}

/// Günün işletme özeti (şube raporları esas, personel özet dosyasından).
CanliHayvanOzeti gunlukHayvanOzeti(RaporVerisi v, DateTime gun) =>
    canliHayvanOzeti(v, gun, gun);

class KaynakFarki {
  const KaynakFarki(this.isletme, this.gosterge, this.ozet, this.sube);
  final String isletme, gosterge;
  final double ozet, sube;
}

/// Aynı gün için özet dosyası ile şube günlük raporu arasındaki farklar.
/// Karşılaştırılan: hayvan, sağılan, süt, personel (özette girilmişse),
/// doğan, kayıp, kesim/satış.
/// İki kaynaktan biri o gün yoksa null.
List<KaynakFarki>? ozetSubeFarklari(RaporVerisi v, DateTime gun) {
  final oz = [for (final o in v.ozetDosyasi) if (ayniGun(o.tarih, gun)) o];
  final sube = _subeGunu([for (final d in v.detay) if (ayniGun(d.tarih, gun)) d], gun);
  if (oz.isEmpty || sube.isEmpty) return null;
  double kayip(OzetSatir s) =>
      s.buzagiOlum + s.inekOlum + s.gencOlum + s.yavruAtma + s.olenDana;
  double kesim(OzetSatir s) => s.kesimSatis + s.kesilenDana + s.gencKesim;
  final farklar = <KaynakFarki>[];
  for (final e in sube.entries) {
    final o = [
      for (final x in oz)
        if (x.isletme == e.key ||
            (e.key == 'Fethiye Şube' && x.isletme == 'Fethiye Şube Holstein Besi'))
          x
    ];
    if (o.isEmpty) continue;
    double t(double Function(OzetSatir) f) => o.fold(0.0, (a, x) => a + f(x));
    final s = e.value.satir, b = e.value.bulunan;
    final ad = e.value.satir.isletme == eskBesi ? 'ESK-Taşağıl' : e.key.split(' ').first;
    void ekle(String g, double oz, double sb) {
      if ((oz - sb).abs() >= 0.5) farklar.add(KaynakFarki(ad, g, oz, sb));
    }

    if (b.contains('hayvan')) ekle('Toplam hayvan', t((x) => x.hayvan), s.hayvan);
    if (b.contains('sagilan')) ekle('Sağılan hayvan', t((x) => x.sagilan), s.sagilan);
    if (b.contains('sut')) ekle('Süt üretimi', t((x) => x.sut), s.sut);
    final ozPersonel = t((x) => x.personel + x.taseron);
    if (b.contains('personel') && ozPersonel > 0) {
      ekle('Personel (taşeron dahil)', ozPersonel, s.personel + s.taseron);
    }
    ekle('Doğan buzağı', t((x) => x.dogan), s.dogan);
    ekle('Hayvan kaybı', t(kayip), kayip(s));
    ekle('Kesim / satış', t(kesim), kesim(s));
  }
  return farklar;
}
