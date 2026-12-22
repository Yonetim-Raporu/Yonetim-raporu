import 'dart:math' show pow;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/piyasa_hava.dart';
import 'bilesenler.dart';

// Piyasa, hava durumu ve kurum duyuruları (17.12.2026 kararı): Ortak › Piyasa ve Hava menüsünde tek ekran, beş sekme
// (Hava, Ürün, Hayvancılık, Girdi, Duyuru). Veri "Piyasa ve Duyuru Takibi" tablosundan sunucuda her gün 20:15'te hazırlanır
// (Zamanlanmış İşler › Piyasa, hava durumu ve duyurular). Satırlar dar tutulur; yana kaydırma gerekmez.

/// Hava durumunda gösterim sırası: çiftlik ve arazi konumları.
const havaBolgeSirasi = ['Aslım', 'Şekersüt', 'Taşağıl', 'Fidanlık', 'Pangev'];

const _gunAdlari = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

String _bugun([DateTime? simdi]) {
  final d = simdi ?? DateTime.now();
  return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
}

/// "2026-12-18" → "Cuma 18.12".
String _gunEtiket(String gun, String tarih) {
  final d = DateTime.tryParse(gun);
  if (d == null) return tarih;
  return '${_gunAdlari[d.weekday - 1]} ${'${d.day}'.padLeft(2, '0')}.${'${d.month}'.padLeft(2, '0')}';
}

/// Yarın için riskli tahmin bulunan konum sayısı (Ortak › Hava Durumu rozeti).
int havaRiskSayisi([DateTime? simdi]) {
  final v = PiyasaHava.yukle();
  if (v == null) return 0;
  final s = simdi ?? DateTime.now();
  final yarin = _bugun(DateTime(s.year, s.month, s.day + 1));
  return {for (final h in v.hava) if (h.gun == yarin && h.riskli) h.bolge}.length;
}

String _yuzde(double? v) => v == null ? '' : '${v > 0 ? '+' : ''}${sayi(v, ondalik: 1)}%';

Color? _degisimRengi(double? v) => v == null || v.abs() < 0.05 ? null : (v > 0 ? Renk.yesil : Renk.kirmizi);

/// Ortak › Piyasa ve Hava: tek ekran, sabit genişlikte beş sekme.
class PiyasaHavaEkran extends StatelessWidget {
  const PiyasaHavaEkran({super.key, this.simdi});

  /// Testlerde sabit gün.
  final DateTime? simdi;

  static const sekmeler = ['Hava', 'Ürün', 'Hayvancılık', 'Girdi', 'Duyuru'];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: VeriDeposu.ben,
        builder: (context, _) {
          final v = PiyasaHava.yukle();
          return DefaultTabController(
            length: sekmeler.length,
            child: Scaffold(
              appBar: AppBar(
                title: const Text('Piyasa ve Hava'),
                actions: const [TabloGuncelleButonu()],
                bottom: TabBar(
                  labelPadding: EdgeInsets.zero,
                  labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  labelColor: Colors.white,
                  unselectedLabelColor: const Color(0xCCFFFFFF),
                  indicatorColor: Colors.white,
                  tabs: [for (final s in sekmeler) Tab(text: s)],
                ),
              ),
              body: v == null
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: BilgiKutusu(
                          yazi: 'Piyasa ve hava verisi henüz hazırlanmadı. Sunucu her gün 20:15\'te okur; ilk kurulumda '
                              'Asistan › Sistem Yönetimi › Zamanlanmış İşler › "Piyasa, hava durumu ve duyurular" işini '
                              '"Şimdi çalıştır" ile başlatabilirsiniz.'))
                  : TabBarView(children: [
                      _liste(v, _havaKaynak, _hava(v, simdi)),
                      _liste(v, _urunKaynak, _urun(v)),
                      _liste(v, _hayvanKaynak, _fiyatlar(v.hayvancilik, 'Hayvancılık fiyatı kaydı bulunmuyor.')),
                      _liste(v, _girdiKaynak, _fiyatlar(v.girdi, 'Girdi fiyatı kaydı bulunmuyor.')),
                      _liste(v, _duyuruKaynak, _duyurular(v)),
                    ]),
            ),
          );
        },
      );
}

Widget _liste(PiyasaHava v, String kaynak, List<Widget> cocuklar) => RefreshIndicator(
      onRefresh: () => VeriDeposu.ben.yenile(),
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
        BilgiKutusu(yazi: '$kaynak${v.zaman.isEmpty ? '' : ' Son okuma: ${v.zaman}.'}'),
        for (final h in v.hatalar) BilgiKutusu(uyari: true, yazi: 'Okunamayan sayfa – $h'),
        ...cocuklar,
      ]),
    );

class _Satir extends StatelessWidget {
  const _Satir(this.etiket, this.deger, {this.renk, this.kalin = false});
  final String etiket, deger;
  final Color? renk;
  final bool kalin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(etiket, style: TextStyle(color: Renk.soluk, fontWeight: kalin ? FontWeight.w600 : null))),
          const SizedBox(width: 8),
          Flexible(
              child: Text(deger,
                  textAlign: TextAlign.right,
                  style: TextStyle(color: renk ?? Renk.yazi, fontWeight: kalin ? FontWeight.w700 : FontWeight.w600))),
        ]),
      );
}

class _Kart extends StatelessWidget {
  const _Kart({required this.baslik, required this.cocuklar, this.alt, this.renk, this.onTap});
  final String baslik;
  final String? alt;
  final Color? renk;
  final List<Widget> cocuklar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Renk.kart,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: renk ?? Renk.cizgi),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(baslik, style: TextStyle(fontWeight: FontWeight.w700, color: renk ?? Renk.yazi)),
              if (alt != null && alt!.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(alt!, style: const TextStyle(color: Renk.soluk, fontSize: 12))),
              const SizedBox(height: 6),
              ...cocuklar,
            ]),
          ),
        ),
      );
}

Widget _bos(String m) => Padding(padding: const EdgeInsets.only(top: 16), child: Text(m, style: const TextStyle(color: Renk.soluk)));

// ---------------------------------------------------------------------------------------------------------------
// HAVA

const _havaKaynak = 'Çiftlik ve arazi konumları için sonraki üç günün tahmini (Aslım, Şekersüt, Taşağıl, Fidanlık arazileri ve Pangev). '
    'Tahminler her akşam 19:37\'de web kaynaklarından alınır; risk değerlendirmesi don, ilaçlama, hasat, fırtına ve sıcak stres '
    'ölçütlerine göre yapılır. Konumlar Tarla Haritası parsel kayıtlarının merkez noktalarıdır.';

List<Widget> _hava(PiyasaHava v, DateTime? simdi) {
  final bugun = _bugun(simdi);
  final l = v.hava.where((h) => h.gun.compareTo(bugun) >= 0).toList();
  if (l.isEmpty) return [_bos('Güncel hava tahmini bulunamadı.')];
  final gruplar = <String, List<HavaTahmini>>{};
  for (final h in l) {
    gruplar.putIfAbsent(h.bolge, () => []).add(h);
  }
  int sira(String b) {
    final i = havaBolgeSirasi.indexOf(b);
    return i < 0 ? havaBolgeSirasi.length : i;
  }

  final bolgeler = gruplar.keys.toList()..sort((a, b) => sira(a) != sira(b) ? sira(a) - sira(b) : a.compareTo(b));
  return [
    for (final b in bolgeler)
      _Kart(
        baslik: b,
        renk: gruplar[b]!.any((h) => h.riskli) ? Renk.amber : null,
        alt: gruplar[b]!.first.kaynak,
        cocuklar: [
          for (final h in (gruplar[b]!..sort((x, y) => x.gun.compareTo(y.gun)))) ...[
            _Satir(
              _gunEtiket(h.gun, h.tarih),
              '${sayi(h.enDusuk)} / ${sayi(h.enYuksek)} °C · ${sayi(h.yagis, ondalik: 1)} mm'
                  '${h.olasilik == null ? '' : ' (%${sayi(h.olasilik)})'}',
              kalin: true,
            ),
            _Satir('Rüzgâr / hamle', '${sayi(h.ruzgar)} / ${sayi(h.hamle)} km/sa'),
            if (h.risk.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 6),
                child: Text(h.risk,
                    style: TextStyle(fontSize: 12.5, color: h.riskli ? Renk.amber : Renk.yesil, fontWeight: FontWeight.w600)),
              ),
          ],
        ],
      ),
  ];
}

// ---------------------------------------------------------------------------------------------------------------
// ÜRÜN (borsa)

const _urunKaynak = 'Konya Ticaret Borsası günlük bülteni (her iş günü) ve TMO hububat alım / satış fiyatları (TL/kg). '
    'Değişim, ürünün bir önceki kaydına göredir.';

List<Widget> _urun(PiyasaHava v) {
  final g = grupla<BorsaFiyati>(v.borsa, (b) => '${b.borsa} · ${b.urun}', (b) => b.gun);
  final gecmis = v.gecmis.isEmpty
      ? null
      : Builder(
          builder: (context) => _Kart(
                baslik: 'Geçmiş dönem karşılaştırması',
                alt: 'Konya Ticaret Borsası aylık (2026) ve yıllık (2021–2025) bülten ortalamaları',
                renk: Renk.mavi,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GecmisFiyatEkran())),
                cocuklar: const [_Satir('Ürün, yem ve hayvancılık', 'Aç ›', kalin: true)],
              ));
  if (g.isEmpty) return [if (gecmis != null) gecmis, _bos('Borsa fiyatı kaydı bulunmuyor.')];
  return [
    if (gecmis != null) gecmis,
    for (final (_, l) in g)
      _Kart(
        baslik: l.first.urun,
        alt: '${l.first.borsa} · son bülten ${l.first.tarih}',
        cocuklar: [
          _Satir('Ortalama', '${sayi(l.first.ortalama, ondalik: 2)} TL/kg', kalin: true),
          if (l.first.enAz != null || l.first.enCok != null)
            _Satir('En az – en çok', '${sayi(l.first.enAz, ondalik: 2)} – ${sayi(l.first.enCok, ondalik: 2)} TL/kg'),
          if (l.length > 1)
            _Satir('Önceki kayda göre (${l[1].tarih})', _yuzde(yuzdeDegisim(l.first.ortalama, l[1].ortalama)),
                renk: _degisimRengi(yuzdeDegisim(l.first.ortalama, l[1].ortalama))),
          if (l.length > 2) ...[
            const Divider(height: 14),
            for (final x in l.skip(1).take(6)) _Satir(x.tarih, '${sayi(x.ortalama, ondalik: 2)} TL/kg'),
          ],
        ],
      ),
  ];
}

// ---------------------------------------------------------------------------------------------------------------
// HAYVANCILIK ve GİRDİ

const _hayvanKaynak = 'Ulusal Süt Konseyi çiğ süt tavsiye fiyatı ve destekleri, Et ve Süt Kurumu alım fiyatları ve borsalardaki '
    'canlı hayvan fiyatları. Her cuma taranır.';
const _girdiKaynak = 'Yem hammaddeleri (arpa, mısır, soya küspesi, saman, yonca; TMO yem satış fiyatı), gübre, motorin ve tarımsal '
    'sulama elektrik tarifesi. Her cuma taranır; piyasa fiyatıdır, muhasebe alış fiyatı Mali Raporlar\'dadır.';

List<Widget> _fiyatlar(List<FiyatKaydi> kayitlar, String bosMesaj) {
  final g = grupla<FiyatKaydi>(kayitlar, (f) => f.kalem, (f) => f.gun);
  if (g.isEmpty) return [_bos(bosMesaj)];
  return [
    for (final (kalem, l) in g)
      Builder(builder: (_) {
        final s = l.first;
        final d = s.degisim ?? (l.length > 1 ? yuzdeDegisim(s.deger, l[1].deger) : null);
        return _Kart(
          baslik: kalem,
          alt: [s.kurum, s.tarih].where((x) => x.isNotEmpty).join(' · '),
          cocuklar: [
            _Satir('Son değer', '${sayi(s.deger, ondalik: 2)} ${s.birim}'.trim(), kalin: true),
            if (d != null) _Satir('Önceki değere göre', _yuzde(d), renk: _degisimRengi(d)),
            if (l.length > 1) ...[
              const Divider(height: 14),
              for (final x in l.skip(1).take(6)) _Satir(x.tarih, '${sayi(x.deger, ondalik: 2)} ${x.birim}'.trim()),
            ],
          ],
        );
      }),
  ];
}

// ---------------------------------------------------------------------------------------------------------------
// DUYURU

const _duyuruKaynak = 'Tarım ve Orman Bakanlığı destekleri, TKDK çağrıları, il müdürlüğü hayvan hastalığı duyuruları, zirai mücadele '
    'uyarıları, şeker pancarı, kuraklık ve su, TARSİM duyuruları. Her cuma taranır; özetler kurum duyurusunun aslıyla teyit edilmelidir.';

List<Widget> _duyurular(PiyasaHava v) {
  final l = v.duyurular..sort((a, b) => b.gun.compareTo(a.gun));
  if (l.isEmpty) return [_bos('Kayıtlı duyuru bulunmuyor.')];
  return [
    for (final d in l)
      _Kart(
        baslik: d.konu.isEmpty ? d.kurum : d.konu,
        alt: [d.kurum, d.tarih].where((x) => x.isNotEmpty).join(' · '),
        renk: d.onem.toLowerCase() == 'yüksek' ? Renk.kirmizi : null,
        onTap: Uri.tryParse(d.baglanti)?.hasScheme == true
            ? () => launchUrl(Uri.parse(d.baglanti), mode: LaunchMode.externalApplication)
            : null,
        cocuklar: [
          if (d.ozet.isNotEmpty) Text(d.ozet, style: const TextStyle(fontSize: 13, color: Renk.yazi, height: 1.35)),
          if (d.sonTarih.isNotEmpty) _Satir('Son başvuru / geçerlilik', d.sonTarih, kalin: true),
          if (d.onem.isNotEmpty) _Satir('Önem', d.onem, renk: d.onem.toLowerCase() == 'yüksek' ? Renk.kirmizi : null),
        ],
      ),
  ];
}

// ---------------------------------------------------------------------------------------------------------------
// GEÇMİŞ DÖNEM (22.12.2026): Konya Ticaret Borsası aylık ve yıllık bülten ortalamaları.

const _gecmisKaynak = 'Konya Ticaret Borsası 2026 aylık satış salonu bültenleri ve 2021–2025 yıllık bültenleri; hazır müstahsil '
    'satışları, işlem miktarına göre ağırlıklı ortalama. Aylık bülten yalnızca hububatı kapsar; yem, süt ve hayvan fiyatları yıllıktır. '
    'Ortalamalar enflasyondan arındırılmamıştır (cari TL).';

/// Ortak › Piyasa ve Hava › Ürün › Geçmiş dönem karşılaştırması.
class GecmisFiyatEkran extends StatelessWidget {
  const GecmisFiyatEkran({super.key});

  @override
  Widget build(BuildContext context) {
    final v = PiyasaHava.yukle();
    final urunler = <String, List<DonemFiyati>>{};
    for (final x in v?.gecmis ?? const <DonemFiyati>[]) {
      urunler.putIfAbsent(x.urun, () => []).add(x);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Geçmiş dönem fiyatları')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
        const BilgiKutusu(yazi: _gecmisKaynak),
        if (urunler.isEmpty) _bos('Geçmiş dönem kaydı bulunmuyor.'),
        for (final e in urunler.entries) _gecmisKart(e.key, e.value),
      ]),
    );
  }
}

Widget _gecmisKart(String urun, List<DonemFiyati> l) {
  final yillar = l.where((x) => x.yillik).toList();
  final aylar = l.where((x) => !x.yillik).toList();
  final birim = l.first.birim;
  final ondalik = birim == 'TL/baş' ? 0 : 2;
  String f(double? d) => '${sayi(d, ondalik: ondalik)} $birim';
  final sonYil = yillar.isEmpty ? null : yillar.last;
  final sonAy = aylar.isEmpty ? null : aylar.last;
  DonemFiyati? enDusuk, enYuksek;
  for (final a in aylar) {
    if (a.ortalama == null) continue;
    if (enDusuk == null || a.ortalama! < enDusuk.ortalama!) enDusuk = a;
    if (enYuksek == null || a.ortalama! > enYuksek.ortalama!) enYuksek = a;
  }
  final ilkYil = yillar.isEmpty ? null : yillar.first;
  final yilSayisi = yillar.length - 1;
  final bilesik = ilkYil?.ortalama != null && sonYil?.ortalama != null && yilSayisi > 0 && ilkYil!.ortalama! > 0
      ? (pow(sonYil!.ortalama! / ilkYil!.ortalama!, 1 / yilSayisi).toDouble() - 1) * 100
      : null;
  final ayFark = sonAy == null ? null : yuzdeDegisim(sonAy.ortalama, sonYil?.ortalama);
  return _Kart(baslik: urun, alt: 'Konya Ticaret Borsası · ağırlıklı ortalama', cocuklar: [
    if (sonAy != null) ...[
      _Satir('Son ay (${sonAy.donem})', f(sonAy.ortalama), kalin: true),
      if (ayFark != null && sonYil != null)
        _Satir('${sonYil.donem} yıllık ortalamasına göre', _yuzde(ayFark), renk: _degisimRengi(ayFark)),
      if (enDusuk != null && enYuksek != null && aylar.length > 1) ...[
        _Satir('${sonAy.donem.split(' ').last} en düşük ay', '${enDusuk.donem.split(' ').first} · ${f(enDusuk.ortalama)}'),
        _Satir('${sonAy.donem.split(' ').last} en yüksek ay', '${enYuksek.donem.split(' ').first} · ${f(enYuksek.ortalama)}'),
      ],
      const Divider(height: 14),
    ],
    for (final y in yillar.reversed) _Satir(y.donem, f(y.ortalama)),
    if (bilesik != null)
      _Satir('${ilkYil!.donem}–${sonYil!.donem} yıllık ortalama artış', _yuzde(bilesik), kalin: true),
  ]);
}
