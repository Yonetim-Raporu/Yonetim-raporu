import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/ortak_kaynaklar.dart';
import '../veri/sut_kullanim.dart';
import 'bilesenler.dart';
import 'esk.dart' show tl;

// Ortak drive kaynaklarından beslenen bölümler (16.12.2026 kararı): Kaba Yem Dengesi, Besi ve Kesim, Toprak ve Su Analizleri,
// Satışlar, Makine Parkı ve Yakıt, Süt ve Sürü Kontrol, Bütçe ve Hedef. Veri sunucuda her gün 06:30'da hazırlanır
// (Zamanlanmış İşler › Ortak drive kaynakları). Ekranlar yana kaydırma gerektirmeyecek şekilde dar satırlarla düzenlenmiştir.

const _ayAdlari = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

String _ayEtiket(String ay) {
  final p = ay.split('-');
  if (p.length < 2) return ay;
  final i = int.tryParse(p[1]) ?? 0;
  return i >= 1 && i <= 12 ? '${_ayAdlari[i - 1]} ${p[0]}' : ay;
}

bool _yilinda(Object? ay) => metinAl(ay).startsWith('${Donem.yil}');

/// Ortak iskelet: veri yoksa açıklama, varsa kaynak notu + içerik; sekmeli.
class _Iskelet extends StatelessWidget {
  const _Iskelet({required this.baslik, required this.sekmeler, required this.govde, required this.kaynak});
  final String baslik;
  final List<String> sekmeler;
  final List<Widget> Function(OrtakKaynaklar v) govde;
  final String kaynak;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: VeriDeposu.ben,
        builder: (context, _) {
          final v = OrtakKaynaklar.yukle();
          final sayfalar = v == null ? null : govde(v);
          return DefaultTabController(
            length: sekmeler.length,
            child: Scaffold(
              appBar: AppBar(
                title: Text(baslik),
                actions: const [TabloGuncelleButonu()],
                bottom: sekmeler.length < 2
                    ? null
                    : TabBar(
                        isScrollable: sekmeler.length > 3,
                        labelColor: Colors.white,
                        unselectedLabelColor: const Color(0xCCFFFFFF),
                        indicatorColor: Colors.white,
                        tabs: [for (final s in sekmeler) Tab(text: s)],
                      ),
              ),
              body: sayfalar == null
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: BilgiKutusu(
                          yazi: 'Ortak drive kaynakları henüz hazırlanmadı. Sunucu her gün 06:30\'da okur; ilk kurulumda '
                              'Asistan › Zamanlanmış İşler › "Ortak drive kaynakları" işini "Şimdi çalıştır" ile başlatabilirsiniz.'),
                    )
                  : sekmeler.length < 2
                      ? _Liste(v: v!, kaynak: kaynak, cocuklar: [sayfalar.first])
                      : TabBarView(children: [for (final s in sayfalar) _Liste(v: v!, kaynak: kaynak, cocuklar: [s])]),
            ),
          );
        },
      );
}

class _Liste extends StatelessWidget {
  const _Liste({required this.v, required this.kaynak, required this.cocuklar});
  final OrtakKaynaklar v;
  final String kaynak;
  final List<Widget> cocuklar;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () => VeriDeposu.ben.yenile(),
        child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
          BilgiKutusu(yazi: '$kaynak${v.zaman.isEmpty ? '' : ' Son okuma: ${v.zaman}.'}'),
          for (final h in v.hatalar) BilgiKutusu(uyari: true, yazi: 'Okunamayan bölüm – $h'),
          ...cocuklar,
        ]),
      );
}

/// Etiket – değer satırı (dar ekran).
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
  const _Kart({required this.baslik, required this.cocuklar, this.alt, this.renk});
  final String baslik;
  final String? alt;
  final Color? renk;
  final List<Widget> cocuklar;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        decoration: BoxDecoration(
          color: Renk.kart,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: renk ?? Renk.cizgi),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(baslik, style: TextStyle(fontWeight: FontWeight.w700, color: renk ?? Renk.yazi)),
          if (alt != null && alt!.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 2), child: Text(alt!, style: const TextStyle(color: Renk.soluk, fontSize: 12))),
          const SizedBox(height: 6),
          ...cocuklar,
        ]),
      );
}

Widget _bos(String m) => Padding(padding: const EdgeInsets.only(top: 16), child: Text(m, style: const TextStyle(color: Renk.soluk)));

String _kg(double? v) {
  if (v == null) return '—';
  return v.abs() >= 10000 ? '${sayi(v / 1000, ondalik: 1)} ton' : '${sayi(v)} kg';
}

/// Toplama: anahtar → toplam.
Map<String, double> _topla(Iterable<Map<String, dynamic>> l, String anahtar, String alan) {
  final m = <String, double>{};
  for (final x in l) {
    final k = metinAl(x[anahtar]);
    m[k] = (m[k] ?? 0) + (sayiAl(x[alan]) ?? 0);
  }
  return m;
}

// ---------------------------------------------------------------------------------------------------------------
// KABA YEM DENGESİ

class KabaYemEkran extends StatelessWidget {
  const KabaYemEkran({super.key});

  @override
  Widget build(BuildContext context) => _Iskelet(
        baslik: 'Kaba Yem Dengesi',
        sekmeler: const ['İhtiyaç Planı', 'Üretim ve Alım', 'Ekim ve Tonaj'],
        kaynak: 'Kaynak: Kaba Yem Alımı ortak drive\'ı – Çiftlikler Kaba Yem Alımı ve Üretim İcmali (kantar kayıtları) ve '
            'Çiftlikler Kaba Yem İhtiyaçları planı. Plaka, kartela ve firma bilgisi alınmaz.',
        govde: (v) => [_ihtiyac(v), _uretimAlim(v), _ozet(v)],
      );

  Widget _ihtiyac(OrtakKaynaklar v) {
    final bloklar = v.liste('kabaYem', 'ihtiyac');
    if (bloklar.isEmpty) return _bos('İhtiyaç planı bulunamadı.');
    return Column(children: [
      for (final b in bloklar)
        _Kart(
          baslik: metinAl(b['baslik']),
          alt: metinAl(b['not']),
          cocuklar: [
            for (final s in haritalar(b['satirlar'])) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(metinAl(s['ciftlik']), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              _Satir('Hayvan / günlük', '${sayi(sayiAl(s['hayvan']))} baş · ${sayi(sayiAl(s['gunluk']), ondalik: 2)} kg'),
              _Satir('Fire dahil tüketim', _kg(sayiAl(s['fireli']))),
              _Satir('Mevcut stok', _kg(sayiAl(s['mevcut']))),
              _Satir('İşletmede üretim beklentisi', _kg(sayiAl(s['uretim']))),
              _Satir('Dışarıdan temin gereken', _kg(sayiAl(s['disTemin'])),
                  renk: (sayiAl(s['disTemin']) ?? 0) > 0 ? Renk.kirmizi : Renk.yesil, kalin: true),
            ],
          ],
        ),
    ]);
  }

  Widget _uretimAlim(OrtakKaynaklar v) {
    final l = v.liste('kabaYem', 'kantar').where((x) => _yilinda(x['ay'])).toList();
    if (l.isEmpty) return _bos('${Donem.yil} yılına ait kantar kaydı bulunamadı.');
    final gruplar = <String, List<Map<String, dynamic>>>{};
    for (final x in l) {
      gruplar.putIfAbsent('${x['ciftlik']} · ${x['urun']}${x['disAlim'] == true ? ' (dış alım)' : ''}', () => []).add(x);
    }
    final anahtarlar = gruplar.keys.toList()..sort();
    return Column(children: [
      for (final k in anahtarlar)
        _Kart(
          baslik: k,
          alt: 'Toplam ${_kg(gruplar[k]!.fold<double>(0, (a, x) => a + (sayiAl(x['kg']) ?? 0)))} · '
              '${gruplar[k]!.fold<int>(0, (a, x) => a + (sayiAl(x['sefer'])?.toInt() ?? 0))} sefer',
          cocuklar: [
            for (final e in (_topla(gruplar[k]!, 'ay', 'kg').entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
              _Satir(_ayEtiket(e.key), _kg(e.value)),
            for (final e in (_topla(gruplar[k]!.where((x) => metinAl(x['parsel']).isNotEmpty), 'parsel', 'kg').entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value))))
              _Satir('Parsel: ${e.key}', _kg(e.value)),
          ],
        ),
    ]);
  }

  Widget _ozet(OrtakKaynaklar v) {
    final l = v.liste('kabaYem', 'ozet');
    if (l.isEmpty) return _bos('Özet sayfası bulunamadı.');
    final gruplar = <String, List<Map<String, dynamic>>>{};
    for (final x in l) {
      gruplar.putIfAbsent(metinAl(x['ciftlik']), () => []).add(x);
    }
    return Column(children: [
      const BilgiKutusu(
          uyari: true,
          yazi: 'Çıkan tonaj kaynakta yazıldığı gibi gösterilir; dosyada kg ve ton birlikte kullanıldığı için birim teyit edilmelidir.'),
      for (final e in gruplar.entries)
        _Kart(baslik: e.key, cocuklar: [
          for (final x in e.value)
            _Satir(metinAl(x['urun']), '${sayi(sayiAl(x['dekar']))} da · ${metinAl(x['tonaj']).isEmpty ? '—' : x['tonaj']}'),
        ]),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------------
// BESİ VE KESİM

class BesiKesimEkran extends StatelessWidget {
  const BesiKesimEkran({super.key});

  @override
  Widget build(BuildContext context) => _Iskelet(
        baslik: 'Besi ve Kesim',
        sekmeler: const ['Besi Özeti', 'Tartım', 'Kesim Sonucu', 'Kesim Fiyatları'],
        kaynak: 'Kaynak: Hayvan Kesim ve Alım Raporları, KESİM ortak drive\'ı (SAP kesim dökümü ve haftalık kesim fiyatları), '
            'Şekersüt besi ve Aslım tartım icmalleri. Küpe numarası, firma, plaka ve görevli bilgisi alınmaz. '
            'ESK-Taşağıl besisi ESK bölümünde ayrıca izlenir.',
        govde: (v) => [_besi(v), _tartim(v), _kesim(v), _fiyat(v)],
      );

  Widget _besi(OrtakKaynaklar v) {
    final b = v.bolum('besiKesim')['besiOzet'];
    final basliklar = [for (final x in (b is Map && b['basliklar'] is List ? b['basliklar'] as List : const [])) '$x'];
    final satirlar = haritalar(b is Map ? b['satirlar'] : null);
    final alim = v.liste('besiKesim', 'hayvanAlim').where((x) => _yilinda(x['ay'])).toList();
    return Column(children: [
      if (satirlar.isEmpty) _bos('Besi özet tablosu bulunamadı.'),
      for (final s in satirlar)
        _Kart(baslik: metinAl(s['ad']), cocuklar: [
          for (var i = 0; i < basliklar.length; i++)
            if (i < (s['degerler'] as List).length && sayiAl((s['degerler'] as List)[i]) != null)
              _Satir(basliklar[i], sayi(sayiAl((s['degerler'] as List)[i])), kalin: basliklar[i].toUpperCase().contains('KALAN')),
        ]),
      if (alim.isNotEmpty)
        _Kart(baslik: 'Dışarıdan hayvan alımı (${Donem.yil})', cocuklar: [
          for (final x in alim)
            _Satir('${_ayEtiket(metinAl(x['ay']))} · ${x['ciftlik']} · ${x['cins']}',
                '${sayi(sayiAl(x['bas']))} baş · ${_kg(sayiAl(x['kg']))}'),
        ]),
    ]);
  }

  Widget _tartim(OrtakKaynaklar v) {
    final l = v.liste('besiKesim', 'tartim')..sort((a, b) => metinAl(b['tarih']).compareTo(metinAl(a['tarih'])));
    if (l.isEmpty) return _bos('Tartım kaydı bulunamadı.');
    return Column(children: [
      const BilgiKutusu(
          yazi: 'G.C.A.A.: grubun son tartımdaki ortalama günlük canlı ağırlık artışı (kg/gün). Kaynakta gram yazılan değerler kg\'a çevrilmiştir.'),
      for (final x in l)
        _Kart(
          baslik: '${x['ciftlik']} · ${x['grup']}',
          alt: 'Son tartım ${metinAl(x['tarih'])}${metinAl(x['giris']).isEmpty ? '' : ' · giriş ${x['giris']}'}',
          renk: (sayiAl(x['gcaa']) ?? 1) < 1 ? Renk.amber : null,
          cocuklar: [
            _Satir('Hayvan sayısı', sayi(sayiAl(x['bas']))),
            _Satir('Ortalama canlı ağırlık', _kg(sayiAl(x['ortKg']))),
            _Satir('G.C.A.A.', sayiAl(x['gcaa']) == null ? '—' : '${sayi(sayiAl(x['gcaa']), ondalik: 2)} kg/gün', kalin: true),
          ],
        ),
    ]);
  }

  Widget _kesim(OrtakKaynaklar v) {
    final sap = v.liste('besiKesim', 'sapKesim').where((x) => _yilinda(x['ay'])).toList();
    final sonuc = v.liste('besiKesim', 'kesimSonuc').where((x) => _yilinda(x['ay'])).toList();
    if (sap.isEmpty && sonuc.isEmpty) return _bos('${Donem.yil} yılına ait kesim kaydı bulunamadı.');
    final cf = <String, List<Map<String, dynamic>>>{};
    for (final x in sap) {
      cf.putIfAbsent(metinAl(x['ciftlik']), () => []).add(x);
    }
    double t(List<Map<String, dynamic>> l, String a) => l.fold<double>(0, (s, x) => s + (sayiAl(x[a]) ?? 0));
    return Column(children: [
      for (final e in cf.entries)
        _Kart(baslik: '${e.key} – SAP kesim (${Donem.yil})', cocuklar: [
          _Satir('Kesilen', '${sayi(t(e.value, 'bas'))} baş'),
          _Satir('Net karkas', _kg(t(e.value, 'karkasKg'))),
          _Satir('Ortalama karkas', t(e.value, 'bas') > 0 ? '${sayi(t(e.value, 'karkasKg') / t(e.value, 'bas'), ondalik: 1)} kg' : '—'),
          _Satir('Net tutar', tl(t(e.value, 'tutar'))),
          _Satir('Toplam maliyet', tl(t(e.value, 'maliyet'))),
          _Satir('Kazanç', tl(t(e.value, 'kazanc')), kalin: true, renk: t(e.value, 'kazanc') < 0 ? Renk.kirmizi : Renk.yesil),
          _Satir('Baş başına kazanç', t(e.value, 'bas') > 0 ? tl(t(e.value, 'kazanc') / t(e.value, 'bas')) : '—'),
          const Divider(),
          for (final c in (_topla(e.value, 'cins', 'bas').entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
            _Satir(c.key.isEmpty ? 'Belirtilmemiş' : c.key, '${sayi(c.value)} baş'),
        ]),
      if (sonuc.isNotEmpty)
        _Kart(baslik: 'Kesim sonucu – kesim tipine göre (${Donem.yil})', cocuklar: [
          for (final e in (_topla(sonuc, 'tip', 'bas').entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
            _Satir(e.key, '${sayi(e.value)} baş',
                renk: RegExp('ZORUNLU|SİGORTA|ACİL', caseSensitive: false).hasMatch(e.key.toUpperCase()) ? Renk.amber : null),
        ]),
    ]);
  }

  Widget _fiyat(OrtakKaynaklar v) {
    final l = v.liste('besiKesim', 'kesimFiyat');
    if (l.isEmpty) return _bos('Kesim fiyat tablosu bulunamadı.');
    final haftalar = <String>[];
    for (final x in l) {
      final k = '${x['sayfa']} · ${x['hafta']}';
      if (!haftalar.contains(k)) haftalar.add(k);
    }
    final son = haftalar.reversed.take(4).toList();
    return Column(children: [
      for (final h in son)
        _Kart(
          baslik: h,
          alt: metinAl(l.firstWhere((x) => '${x['sayfa']} · ${x['hafta']}' == h)['aralik']),
          cocuklar: [
            for (final x in l.where((x) => '${x['sayfa']} · ${x['hafta']}' == h))
              _Satir(metinAl(x['kalem']),
                  '${sayi(sayiAl(x['yeni']), ondalik: 2)} TL${sayiAl(x['onceki']) != null && sayiAl(x['onceki']) != sayiAl(x['yeni']) ? ' (önceki ${sayi(sayiAl(x['onceki']), ondalik: 2)})' : ''}'),
          ],
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------------
// TOPRAK VE SU ANALİZLERİ

class AnalizlerEkran extends StatelessWidget {
  const AnalizlerEkran({super.key});

  @override
  Widget build(BuildContext context) => _Iskelet(
        baslik: 'Toprak ve Su Analizleri',
        sekmeler: const ['Su', 'Toprak'],
        kaynak: 'Kaynak: ANALİZLER ortak drive\'ı ve Çiftlikler Tarım › ANALİZLER klasöründeki laboratuvar raporları (PDF, yazı tanımayla okunur). '
            'Değerler rapor aslıyla teyit edilmelidir. Laboratuvar personeli bilgisi alınmaz.',
        govde: (v) => [_su(v), _toprak(v)],
      );

  Widget _su(OrtakKaynaklar v) {
    final l = haritalar(v.bolum('analizler')['su']);
    final okunamadi = [for (final x in (v.bolum('analizler')['okunamadi'] as List? ?? const [])) '$x'];
    return Column(children: [
      if (v.ocrKalan > 0) BilgiKutusu(uyari: true, yazi: '${v.ocrKalan} PDF sunucuda okunuyor; bir süre sonra yenileyin.'),
      if (l.isEmpty) _bos('Su analiz raporu bulunamadı.'),
      for (final x in l)
        _Kart(
          baslik: '${metinAl(x['isletme']).isEmpty ? x['dosya'] : x['isletme']} · ${metinAl(x['tarih'])}',
          alt: 'Rapor ${metinAl(x['raporNo'])} · ${metinAl(x['raporTarihi'])}',
          renk: (sayiAl(x['uygunDegil']) ?? 0) > 0 ? Renk.kirmizi : Renk.yesil,
          cocuklar: [
            _Satir('Sonuç', (sayiAl(x['uygunDegil']) ?? 0) > 0 ? '${sayi(sayiAl(x['uygunDegil']))} parametre uygun değil' : 'Uygun',
                renk: (sayiAl(x['uygunDegil']) ?? 0) > 0 ? Renk.kirmizi : Renk.yesil, kalin: true),
            _Satir('İncelenen', [for (final p in (x['parametreler'] as List? ?? const [])) '$p'].join(', ')),
          ],
        ),
      for (final h in okunamadi) BilgiKutusu(uyari: true, yazi: 'Okunamadı: $h'),
    ]);
  }

  Widget _toprak(OrtakKaynaklar v) {
    final l = haritalar(v.bolum('analizler')['toprak'])
      ..sort((a, b) => '${a['ciftlik']}${a['parsel']}'.compareTo('${b['ciftlik']}${b['parsel']}'));
    if (l.isEmpty) return _bos('Toprak analiz raporu bulunamadı.');
    return Column(children: [
      for (final x in l)
        _Kart(
          baslik: '${x['ciftlik']} · ${metinAl(x['parsel']).isEmpty ? 'Parsel belirtilmemiş' : x['parsel']}',
          alt: 'Analiz tarihi ${metinAl(x['tarih'])}',
          cocuklar: [
            for (final d in haritalar(x['degerler']))
              _Satir(metinAl(d['ad']),
                  '${sayi(sayiAl(d['deger']), ondalik: 2)} ${metinAl(d['birim'])}${metinAl(d['degerlendirme']).isEmpty ? '' : ' · ${d['degerlendirme']}'}',
                  renk: RegExp(r'^(ÇOK AZ|AZ)$').hasMatch(metinAl(d['degerlendirme']).toUpperCase()) ? Renk.amber : null),
          ],
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------------
// MAKİNE PARKI VE YAKIT

class MakineParkiEkran extends StatelessWidget {
  const MakineParkiEkran({super.key});

  @override
  Widget build(BuildContext context) => _Iskelet(
        baslik: 'Makine Parkı ve Yakıt',
        sekmeler: const ['Motorin', 'Duran Varlık'],
        kaynak: 'Kaynak: MOTORİN KAYIT ÇİFTLİKLER ve DURAN VARLIK ortak drive\'ları. Teslim eden kişi, plaka, zimmet ve açıklama '
            'bilgileri alınmaz; plakalı araçlar tek kalemde toplanır.',
        govde: (v) => [_motorin(v), _duranVarlik(v)],
      );

  Widget _motorin(OrtakKaynaklar v) {
    final l = haritalar(v.bolum('motorin')['tuketim']).where((x) => _yilinda(x['ay'])).toList();
    final gelen = haritalar(v.bolum('motorin')['tankGelen']).where((x) => _yilinda(x['ay'])).toList();
    if (l.isEmpty && gelen.isEmpty) return _bos('${Donem.yil} yılına ait motorin kaydı bulunamadı.');
    final cf = <String, List<Map<String, dynamic>>>{};
    for (final x in l) {
      cf.putIfAbsent(metinAl(x['ciftlik']), () => []).add(x);
    }
    final gelenCf = _topla(gelen, 'ciftlik', 'litre');
    return Column(children: [
      for (final e in cf.entries) _motorinKart(e.key, e.value, gelenCf[e.key]),
    ]);
  }

  Widget _motorinKart(String ciftlik, List<Map<String, dynamic>> l, double? gelen) {
    final mk = <String, List<Map<String, dynamic>>>{};
    for (final x in l) {
      mk.putIfAbsent(metinAl(x['makine']), () => []).add(x);
    }
    double lt(List<Map<String, dynamic>> l) => l.fold<double>(0, (a, x) => a + (sayiAl(x['litre']) ?? 0));
    final sirali = mk.entries.toList()..sort((a, b) => lt(b.value).compareTo(lt(a.value)));
    final toplam = l.fold<double>(0, (a, x) => a + (sayiAl(x['litre']) ?? 0));
    return _Kart(
      baslik: '$ciftlik (${Donem.yil})',
      alt: 'Tüketim ${sayi(toplam)} lt${gelen == null ? '' : ' · tanka gelen ${sayi(gelen)} lt'}',
      cocuklar: [
        for (final e in sirali) _Satir(e.key, _makineDeger(e.value)),
      ],
    );
  }

  /// Litre; sayaç (km / çalışma saati) aralığı varsa birim başına tüketim.
  String _makineDeger(List<Map<String, dynamic>> l) {
    final lt = l.fold<double>(0, (a, x) => a + (sayiAl(x['litre']) ?? 0));
    final mins = [for (final x in l) if (sayiAl(x['sayacMin']) != null) sayiAl(x['sayacMin'])!];
    final maxs = [for (final x in l) if (sayiAl(x['sayacMax']) != null) sayiAl(x['sayacMax'])!];
    if (mins.isEmpty || maxs.isEmpty) return '${sayi(lt)} lt';
    final aralik = maxs.reduce((a, b) => a > b ? a : b) - mins.reduce((a, b) => a < b ? a : b);
    return aralik > 0 ? '${sayi(lt)} lt · ${sayi(lt / aralik, ondalik: 2)} lt/sayaç birimi' : '${sayi(lt)} lt';
  }

  Widget _duranVarlik(OrtakKaynaklar v) {
    final l = v.liste('duranVarlik');
    if (l.isEmpty) return _bos('Duran varlık listesi bulunamadı.');
    return Column(children: [
      const BilgiKutusu(
          yazi: 'Makine ve ekipman satırları tanımına göre ayrılır (traktör, biçerdöver, römork, pompa, pivot vb.). '
              'Bakım onarım kayıtlarında makine adı bu listeden seçilecek şekilde eşleştirilebilir.'),
      for (final d in l)
        _Kart(
          baslik: metinAl(d['dosya']),
          alt: d['hata'] != null ? 'Okunamadı: ${d['hata']}' : '${sayi(sayiAl(d['satirSayisi']))} kayıt · güncelleme ${metinAl(d['tarih'])}',
          cocuklar: [
            for (final s in haritalar(d['siniflar']).take(8))
              _Satir(metinAl(s['sinif']), '${sayi(sayiAl(s['adet']))} adet${(sayiAl(s['net']) ?? 0) > 0 ? ' · net ${tl(sayiAl(s['net']))}' : ''}'),
            if (haritalar(d['makineler']).isNotEmpty) ...[
              const Divider(),
              Text('Makine ve ekipman (${haritalar(d['makineler']).length})', style: const TextStyle(fontWeight: FontWeight.w600)),
              for (final m in haritalar(d['makineler']))
                _Satir(metinAl(m['tanim']), [metinAl(m['tarih']), if (sayiAl(m['net']) != null) 'net ${tl(sayiAl(m['net']))}'].where((x) => x.isNotEmpty).join(' · ')),
            ],
            for (final s in haritalar(d['sayfalar']).where((s) => metinAl(s['durum']).contains('bulunamadı')))
              _Satir('Sayfa: ${s['ad']}', metinAl(s['durum']), renk: Renk.amber),
          ],
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------------
// SÜT VE SÜRÜ KONTROL (kontrol kaynakları; resmi değerler şube raporları ve SAP'tadır)

class SutSuruKontrolEkran extends StatefulWidget {
  const SutSuruKontrolEkran({super.key});

  @override
  State<SutSuruKontrolEkran> createState() => _SutSuruKontrolEkranState();
}

class _SutSuruKontrolEkranState extends State<SutSuruKontrolEkran> {
  int? _ay;

  @override
  Widget build(BuildContext context) => _Iskelet(
        baslik: 'Süt ve Sürü Kontrol',
        sekmeler: const ['Süt Üretimi', 'Doğum ve Ölüm Oranları', 'Satılmayan Süt'],
        kaynak: 'Kaynak: HAYVANCILIK GÜNLÜK RAPORLAR ortak drive\'ı – Günlük Üretilen Süt Bilgileri ve Doğum - Ölüm Oranları. '
            'Bu dosyalar kontrol kaynağıdır; resmi değerler şube günlük raporları ve SAP sürü envanteridir.',
        govde: (v) => [_sut(v), _oran(v), const _SatilmayanSut()],
      );

  Widget _aySecici(List<int> aylar) {
    final secili = _ay != null && aylar.contains(_ay) ? _ay! : aylar.last;
    return Secici<int>(
      secenekler: aylar.reversed.toList(),
      secili: secili,
      etiket: (a) => _ayAdlari[a - 1],
      degisti: (a) => setState(() => _ay = a),
    );
  }

  Widget _sut(OrtakKaynaklar v) {
    final l = haritalar(v.bolum('sutKontrol')['satirlar']);
    if (l.isEmpty) return _bos('Süt ortalaması sayfası bulunamadı.');
    final aylar = [
      for (var i = 1; i <= 12; i++)
        if (l.any((x) => i - 1 < (x['aylar'] as List).length && sayiAl((x['aylar'] as List)[i - 1]) != null)) i
    ];
    if (aylar.isEmpty) return _bos('Ay verisi yok.');
    final ay = _ay != null && aylar.contains(_ay) ? _ay! : aylar.last;
    final bloklar = <String, List<Map<String, dynamic>>>{};
    for (final x in l) {
      bloklar.putIfAbsent(metinAl(x['blok']), () => []).add(x);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _aySecici(aylar),
      const SizedBox(height: 8),
      for (final e in bloklar.entries)
        _Kart(baslik: e.key, cocuklar: [
          for (final x in e.value) _sutSatir(x, ay),
        ]),
    ]);
  }

  /// Ayın değeri; yılın diğer aylarının ortancasından %30'dan fazla saparsa "olası veri hatası" olarak işaretlenir.
  Widget _sutSatir(Map<String, dynamic> x, int ay) {
    final a = [for (final y in (x['aylar'] as List)) sayiAl(y)];
    final d = ay - 1 < a.length ? a[ay - 1] : null;
    final digerleri = [for (var i = 0; i < a.length; i++) if (i != ay - 1 && a[i] != null) a[i]!]..sort();
    final ortanca = digerleri.isEmpty ? null : digerleri[digerleri.length ~/ 2];
    final sapma = d != null && ortanca != null && ortanca != 0 && ((d - ortanca) / ortanca).abs() > 0.3;
    final yuzde = metinAl(x['gosterge']).toLowerCase().contains('oran');
    return _Satir(metinAl(x['gosterge']) + (sapma ? ' ⚠ olası veri hatası' : ''),
        d == null ? '—' : (yuzde ? '%${sayi(d, ondalik: 2)}' : sayi(d, ondalik: d.abs() < 100 ? 1 : 0)),
        renk: sapma ? Renk.amber : null);
  }

  Widget _oran(OrtakKaynaklar v) {
    final o = v.bolum('oranlar');
    final l = haritalar(o['satirlar']);
    if (l.isEmpty) return _bos('Oran tablosu bulunamadı.');
    double ort(String a) {
      final x = [for (final s in l) if (sayiAl(s[a]) != null) sayiAl(s[a])!];
      return x.isEmpty ? 0 : x.reduce((p, q) => p + q) / x.length;
    }
    return Column(children: [
      _Kart(baslik: '${metinAl(o['yil'])} yılı ortalaması', cocuklar: [
        _Satir('Doğum oranı', '%${sayi(ort('dogum'), ondalik: 2)}'),
        _Satir('0–12 ay ölüm oranı', '%${sayi(ort('olum012'), ondalik: 2)}'),
        _Satir('12 ay ve üzeri ölüm oranı', '%${sayi(ort('olum12'), ondalik: 2)}'),
      ]),
      for (final s in l.reversed)
        _Kart(
          baslik: _ayAdlari[(sayiAl(s['ay']) ?? 1).toInt() - 1],
          renk: (sayiAl(s['olum012']) ?? 0) > ort('olum012') * 1.5 ? Renk.amber : null,
          cocuklar: [
            _Satir('Doğum oranı', '%${sayi(sayiAl(s['dogum']), ondalik: 2)}'),
            _Satir('0–12 ay ölüm oranı', '%${sayi(sayiAl(s['olum012']), ondalik: 2)}'),
            _Satir('12 ay ve üzeri ölüm oranı', '%${sayi(sayiAl(s['olum12']), ondalik: 2)}'),
          ],
        ),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------------
// BÜTÇE VE HEDEF

class ButceEkran extends StatelessWidget {
  const ButceEkran({super.key});

  @override
  Widget build(BuildContext context) => _Iskelet(
        baslik: 'Bütçe ve Hedef',
        sekmeler: const ['Bütçe'],
        kaynak: 'Bütçe ve hedefler muhasebe / yönetim bütçe dosyasından okunur.',
        govde: (v) {
          final b = v.bolum('butce');
          if (b['kaynak'] == null) {
            return [
              const BilgiKutusu(
                  uyari: true,
                  yazi: '2026 ve 2027 bütçe dosyası henüz tanımlı değil. Ortak drive\'larda yalnızca 2024 masraf bütçesi bulundu. '
                      'Dosya temin edildiğinde Asistan › Kaynak Ayarları › "Bütçe dosyası" satırına bağlantısını ekleyin; '
                      'dosyanın biçimi incelenerek gerçekleşmelerle karşılaştırma bu ekrana eklenecektir.'),
            ];
          }
          return [
            _Kart(baslik: metinAl(b['kaynak']), alt: b['hata'] != null ? 'Okunamadı: ${b['hata']}' : null, cocuklar: [
              for (final s in haritalar(b['sayfalar'])) _Satir(metinAl(s['ad']), '${sayi(sayiAl(s['satir']))} satır'),
            ]),
            const BilgiKutusu(yazi: 'Bütçe dosyası bağlandı. Sayısal karşılaştırma dosyanın biçimi incelendikten sonra eklenecektir.'),
          ];
        },
      );
}

/// Su analizinde "Uygun Değil" sonucu olan en yeni raporlar (Bildirimler ve Yönetim Özeti uyarısı için).
List<String> suAnalizUyarilari() {
  final v = OrtakKaynaklar.yukle();
  if (v == null) return const [];
  final enYeni = <String, Map<String, dynamic>>{};
  for (final x in haritalar(v.bolum('analizler')['su'])) {
    final k = metinAl(x['isletme']);
    if (!enYeni.containsKey(k) || metinAl(x['tarih']).compareTo(metinAl(enYeni[k]!['tarih'])) > 0) enYeni[k] = x;
  }
  return [
    for (final x in enYeni.values)
      if ((sayiAl(x['uygunDegil']) ?? 0) > 0)
        '${x['isletme']}: ${x['tarih']} tarihli içme suyu analizinde ${sayi(sayiAl(x['uygunDegil']))} parametre uygun değil.'
  ];
}


/// Satılmayan süt kontrolü: sağılan − satılan = buzağıya verilen süt + antibiyotikli süt.
/// Şube raporlarının bütün ay sayfalarından; tutarlar çiftliğin o ayki süt satış fiyatıyla (muhasebe) değerlenir.
class _SatilmayanSut extends StatefulWidget {
  const _SatilmayanSut();

  @override
  State<_SatilmayanSut> createState() => _SatilmayanSutState();
}

class _SatilmayanSutState extends State<_SatilmayanSut> {
  String _ciftlik = 'Şekersüt';
  int? _sira;
  late final Future<CiftlikRaporu?> _rapor = CiftlikRaporu.yukle(tum: true).then<CiftlikRaporu?>((r) => r, onError: (_) => null);

  static String _ay(SutKullanimAy a) => '${_ayAdlari[a.ay - 1]} ${a.yil}';
  static String _l(double v) => '${sayi(v)} L';

  /// Antibiyotikli süt (şube raporu) ile Özemek'e faturalanan süt; normal satış fiyatına göre gelir kaybı (SAP satış raporu).
  List<Widget> _ozemek(String c, SutKullanimAy secili, List<SutKullanimAy> l) {
    final gg = (VeriDeposu.ben.tumVeri ?? VeriDeposu.ben.veri)?.mali.gelirGider;
    if (gg == null || gg.gelir.isEmpty) return const [];
    final oz = gg.ozemekAylari(), normal = gg.normalSutAylari();
    if (!oz.keys.any((k) => k.$1 == c)) {
      final ab = l.fold(0.0, (t, a) => t + a.antibiyotik);
      return [
        _Kart(baslik: 'Antibiyotikli süt satışı', cocuklar: [
          Text(
              'SAP satış raporunda $c için Özemek\'e süt satışı yok. Antibiyotikli süt (kayıtlı ${sayi(ab)} L) satılmıyor; '
              'nereye verildiği şubeden teyit edilmeli.',
              style: const TextStyle(color: Renk.amber, fontSize: 13)),
        ]),
      ];
    }
    double? nf(int y, int a) {
      final n = normal[(c, y, a)];
      return n == null || n.$2 <= 0 ? null : n.$1 / n.$2;
    }
    final o = oz[(c, secili.yil, secili.ay)];
    final yil = [for (final a in l) if (a.yil == secili.yil && a.sira <= secili.sira) a];
    var abT = 0.0, ozL = 0.0, ozNet = 0.0, normalDeger = 0.0;
    var fiyatsiz = false, bekleyen = 0;
    for (final a in yil) {
      abT += a.antibiyotik;
      final x = oz[(c, a.yil, a.ay)];
      if (x == null) continue;
      ozL += x.$1;
      ozNet += x.$2;
      final f = nf(a.yil, a.ay);
      if (f == null) {
        fiyatsiz = true;
      } else {
        normalDeger += x.$1 * f;
        if (x.$1 > 0 && x.$2 / x.$1 > f * 0.75) bekleyen++;
      }
    }
    final f = nf(secili.yil, secili.ay);
    final dekontBekliyor = o != null && f != null && o.$1 > 0 && o.$2 / o.$1 > f * 0.75;
    return [
      _Kart(
        baslik: 'Özemek\'e satılan antibiyotikli süt – ${_ay(secili)}',
        alt: 'SAP satış raporu; alacak dekontu fiyatın yarısını geri verir',
        cocuklar: o == null
            ? [const Text('Bu ay için Özemek faturası yok (ay kapanmamış olabilir).', style: TextStyle(color: Renk.soluk))]
            : [
                _Satir('Antibiyotikli süt (şube raporu)', _l(secili.antibiyotik)),
                _Satir('Özemek\'e faturalanan', _l(o.$1)),
                _Satir('Fark', _l(secili.antibiyotik - o.$1),
                    renk: (secili.antibiyotik - o.$1).abs() > secili.antibiyotik * 0.05 ? Renk.amber : null),
                _Satir('Özemek net geliri', tl(o.$2)),
                _Satir('Özemek net fiyatı', o.$1 == 0 ? '—' : '${sayi(o.$2 / o.$1, ondalik: 2)} ₺/L',
                    renk: dekontBekliyor ? Renk.amber : null),
                _Satir('Normal süt satış fiyatı', f == null ? '—' : '${sayi(f, ondalik: 2)} ₺/L'),
                if (f != null && !dekontBekliyor)
                  _Satir('Normal fiyattan farkı (gelir kaybı)', tl(o.$1 * f - o.$2), renk: Renk.kirmizi, kalin: true),
                if (dekontBekliyor)
                  const Text('Bu ayın alacak dekontu (fiyatın yarısı) henüz kesilmemiş görünüyor; net tutar kesinleşmedi.',
                      style: TextStyle(color: Renk.amber, fontSize: 12.5)),
              ],
      ),
      _Kart(
        baslik: '${secili.yil} Özemek toplamı (Ocak–${_ayAdlari[secili.ay - 1]})',
        cocuklar: [
          _Satir('Antibiyotikli süt (şube raporu)', _l(abT)),
          _Satir('Özemek\'e faturalanan', '${_l(ozL)} · fark ${_l(abT - ozL)}'),
          _Satir('Özemek net geliri', '${tl(ozNet)}${ozL > 0 ? ' · ${sayi(ozNet / ozL, ondalik: 2)} ₺/L' : ''}'),
          if (!fiyatsiz) ...[
            _Satir('Normal fiyattan satılsaydı', tl(normalDeger)),
            _Satir('Gelir kaybı', tl(normalDeger - ozNet), renk: Renk.kirmizi, kalin: true),
          ],
          if (bekleyen > 0)
            Text('$bekleyen ayın alacak dekontu henüz kesilmemiş; gelir kaybı kesinleşince artar.',
                style: const TextStyle(color: Renk.amber, fontSize: 12.5)),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CiftlikRaporu?>(
        future: _rapor,
        builder: (context, snap) {
          final tum = VeriDeposu.ben.tumVeri?.sutKullanim ?? VeriDeposu.ben.veri?.sutKullanim ?? const <SutKullanimAy>[];
          if (tum.isEmpty) {
            return _bos('Şube raporlarından aylık süt verisi henüz alınmadı; sunucu bir sonraki eşitlemede okur.');
          }
          final birim = snap.data?.birim ?? const <BirimAy>[];
          final ciftlikler = [for (final c in const ['Şekersüt', 'Pan-Gev']) if (tum.any((a) => a.ciftlik == c)) c];
          final c = ciftlikler.contains(_ciftlik) ? _ciftlik : ciftlikler.first;
          final l = [for (final a in tum) if (a.ciftlik == c) a];
          final secili = l.firstWhere((a) => a.sira == _sira, orElse: () => l.last);
          final fiyat = sutFiyati(birim, c, secili.yil, secili.ay);
          double? deger(double litre) => fiyat == null ? null : litre * fiyat.$1;
          // Karşılaştırma: seçili aydan önceki 12 ay ortalaması ve geçen yılın aynı ayı.
          final onceki = [for (final a in l) if (a.sira < secili.sira && a.sira >= secili.sira - 12) a];
          double ort(double Function(SutKullanimAy) f) => onceki.isEmpty ? 0 : onceki.fold(0.0, (t, a) => t + f(a)) / onceki.length;
          final abOrt = ort((a) => a.antibiyotik), bzOrt = ort((a) => a.buzagiSut);
          final gecenYil = l.where((a) => a.sira == secili.sira - 12).firstOrNull;
          final abYuksek = onceki.length >= 3 && abOrt > 0 && secili.antibiyotik > abOrt * 1.5;
          final yilAylar = [for (final a in l) if (a.yil == secili.yil && a.sira <= secili.sira) a];
          double yilT(double Function(SutKullanimAy) f) => yilAylar.fold(0.0, (t, a) => t + f(a));
          double? yilDeger(double Function(SutKullanimAy) f) {
            var t = 0.0;
            for (final a in yilAylar) {
              final p = sutFiyati(birim, c, a.yil, a.ay);
              if (p == null) return null;
              t += f(a) * p.$1;
            }
            return t;
          }

          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (ciftlikler.length > 1)
              Wrap(spacing: 8, children: [
                for (final x in ciftlikler)
                  ChoiceChip(label: Text(x), selected: x == c, onSelected: (_) => setState(() => _ciftlik = x)),
              ]),
            const SizedBox(height: 6),
            Secici<int>(
              secenekler: [for (final a in l.reversed) a.sira],
              secili: secili.sira,
              etiket: (s) => _ay(l.firstWhere((a) => a.sira == s)),
              degisti: (s) => setState(() => _sira = s),
            ),
            const SizedBox(height: 8),
            _Kart(
              baslik: '${_ay(secili)} – $c',
              alt: '${secili.gun} günlük şube raporu',
              renk: secili.tutarli ? null : Renk.amber,
              cocuklar: [
                _Satir('Sağılan süt', _l(secili.sagilan)),
                _Satir('Satılan süt', _l(secili.satilan)),
                _Satir('Satılmayan süt', '${_l(secili.satilmayan)} · %${sayi(secili.satilmayan / secili.sagilan * 100, ondalik: 1)}',
                    kalin: true),
                _Satir('Buzağıya verilen süt',
                    '${_l(secili.buzagiSut)}${secili.buzagiBasinaGunluk == null ? '' : ' · buzağı başına ${sayi(secili.buzagiBasinaGunluk!, ondalik: 1)} L/gün'}'),
                _Satir('Antibiyotikli süt', '${_l(secili.antibiyotik)} · %${sayi(secili.antibiyotikOrani, ondalik: 1)}',
                    renk: abYuksek ? Renk.kirmizi : null),
                if (secili.mama > 0) _Satir('Buzağıya verilen mama (sütten ayrı)', _l(secili.mama)),
                _Satir('Kontrol (satılmayan − buzağı − antibiyotikli)',
                    secili.tutarli ? 'Tutarlı' : '${_l(secili.fark)} açıklanamayan',
                    renk: secili.tutarli ? Renk.yesil : Renk.amber),
              ],
            ),
            _Kart(
              baslik: 'Değer (süt satış fiyatıyla)',
              alt: fiyat == null
                  ? 'Bu çiftlik için muhasebe süt satış fiyatı bulunamadı.'
                  : 'Süt satış fiyatı ${sayi(fiyat.$1, ondalik: 2)} ₺/L'
                      '${fiyat.$2 == secili.yil && fiyat.$3 == secili.ay ? '' : ' (${_ayAdlari[fiyat.$3 - 1]} ${fiyat.$2}; bu ayın fiyatı henüz yok)'}',
              cocuklar: [
                _Satir('Buzağıya verilen süt', tl(deger(secili.buzagiSut))),
                _Satir('Antibiyotikli süt', tl(deger(secili.antibiyotik)), renk: abYuksek ? Renk.kirmizi : null),
                _Satir('Satılmayan süt toplamı', tl(deger(secili.satilmayan)), kalin: true),
              ],
            ),
            ..._ozemek(c, secili, l),
            _Kart(
              baslik: 'Karşılaştırma',
              alt: onceki.isEmpty ? 'Önceki ay verisi yok.' : 'Önceki ${onceki.length} ayın ortalaması ve geçen yılın aynı ayı',
              cocuklar: [
                if (onceki.isNotEmpty) ...[
                  _Satir('Antibiyotikli süt: bu ay / ortalama',
                      '${_l(secili.antibiyotik)} / ${_l(abOrt)}${abOrt > 0 ? ' (${secili.antibiyotik >= abOrt ? '+' : ''}%${sayi((secili.antibiyotik / abOrt - 1) * 100)})' : ''}',
                      renk: abYuksek ? Renk.kirmizi : null),
                  _Satir('Buzağıya verilen süt: bu ay / ortalama', '${_l(secili.buzagiSut)} / ${_l(bzOrt)}'),
                ],
                if (gecenYil != null) ...[
                  _Satir('Geçen yıl ${_ay(gecenYil)}: antibiyotikli', '${_l(gecenYil.antibiyotik)} · %${sayi(gecenYil.antibiyotikOrani, ondalik: 1)}'),
                  _Satir('Geçen yıl ${_ay(gecenYil)}: buzağıya verilen', _l(gecenYil.buzagiSut)),
                ],
                if (abYuksek)
                  const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text('Antibiyotikli süt ortalamanın 1,5 katını aşıyor; mastit ve tedavi kayıtlarıyla kontrol edilmeli.',
                          style: TextStyle(color: Renk.kirmizi, fontSize: 12.5))),
              ],
            ),
            _Kart(
              baslik: '${secili.yil} toplamı (Ocak–${_ayAdlari[secili.ay - 1]})',
              cocuklar: [
                _Satir('Buzağıya verilen süt', '${_l(yilT((a) => a.buzagiSut))} · ${tl(yilDeger((a) => a.buzagiSut))}'),
                _Satir('Antibiyotikli süt', '${_l(yilT((a) => a.antibiyotik))} · ${tl(yilDeger((a) => a.antibiyotik))}'),
                _Satir('Satılmayan süt', '${_l(yilT((a) => a.satilmayan))} · ${tl(yilDeger((a) => a.satilmayan))}', kalin: true),
                _Satir('Tutarsız ay', '${yilAylar.where((a) => !a.tutarli).length}'),
              ],
            ),
            const Text(
                'Kaynak: Fethiye ve Erentepe şube günlük raporları (bütün ay sayfaları). Satılmayan süt = sağılan − satılan; '
                'buzağıya verilen süt ile antibiyotikli sütün toplamına eşit olmalıdır. Fiyat: muhasebe Çiftlik Raporları, '
                'süt satış tutarı ÷ satış miktarı. Fethiye\'de buzağılara verilen mama sağılan sütten ayrıdır.',
                style: TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
          ]);
        },
      );
}
