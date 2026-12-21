import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../veri/detay.dart';
import '../veri/faaliyet_ozet.dart';
import '../veri/model.dart';
import '../veri/tablolar.dart';
import '../veri/urun_takip.dart';
import '../ekranlar/veri_kalitesi.dart' show VeriKalitesi;
import '../veri/ciftlik_rapor.dart' show raporAylari;
import '../veri/mali_ozet.dart';
import '../veri/havuz.dart';
import '../veri/karne_sapma.dart';
import '../veri/urun_karlilik.dart';

const _ana = PdfColor.fromInt(0xFF1F7A4D);
const _anaKoyu = PdfColor.fromInt(0xFF14593A);
const _anaAcik = PdfColor.fromInt(0xFFE3F2EA);
const _cizgi = PdfColor.fromInt(0xFFD5DEE3);
const _soluk = PdfColor.fromInt(0xFF64748B);
const _yazi = PdfColor.fromInt(0xFF1E293B);
const _vurgu = PdfColor.fromInt(0xFFF1F5F4);

pw.ThemeData? _tema;

Future<pw.ThemeData> _temaYukle() async {
  if (_tema != null) return _tema!;
  final normal = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
  final kalin =
      pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
  _tema = pw.ThemeData.withFont(base: normal, bold: kalin);
  return _tema!;
}

/// Hayvancılık raporu dosya adı: Gunluk_Rapor_05.11.2026.pdf / Haftalik_Rapor_45_Hafta_2026.pdf
/// (Drive'daki mevcut haftalık/aylık dosyalar aynı adla güncellenmeye devam eder; tarım raporu "Tarim_" ön ekiyle ayrıdır.)
String gunlukDosyaAdi(DateTime gun) => 'Gunluk_Rapor_${tarihKisa(gun)}.pdf';

String haftalikDosyaAdi(DateTime pazartesi) => _haftaAdi(pazartesi);

String _haftaAdi(DateTime pazartesi) =>
    'Haftalik_Rapor_${isoHafta(pazartesi)}_Hafta_${pazartesi.add(const Duration(days: 3)).year}.pdf';

// ---------------------------------------------------------------------------

Future<Uint8List> gunlukRaporPdf(
    RaporVerisi v, DateTime gun, RaporAyari a) async {
  final tema = await _temaYukle();
  final g = gunlukGostergeler(v, gun);
  final oz = canliHayvanOzeti(v, gun, gun);
  final bugun = v.gunlukBul(gun);
  final onceki = v.oncekiGunluk(gun);

  final doc = pw.Document(
      title: '${a.baslik} — ${tarihKisa(gun)}', author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Hayvancılık · Günlük Rapor', tarihUzun(gun)),
      ..._hitap(a, '${tarihKisa(gun)} tarihli hayvancılık verileri aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Özet Göstergeler'),
      _gostergeler(g,
          haftalik: false,
          ko: kayipOzeti(v, gun, gun),
          eskOlen: kayipOzeti(v, gun, gun, eskDahil: true)?.toplam),
      _bolum('Canlı Hayvan — İşletme Bazlı'),
      if (oz.ozetGunu == null)
        _not('Bu gün için işletme özeti bulunmuyor.')
      else
        _tablo(isletmeBasliklari, isletmeSatirlari(oz),
            genislik: _isletmeGenislik, vurguSon: true, kucuk: true),
      ..._hareketler(v, gun, gun),
      _bolum('Süt Sığırı — Fethiye / Erentepe'),
      if (bugun == null)
        _not('Bu gün için Fethiye / Erentepe günlük verisi bulunmuyor.')
      else ...[
        _tablo(
            suruBasliklari(onceki == null ? 'Önceki' : gunAy(onceki.tarih),
                gunAy(gun)),
            suruSatirlari(onceki, bugun),
            genislik: _suruGenislik),
        if (onceki != null)
          _not('Karşılaştırma önceki veri günü (${tarihKisa(onceki.tarih)}) ile yapılmıştır.'),
      ],
      _dipnot(),
      ..._imza(a),
    ],
  ));
  return doc.save();
}

Future<Uint8List> haftalikRaporPdf(
    RaporVerisi v, DateTime pazartesi, RaporAyari a) async {
  final tema = await _temaYukle();
  final son = pazartesi.add(const Duration(days: 6));
  final g = haftalikGostergeler(v, pazartesi);
  final oz = canliHayvanOzeti(v, pazartesi, son);
  final gunler = v.gunlukDonem(pazartesi, son);

  final doc = pw.Document(
      title: '${a.baslik} — ${isoHafta(pazartesi)}. Hafta',
      author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Hayvancılık · Haftalık Rapor',
          '${isoHafta(pazartesi)}. Hafta  ·  ${tarihKisa(pazartesi)} – ${tarihKisa(son)}'),
      ..._hitap(a,
          '${isoHafta(pazartesi)}. hafta (${tarihKisa(pazartesi)} – ${tarihKisa(son)}) hayvancılık verileri aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Özet Göstergeler'),
      _gostergeler(g,
          haftalik: true,
          ko: kayipOzeti(v, pazartesi, son),
          eskOlen: kayipOzeti(v, pazartesi, son, eskDahil: true)?.toplam),
      if (gunler.isNotEmpty)
        _not('Süt verisi: ${tarihKisa(gunler.first.tarih)} – ${tarihKisa(gunler.last.tarih)} (${gunler.length} gün). '
            'Toplam hayvan ve sağılan: haftanın son veri günü.'),
      _bolum('Günlük Süt Üretimi'),
      if (gunler.isEmpty)
        _not('Bu hafta için günlük süt verisi bulunmuyor.')
      else
        _tablo(gunlukSutBasliklari, gunlukSutSatirlari(gunler),
            genislik: const {0: pw.FlexColumnWidth(1.6)}, vurguSon: true),
      _bolum('Canlı Hayvan — İşletme Bazlı'),
      if (oz.ozetGunu == null)
        _not('Bu hafta için işletme özeti bulunmuyor.')
      else ...[
        _tablo(isletmeBasliklari, isletmeSatirlari(oz),
            genislik: _isletmeGenislik, vurguSon: true, kucuk: true),
        _not('Personel, hayvan, sağılan: ${tarihKisa(oz.ozetGunu!)}; süt ve olaylar: hafta toplamı.'),
      ],
      ..._hareketler(v, pazartesi, son),
      _bolum('Sürü Değişimi — Fethiye / Erentepe'),
      if (gunler.isEmpty)
        _not('Bu hafta için günlük veri bulunmuyor.')
      else
        _tablo(
            suruBasliklari(gunAy(gunler.first.tarih), gunAy(gunler.last.tarih)),
            suruSatirlari(gunler.first, gunler.last),
            genislik: _suruGenislik),
      if (v.besi.isNotEmpty) ...[
        _bolum('Besi Planı ve Kesim'),
        _tablo(besiBasliklari, besiSatirlari(v.besi), vurguSon: true),
      ],
      _dipnot(),
      ..._imza(a),
    ],
  ));
  return doc.save();
}

/// Dosya adı: Aylik_Rapor_2026_12.pdf
String aylikRaporDosyaAdi(DateTime ay) => _ayAdi(ay);

String _ayAdi(DateTime ay) => 'Aylik_Rapor_${ay.year}_${ay.month.toString().padLeft(2, '0')}.pdf';

/// Ayın etiketi: "Aralık 2026".
String ayEtiketi(DateTime ay) => '${raporAylari[ay.month - 1]} ${ay.year}';

/// Aylık faaliyet raporu: günlük ve haftalık raporun ay kapsamlı hâli.
/// Devam eden ayda son veri gününe kadar olan kayıtları kapsar.
Future<Uint8List> aylikRaporPdf(RaporVerisi v, DateTime ay, RaporAyari a) async {
  final tema = await _temaYukle();
  final bas = DateTime(ay.year, ay.month, 1);
  final son = DateTime(ay.year, ay.month + 1, 0);
  final etiket = ayEtiketi(ay);
  final g = donemGostergeler(v, bas, son);
  final oz = canliHayvanOzeti(v, bas, son);
  final gunler = v.gunlukDonem(bas, son);

  // Haftalara göre süt dağılımı (ay içindeki günlerle sınırlı).
  final haftaSatirlari = <List<String>>[];
  for (var h = haftaBasi(bas); !h.isAfter(son); h = h.add(const Duration(days: 7))) {
    final hb = h.isBefore(bas) ? bas : h;
    final hs0 = h.add(const Duration(days: 6));
    final hs = hs0.isAfter(son) ? son : hs0;
    final gl = v.gunlukDonem(hb, hs);
    if (gl.isEmpty) continue;
    final sut = gl.fold<double>(0, (t, x) => t + x.sut);
    final sat = gl.fold<double>(0, (t, x) => t + x.satilan);
    final sag = gl.fold<double>(0, (t, x) => t + x.sagmal);
    haftaSatirlari.add([
      '${isoHafta(h)}. Hafta (${gunAy(hb)} – ${gunAy(hs)})',
      sayi(gl.length.toDouble()),
      sayi(sut),
      sayi(sat),
      sayi(sut - sat),
      sag > 0 ? sayi(sut / sag, ondalik: 1) : '—',
    ]);
  }
  if (gunler.isNotEmpty) {
    final sut = gunler.fold<double>(0, (t, x) => t + x.sut);
    final sat = gunler.fold<double>(0, (t, x) => t + x.satilan);
    final sag = gunler.fold<double>(0, (t, x) => t + x.sagmal);
    haftaSatirlari.add([
      'AY TOPLAMI',
      sayi(gunler.length.toDouble()),
      sayi(sut),
      sayi(sat),
      sayi(sut - sat),
      sag > 0 ? sayi(sut / sag, ondalik: 1) : '—',
    ]);
  }

  final devam = gunler.isNotEmpty && gunler.last.tarih.isBefore(son);
  final kapsam = gunler.isEmpty
      ? null
      : '${tarihKisa(gunler.first.tarih)} – ${tarihKisa(gunler.last.tarih)} (${gunler.length} gün)';

  final doc = pw.Document(title: '${a.baslik} — Hayvancılık Aylık Rapor $etiket', author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Hayvancılık · Aylık Rapor', devam ? '$etiket  ·  ay devam ediyor' : etiket),
      ..._hitap(a,
          '$etiket ayı${devam ? ' (${tarihKisa(gunler.last.tarih)} itibarıyla)' : ''} hayvancılık verileri aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Özet Göstergeler'),
      _gostergeler(g,
          haftalik: true,
          aylik: true,
          ko: kayipOzeti(v, bas, son),
          eskOlen: kayipOzeti(v, bas, son, eskDahil: true)?.toplam),
      if (kapsam != null)
        _not('Süt verisi: $kapsam. Toplam hayvan ve sağılan: ayın son veri günü.'
            '${devam ? ' Ay henüz kapanmadığı için değerler kısmidir.' : ''}'),
      _bolum('Haftalara Göre Süt Üretimi'),
      if (haftaSatirlari.isEmpty)
        _not('Bu ay için günlük süt verisi bulunmuyor.')
      else ...[
        _tablo(const ['Hafta', 'Gün', 'Süt (kg)', 'Satılan (kg)', 'Satılamayan (kg)', 'Ort. Verim'],
            haftaSatirlari,
            genislik: const {0: pw.FlexColumnWidth(2.6)}, vurguSon: true),
        _not('Satılamayan = sağılan süt − satılan süt (Fethiye + Erentepe).'),
      ],
      _bolum('Canlı Hayvan — İşletme Bazlı'),
      if (oz.ozetGunu == null)
        _not('Bu ay için işletme özeti bulunmuyor.')
      else ...[
        _tablo(isletmeBasliklari, isletmeSatirlari(oz),
            genislik: _isletmeGenislik, vurguSon: true, kucuk: true),
        _not('Personel, hayvan, sağılan: ${tarihKisa(oz.ozetGunu!)}; süt ve olaylar: ay toplamı.'),
      ],
      ..._hareketler(v, bas, son, donem: 'ay toplamı'),
      _bolum('Sürü Değişimi — Fethiye / Erentepe'),
      if (gunler.isEmpty)
        _not('Bu ay için günlük veri bulunmuyor.')
      else
        _tablo(
            suruBasliklari(gunAy(gunler.first.tarih), gunAy(gunler.last.tarih)),
            suruSatirlari(gunler.first, gunler.last),
            genislik: _suruGenislik),
      if (v.besi.isNotEmpty) ...[
        _bolum('Besi Planı ve Kesim'),
        _tablo(besiBasliklari, besiSatirlari(v.besi), vurguSon: true),
      ],
      _bolum('Günlük Süt Üretimi'),
      if (gunler.isEmpty)
        _not('Bu ay için günlük süt verisi bulunmuyor.')
      else
        _tablo(gunlukSutBasliklari, gunlukSutSatirlari(gunler),
            genislik: const {0: pw.FlexColumnWidth(1.6)}, vurguSon: true, kucuk: true),
      _dipnot(),
      ..._imza(a),
    ],
  ));
  return doc.save();
}

String yillikRaporDosyaAdi(int yil) => 'Hayvancilik_Yillik_Rapor_$yil.pdf';

/// Hayvancılık yıllık raporu: yıl özeti, aylara göre süt üretimi, işletme bazlı canlı hayvan, sürü hareketleri.
/// Devam eden yılda son veri gününe kadar olan kayıtları kapsar.
Future<Uint8List> yillikRaporPdf(RaporVerisi v, int yil, RaporAyari a) async {
  final tema = await _temaYukle();
  final bas = DateTime(yil), son = DateTime(yil, 12, 31);
  final g = donemGostergeler(v, bas, son);
  final oz = canliHayvanOzeti(v, bas, son);
  final gunler = v.gunlukDonem(bas, son);
  List<String> satir(String ad, List<GunlukSatir> gl) {
    final sut = gl.fold<double>(0, (t, x) => t + x.sut);
    final sat = gl.fold<double>(0, (t, x) => t + x.satilan);
    final sag = gl.fold<double>(0, (t, x) => t + x.sagmal);
    return [ad, sayi(gl.length.toDouble()), sayi(sut), sayi(sat), sayi(sut - sat), sag > 0 ? sayi(sut / sag, ondalik: 1) : '—'];
  }

  final aySatirlari = [
    for (var m = 1; m <= 12; m++)
      if (v.gunlukDonem(DateTime(yil, m), DateTime(yil, m + 1, 0)).isNotEmpty)
        satir(raporAylari[m - 1], v.gunlukDonem(DateTime(yil, m), DateTime(yil, m + 1, 0))),
    if (gunler.isNotEmpty) satir('YIL TOPLAMI', gunler),
  ];
  final devam = gunler.isNotEmpty && gunler.last.tarih.isBefore(son);
  final etiket = '$yil yılı';
  final doc = pw.Document(title: '${a.baslik} — Hayvancılık Yıllık Rapor $yil', author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Hayvancılık · Yıllık Rapor', devam ? '$etiket  ·  yıl devam ediyor' : etiket),
      ..._hitap(a,
          '$etiket${devam ? ' (${tarihKisa(gunler.last.tarih)} itibarıyla)' : ''} hayvancılık verileri aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Özet Göstergeler'),
      _gostergeler(g,
          haftalik: true, aylik: true, ko: kayipOzeti(v, bas, son), eskOlen: kayipOzeti(v, bas, son, eskDahil: true)?.toplam),
      if (gunler.isNotEmpty)
        _not('Süt verisi: ${tarihKisa(gunler.first.tarih)} – ${tarihKisa(gunler.last.tarih)} (${gunler.length} gün). '
            'Toplam hayvan ve sağılan: yılın son veri günü.${devam ? ' Yıl henüz kapanmadığı için değerler kısmidir.' : ''}'),
      _bolum('Aylara Göre Süt Üretimi'),
      if (aySatirlari.isEmpty)
        _not('Bu yıl için günlük süt verisi bulunmuyor.')
      else ...[
        _tablo(const ['Ay', 'Gün', 'Süt (kg)', 'Satılan (kg)', 'Satılamayan (kg)', 'Ort. Verim'], aySatirlari,
            genislik: const {0: pw.FlexColumnWidth(2.0)}, vurguSon: true),
        _not('Satılamayan = sağılan süt − satılan süt (Fethiye + Erentepe).'),
      ],
      _bolum('Canlı Hayvan — İşletme Bazlı'),
      if (oz.ozetGunu == null)
        _not('Bu yıl için işletme özeti bulunmuyor.')
      else ...[
        _tablo(isletmeBasliklari, isletmeSatirlari(oz), genislik: _isletmeGenislik, vurguSon: true, kucuk: true),
        _not('Personel, hayvan, sağılan: ${tarihKisa(oz.ozetGunu!)}; süt ve olaylar: yıl toplamı.'),
      ],
      ..._hareketler(v, bas, son, donem: 'yıl toplamı'),
      _bolum('Sürü Değişimi — Fethiye / Erentepe'),
      if (gunler.isEmpty)
        _not('Bu yıl için günlük veri bulunmuyor.')
      else
        _tablo(suruBasliklari(gunAy(gunler.first.tarih), gunAy(gunler.last.tarih)), suruSatirlari(gunler.first, gunler.last),
            genislik: _suruGenislik),
      if (v.besi.isNotEmpty) ...[
        _bolum('Besi Planı ve Kesim'),
        _tablo(besiBasliklari, besiSatirlari(v.besi), vurguSon: true),
      ],
      _dipnot(),
      ..._imza(a),
    ],
  ));
  return doc.save();
}

// ---------------------------------------------------------------------------
// TARIM RAPORU: tarımsal faaliyetler, ekim alanları, hasat/verim, tarla haritası ve parsel listesi.
// Kişisel veri içermez.
// ---------------------------------------------------------------------------

enum RaporTuru { gunluk, haftalik, aylik, yillik }

/// Tarım raporuna eklenen sezon haritaları (uygulamadaki harita çiziminden).
class TarlaHaritaEki {
  const TarlaHaritaEki({required this.sezon, required this.kaynak, required this.ciftlikler});
  final String sezon, kaynak;
  final List<HaritaCiftlik> ciftlikler;
}

class HaritaCiftlik {
  const HaritaCiftlik({required this.ad, required this.png, required this.urunAlanlari});
  final String ad;
  final Uint8List? png;

  /// (ürün, ekim alanı da, ARGB renk) — büyükten küçüğe.
  final List<(String, double, int)> urunAlanlari;
}

/// Tarım raporu dosya adı: Tarim_Gunluk_Rapor_05.11.2026.pdf / Tarim_Haftalik_Rapor_45_Hafta_2026.pdf / Tarim_Aylik_Rapor_2026_11.pdf
String tarimDosyaAdi(RaporTuru tur, DateTime t) => switch (tur) {
      RaporTuru.gunluk => 'Tarim_Gunluk_Rapor_${tarihKisa(t)}.pdf',
      RaporTuru.haftalik => 'Tarim_${_haftaAdi(t)}',
      RaporTuru.aylik => 'Tarim_${_ayAdi(t)}',
      RaporTuru.yillik => 'Tarim_Yillik_Rapor_${t.year}.pdf',
    };

/// [t]: gün, haftanın pazartesisi ya da ayın ilk günü.
Future<Uint8List> tarimRaporPdf(RaporVerisi v, RaporTuru tur, DateTime t, RaporAyari a, {TarlaHaritaEki? harita}) async {
  final tema = await _temaYukle();
  final bas = switch (tur) { RaporTuru.aylik => DateTime(t.year, t.month, 1), RaporTuru.yillik => DateTime(t.year), _ => t };
  final son = switch (tur) {
    RaporTuru.gunluk => t,
    RaporTuru.haftalik => t.add(const Duration(days: 6)),
    RaporTuru.aylik => DateTime(t.year, t.month + 1, 0),
    RaporTuru.yillik => DateTime(t.year, 12, 31),
  };
  final (turAdi, donem, cumle, bos) = switch (tur) {
    RaporTuru.gunluk => ('Günlük Rapor', tarihUzun(t), '${tarihKisa(t)} tarihli', 'Bu gün için tarım kaydı bulunmuyor.'),
    RaporTuru.haftalik => (
        'Haftalık Rapor',
        '${isoHafta(t)}. Hafta  ·  ${tarihKisa(bas)} – ${tarihKisa(son)}',
        '${isoHafta(t)}. hafta (${tarihKisa(bas)} – ${tarihKisa(son)})',
        'Bu hafta için raporlanacak tarımsal faaliyet bulunmuyor.'
      ),
    RaporTuru.aylik => ('Aylık Rapor', ayEtiketi(t), '${ayEtiketi(t)} ayı', 'Bu ay için raporlanacak tarımsal faaliyet bulunmuyor.'),
    RaporTuru.yillik => ('Yıllık Rapor', '${t.year} yılı', '${t.year} yılı', 'Bu yıl için raporlanacak tarımsal faaliyet bulunmuyor.'),
  };
  final kayitlar = [for (final f in v.tarimDonem(bas, son)) if (!f.kontrolBekliyor) f];
  // Eylül–Aralık: yıl kapanmadığı için iki sezon birlikte raporlanır. Mevcut yıl dosyası (ör. 2026) süren sezonun
  // faaliyetleri, ekim alanları ve hasadını; yeni yıl dosyası (ör. 2027) yeni sezonun ekimini ve planlamasını taşır.
  final buYil = son.year;
  final ikiSezon = son.month >= 9;
  final yeniYil = buYil + 1;
  final yeniKayit = ikiSezon ? [for (final f in kayitlar) if (f.dosyaYili == yeniYil) f] : const <TarimKaydi>[];
  final eskiKayit = [for (final f in kayitlar) if (!yeniKayit.contains(f)) f];
  List<FaaliyetOzeti> ozetle(List<TarimKaydi> l) => tur == RaporTuru.gunluk
      ? faaliyetOzeti(l)
      : yoneticiOzeti(l, teslimatlar: identical(l, eskiKayit) ? donemTeslimatlari(v.urunTeslimat, bas, son) : const <DonemTeslimati>[]);
  final ozet = ozetle(eskiKayit);
  final yeniOzet = ozetle(yeniKayit);
  final kayitli = {for (final f in eskiKayit) f.ciftlik};
  final digerSonlar = tur != RaporTuru.gunluk
      ? const <TarimKaydi>[]
      : [for (final s in v.sonFaaliyetler(t)) if (!kayitli.contains(s.ciftlik) && s.dosyaYili == null) s];
  final planYili = ikiSezon ? yeniYil : buYil;
  final plan = [for (final p in v.ekimPlani) if (p.yil == '$planYili') p];
  final faaliyetBasligi = switch (tur) {
    RaporTuru.gunluk => 'Faaliyet',
    RaporTuru.haftalik => 'Haftalık Özet',
    RaporTuru.aylik => 'Aylık Özet',
    RaporTuru.yillik => 'Yıllık Özet',
  };

  pw.Widget faaliyetTablosu(List<FaaliyetOzeti> l) => _tablo(['Çiftlik', faaliyetBasligi], [
        for (final o in l) [o.ciftlik, _maddeler(o.maddeler)]
      ], genislik: const {0: pw.FlexColumnWidth(1.1), 1: pw.FlexColumnWidth(6.3)}, metin: const {0, 1});

  pw.Widget sezonBasligi(String s) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 14),
        padding: const pw.EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: const pw.BoxDecoration(color: _anaAcik, borderRadius: pw.BorderRadius.all(pw.Radius.circular(4))),
        child: pw.Text(s, style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, color: _anaKoyu)),
      );

  String da(double? x) => x == null ? '—' : sayi(x);
  final planSatirlari = <List<String>>[
    for (final p in plan) [p.ciftlik, p.urun, da(p.plan), da(p.ekilen), da(p.ekilecek)],
    if (plan.isNotEmpty)
      [
        'TOPLAM',
        '',
        sayi(plan.fold<double>(0, (t, p) => t + p.plan)),
        plan.any((p) => p.ekilen != null) ? sayi(plan.fold<double>(0, (t, p) => t + (p.ekilen ?? 0))) : '—',
        plan.any((p) => p.ekilecek != null) ? sayi(plan.fold<double>(0, (t, p) => t + (p.ekilecek ?? 0))) : '—',
      ],
  ];
  final planBolumu = <pw.Widget>[
    _bolum('Ekim Durumu ve Planı — $planYili (dekar)'),
    if (plan.isEmpty)
      _not('$planYili ekim planı bulunmuyor.')
    else ...[
      _tablo(const ['Çiftlik', 'Ürün', 'Plan', 'Ekilen', 'Ekilecek'], planSatirlari,
          genislik: const {0: pw.FlexColumnWidth(1.3), 1: pw.FlexColumnWidth(1.8)}, metin: const {0, 1}, vurguSon: true),
      _not('Kaynak: $planYili yıl dosyası › ÖZET $planYili (plan, ekilen ve ekilecek dekar).'),
    ],
  ];

  final doc = pw.Document(title: '${a.baslik} — Tarım $turAdi $donem', author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Tarım · $turAdi', donem),
      ..._hitap(a, ikiSezon
          ? '$cumle tarımsal faaliyetler; süren ${buYil - 1}-$buYil sezonu ile yeni $buYil-$yeniYil sezonunun ekim ve planlama durumu aşağıda bilgilerinize sunulmuştur.'
          : '$cumle tarımsal faaliyetler ve tarla durumu aşağıda bilgilerinize sunulmuştur.'),
      if (ikiSezon) sezonBasligi('$buYil Yılı · ${buYil - 1}-$buYil Sezonu — Süren Faaliyetler, Ekim Alanları ve Hasat'),
      _bolum('Tarımsal Faaliyetler'),
      if (ozet.isEmpty) _not(bos) else faaliyetTablosu(ozet),
      if (digerSonlar.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        pw.Text('Diğer çiftliklerin son kaydı', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _soluk)),
        pw.SizedBox(height: 3),
        _tablo(const ['Çiftlik', 'Tarih', 'Faaliyet'], [
          for (final f in digerSonlar) [f.ciftlik, tarihKisa(f.tarih), faaliyetMaddeleri(f.faaliyet).join('; ')]
        ], genislik: const {0: pw.FlexColumnWidth(1.1), 1: pw.FlexColumnWidth(1.1), 2: pw.FlexColumnWidth(5)}, metin: const {0, 1, 2}),
      ],
      if (v.ekim.isNotEmpty) ...[
        _bolum('Ekim Alanları (dekar)'),
        _tablo(ekimBasliklari, ekimSatirlari(v.ekim), metin: const {0, 1}, vurguSon: true),
      ],
      if (v.hasat.isNotEmpty) ...[
        _bolum('Hasat / Verim Özeti'),
        _tablo(hasatBasliklari, hasatSatirlari(v.hasat), genislik: const {0: pw.FlexColumnWidth(2.6)}, metin: const {0, 1}),
      ],
      if (ikiSezon) ...[
        sezonBasligi('$yeniYil Yılı · $buYil-$yeniYil Sezonu — Ekim ve Planlama'),
        ...planBolumu,
        _bolum('Yeni Sezon Faaliyetleri ($yeniYil dosyası)'),
        if (yeniOzet.isEmpty)
          _not('Bu dönem için $yeniYil dosyasına girilmiş faaliyet bulunmuyor.')
        else
          faaliyetTablosu(yeniOzet),
      ] else
        ...planBolumu,
      if (harita == null || harita.ciftlikler.isEmpty) ...[
        _bolum('Tarla Haritası'),
        _not('Bu dönemin sezonu için tarla haritası bulunmuyor.'),
      ] else
        // Her sayfada iki çiftlik: harita (yarım sayfa) ve altında ürün bazında ekim alanları.
        for (final (i, h) in harita.ciftlikler.indexed) ...[
          if (i % 2 == 0) pw.NewPage(),
          if (i == 0) sezonBasligi('Tarla Haritası · ${harita.sezon} Sezonu'),
          _haritaBlogu(h, harita.sezon),
        ],
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12),
        child: pw.Text(
          'Kaynak: ${ikiSezon ? '$buYil ve $yeniYil yıl dosyaları (TARIM GÜNLÜK İCMAL / TARIM YÖNETİM DOSYASI)' : 'TARIM GÜNLÜK İCMAL kayıtları'}, ekim planı ve Tarla Haritası'
          '${harita == null ? '' : ' (${harita.kaynak})'}. Haritada parsele girilen bilgiler KMZ bilgisinin önüne geçer; '
          'alanlar beyan, yoksa ölçülen alandır.',
          style: const pw.TextStyle(fontSize: 7, color: _soluk),
        ),
      ),
      ..._imza(a),
    ],
  ));
  return doc.save();
}

pw.Widget _haritaBlogu(HaritaCiftlik h, String sezon) {
  final toplam = h.urunAlanlari.fold<double>(0, (t, u) => t + u.$2);
  pw.Widget hucre(String t, {bool sag = false, bool kalin = false, PdfColor renk = _yazi}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(t,
            textAlign: sag ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(fontSize: 8, fontWeight: kalin ? pw.FontWeight.bold : pw.FontWeight.normal, color: renk)),
      );
  final tablo = pw.Table(
    columnWidths: const {0: pw.FixedColumnWidth(14), 1: pw.FlexColumnWidth(2.4), 2: pw.FlexColumnWidth(1.3), 3: pw.FlexColumnWidth(0.9)},
    border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _cizgi, width: 0.4), bottom: pw.BorderSide(color: _cizgi, width: 0.6)),
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [
      pw.TableRow(decoration: const pw.BoxDecoration(color: _anaAcik), children: [
        pw.SizedBox(),
        hucre('Ürün', kalin: true, renk: _anaKoyu),
        hucre('Alan (da)', sag: true, kalin: true, renk: _anaKoyu),
        hucre('Pay', sag: true, kalin: true, renk: _anaKoyu),
      ]),
      for (final (u, da, r) in h.urunAlanlari)
        pw.TableRow(children: [
          pw.Padding(padding: const pw.EdgeInsets.only(left: 3), child: pw.Container(width: 8, height: 8, color: PdfColor.fromInt(r))),
          hucre(u),
          hucre(da > 0 ? sayi(da) : '—', sag: true),
          hucre(toplam > 0 && da > 0 ? '%${sayi(da / toplam * 100)}' : '—', sag: true),
        ]),
      pw.TableRow(decoration: const pw.BoxDecoration(color: _vurgu), children: [
        pw.SizedBox(),
        hucre('TOPLAM', kalin: true),
        hucre(sayi(toplam), sag: true, kalin: true),
        pw.SizedBox(),
      ]),
    ],
  );
  // Harita solda, ürün ekim alanları sağda (yan yana).
  return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
    _bolum('${h.ad} · $sezon sezonu'),
    pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Expanded(
        flex: 1,
        child: pw.Container(
          height: 180,
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _cizgi, width: 0.6)),
          child: h.png == null ? pw.Text('Harita çizimi yok', style: const pw.TextStyle(fontSize: 8, color: _soluk))
              : pw.Image(pw.MemoryImage(h.png!), fit: pw.BoxFit.contain),
        ),
      ),
      pw.SizedBox(width: 10),
      pw.Expanded(flex: 1, child: tablo),
    ]),
    pw.SizedBox(height: 8),
  ]);
}

// ---------------------------------------------------------------------------
// Parçalar
// ---------------------------------------------------------------------------

const _isletmeGenislik = {
  0: pw.FlexColumnWidth(3.2),
  6: pw.FlexColumnWidth(1.1),
  7: pw.FlexColumnWidth(1.5),
  9: pw.FlexColumnWidth(1.4),
};

const _suruGenislik = {0: pw.FlexColumnWidth(2.2)};

pw.Widget _bant(RaporAyari a, String tur, String donem) {
  return pw.Container(
    padding: const pw.EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: const pw.BoxDecoration(
      color: _ana,
      borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(a.baslik,
                  style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 3),
              pw.Text('$tur  ·  $donem',
                  style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text('Rapor tarihi: ${tarihKisa(DateTime.now())}',
                style: const pw.TextStyle(color: PdfColors.white, fontSize: 8.5)),
            if (a.hazirlayan.trim().isNotEmpty) ...[
              pw.SizedBox(height: 2),
              pw.Text('Hazırlayan: ${a.hazirlayan.trim()}',
                  style:
                      const pw.TextStyle(color: PdfColors.white, fontSize: 8.5)),
            ],
          ],
        ),
      ],
    ),
  );
}

List<pw.Widget> _hitap(RaporAyari a, String cumle) {
  if (a.alici.trim().isEmpty) return [pw.SizedBox(height: 4)];
  return [
    pw.SizedBox(height: 10),
    pw.Text('${a.alici.trim()},', style: const pw.TextStyle(fontSize: 10)),
    pw.SizedBox(height: 3),
    pw.Text(cumle, style: const pw.TextStyle(fontSize: 10)),
  ];
}

pw.Widget _bolum(String baslik) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
      child: pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 3),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _ana, width: 1.2)),
        ),
        child: pw.Text(baslik,
            style: pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold, color: _anaKoyu)),
      ),
    );

pw.Widget _not(String s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 3),
      child: pw.Text(s, style: const pw.TextStyle(fontSize: 7.5, color: _soluk)),
    );

pw.Widget _gostergeler(Gostergeler g,
    {required bool haftalik,
    bool aylik = false,
    ({double toplam, String aciklama})? ko,
    double? eskOlen}) {
  final donemTop = aylik ? 'Ay toplamı' : 'Hafta toplamı';
  final kutular = <(String, String, String?)>[
    ('Toplam Hayvan', sayi(g.toplamHayvan), null),
    ('Sağılan Hayvan', sayi(g.sagilan), null),
    (
      aylik ? 'Aylık Süt' : (haftalik ? 'Haftalık Süt' : 'Süt Üretimi'),
      kg(g.sut),
      g.ortVerim == null
          ? null
          : 'Ort. ${sayi(g.ortVerim, ondalik: 1)} kg/baş${haftalik ? '/gün' : ''}'
    ),
    ('Satılan Süt', kg(g.satilan), 'Fethiye + Erentepe'),
    (
      'Personel / Taşeron',
      '${sayi(g.ciftlikPersonel)} / ${sayi(g.ciftlikTaseron)}',
      null
    ),
    (
      'Doğan Buzağı',
      sayi(g.dogan),
      g.olenBuzagi == null ? null : 'Ölen buzağı: ${sayi(g.olenBuzagi)}'
    ),
    ('Hayvan Kayıpları', sayi(ko?.toplam ?? g.kayip), ko?.aciklama ?? g.kayipAyrinti),
    ('Kesilen Dana', sayi(g.kesilenDana), null),
    if (haftalik) ('İnek/Düve Kesim-Satış', sayi(g.kesimSatis), null),
  ];

  final eskPers = g.eskPersonel ?? 0, eskTas = g.eskTaseron ?? 0;
  final eskKutular = <(String, String, String?)>[
    ('Besi Hayvanı', sayi(g.eskBesiHayvan), null),
    ('Kesilen Dana', sayi(g.eskKesilen), haftalik ? donemTop : null),
    ('Gelen Hayvan', sayi(g.eskGelen),
        haftalik ? donemTop : 'Dışarıdan alınan'),
    if (g.eskSonKesim != null && (g.eskKesilen ?? 0) == 0)
      ('Son Kesim', sayi(g.eskSonKesim!.adet), tarihKisa(g.eskSonKesim!.tarih)),
    if (g.eskSonGelen != null && (g.eskGelen ?? 0) == 0)
      ('Son Gelen Hayvan', sayi(g.eskSonGelen!.adet),
          tarihKisa(g.eskSonGelen!.tarih)),
    if ((eskOlen ?? g.eskOlenDana ?? 0) > 0)
      ('Ölen Dana', sayi(eskOlen ?? g.eskOlenDana), null),
    if (eskPers > 0 || eskTas > 0)
      ('Personel / Taşeron', '${sayi(eskPers)} / ${sayi(eskTas)}', null),
  ];

  pw.Widget kutu((String, String, String?) k) => pw.Container(
        margin: const pw.EdgeInsets.all(2.5),
        padding: const pw.EdgeInsets.fromLTRB(7, 6, 7, 6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _cizgi, width: 0.7),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(k.$1, style: const pw.TextStyle(fontSize: 7.5, color: _soluk)),
            pw.SizedBox(height: 2),
            pw.Text(k.$2,
                style: pw.TextStyle(
                    fontSize: 13, fontWeight: pw.FontWeight.bold, color: _yazi)),
            pw.Text(k.$3 ?? ' ',
                style: const pw.TextStyle(fontSize: 6.5, color: _soluk)),
          ],
        ),
      );

  pw.Widget izgara(List<(String, String, String?)> liste) => pw.Table(
        children: [
          for (var i = 0; i < liste.length; i += 4)
            pw.TableRow(children: [
              for (var j = i; j < i + 4; j++)
                j < liste.length ? kutu(liste[j]) : pw.SizedBox(),
            ]),
        ],
      );

  pw.Widget altBaslik(String baslik, String? aciklama) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4, bottom: 2, left: 2),
        child: pw.Row(children: [
          pw.Text(baslik,
              style: pw.TextStyle(
                  fontSize: 9, fontWeight: pw.FontWeight.bold, color: _anaKoyu)),
          if (aciklama != null)
            pw.Text('  ·  $aciklama',
                style: const pw.TextStyle(fontSize: 7.5, color: _soluk)),
        ]),
      );

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      altBaslik('Çiftliklerimiz', null),
      izgara(kutular),
      if (g.eskVar) ...[
        pw.SizedBox(height: 4),
        altBaslik('ESK-Taşağıl Çiftliği (Besi)',
            'Çiftliklerimiz toplamına dahil değildir'),
        izgara(eskKutular),
      ],
    ],
  );
}

/// İşletme raporlarından: sürüden çıkanlar/kayıplar ve doğum/girişler.
List<pw.Widget> _hareketler(RaporVerisi v, DateTime bas, DateTime son,
    {String donem = 'hafta toplamı'}) {
  const kisa = ['Fethiye', 'Erentepe', 'Aslım', 'ESK-Taşağıl'];
  List<pw.Widget> tablo(String baslik, Map<String, Map<String, double>> t) {
    if (t.isEmpty) return const [];
    final satirlar = <List<String>>[];
    final top = List<double>.filled(detayIsletmeleri.length, 0);
    for (final e in t.entries) {
      final degerler = [for (final i in detayIsletmeleri) e.value[i] ?? 0];
      for (var k = 0; k < degerler.length; k++) {
        top[k] += degerler[k];
      }
      satirlar.add([
        e.key,
        for (final d in degerler) sayiTire(d),
        sayi(degerler.fold<double>(0, (a, b) => a + b)),
      ]);
    }
    satirlar.add([
      'TOPLAM',
      for (final d in top) sayiTire(d),
      sayi(top.fold<double>(0, (a, b) => a + b)),
    ]);
    return [
      _bolum(baslik),
      _tablo(['Gösterge', ...kisa, 'Toplam'], satirlar,
          genislik: const {0: pw.FlexColumnWidth(2.6)}, vurguSon: true, kucuk: true),
    ];
  }

  final tekGun = gunu(bas) == gunu(son);
  final ek = tekGun ? '' : ' ($donem)';
  final ekli = [for (final b in v.bulgularDonem(bas, son)) if (b.eklendi) b];
  return [
    if (ekli.isNotEmpty) ...[
      _bolum('Diğer Kaynaklardan Bilgiler$ek'),
      _tablo(const ['Konu', 'Çiftlik', 'Bilgi', 'Tarih'], [
        for (final b in ekli) [b.konu, b.ciftlik, b.bulgu, tarihKisa(b.gun)]
      ], genislik: const {
        0: pw.FlexColumnWidth(1.6),
        1: pw.FlexColumnWidth(1.2),
        2: pw.FlexColumnWidth(4),
        3: pw.FlexColumnWidth(1.1),
      }, metin: const {0, 1, 2}, kucuk: true),
    ],
    ...tablo('Sürüden Çıkanlar ve Kayıplar$ek',
        hareketTablosu(v, bas, son, cikis: true)),
    ...tablo('Doğumlar ve Hayvan Girişleri$ek',
        hareketTablosu(v, bas, son, cikis: false)),
  ];
}

String _maddeler(List<String> m) =>
    m.length == 1 ? m.first : m.map((e) => '• $e').join('\n');

pw.Widget _tablo(
  List<String> basliklar,
  List<List<String>> satirlar, {
  Map<int, pw.TableColumnWidth> genislik = const {},
  Set<int> metin = const {0},
  bool vurguSon = false,
  bool kucuk = false,
}) {
  final boy = kucuk ? 7.0 : 8.0;
  pw.Widget hucre(String s, int i, {bool baslik = false, bool kalin = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(
          s,
          textAlign: metin.contains(i) ? pw.TextAlign.left : pw.TextAlign.right,
          style: pw.TextStyle(
            fontSize: baslik ? boy - 0.5 : boy,
            fontWeight:
                baslik || kalin ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: baslik ? _anaKoyu : _yazi,
          ),
        ),
      );

  return pw.Table(
    columnWidths: {
      for (var i = 0; i < basliklar.length; i++)
        i: genislik[i] ?? const pw.FlexColumnWidth(1),
    },
    border: const pw.TableBorder(
      top: pw.BorderSide(color: _cizgi, width: 0.6),
      bottom: pw.BorderSide(color: _cizgi, width: 0.6),
      horizontalInside: pw.BorderSide(color: _cizgi, width: 0.4),
    ),
    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: _anaAcik),
        children: [
          for (var i = 0; i < basliklar.length; i++)
            hucre(basliklar[i], i, baslik: true)
        ],
      ),
      for (var r = 0; r < satirlar.length; r++)
        pw.TableRow(
          decoration: vurguSon && r == satirlar.length - 1
              ? const pw.BoxDecoration(color: _vurgu)
              : null,
          children: [
            for (var i = 0; i < basliklar.length; i++)
              hucre(i < satirlar[r].length ? satirlar[r][i] : '', i,
                  kalin: vurguSon && r == satirlar.length - 1),
          ],
        ),
    ],
  );
}

pw.Widget _dipnot() => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12),
      child: pw.Text(
        '* ESK-Taşağıl besi hayvanları ve kesilen danaları çiftlikler toplamına '
        'dahil değildir. Özet göstergelerde "Çiftliklerimiz" personel/taşeron '
        'sayısı ESK-Taşağıl hariçtir; işletme tablosundaki ÇİFTLİKLER TOPLAM '
        'satırında ESK-Taşağıl personeli dahildir. "Diğer" satırı '
        'güvenlik, Çumpaş, Konya Merkez ve yönetici personelidir. '
        'Kaynak: CANLI HAYVAN GÜNCEL ÖZET RAPORU kayıtları.',
        style: const pw.TextStyle(fontSize: 7, color: _soluk),
      ),
    );

List<pw.Widget> _imza(RaporAyari a) {
  final ad = a.hazirlayan.trim();
  if (ad.isEmpty) return const [];
  return [
    pw.SizedBox(height: 18),
    pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(ad,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          if (a.unvan.trim().isNotEmpty)
            pw.Text(a.unvan.trim(), style: const pw.TextStyle(fontSize: 9)),
        ],
      ),
    ),
  ];
}

pw.Widget _altBilgi(pw.Context c, RaporAyari a) => pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      padding: const pw.EdgeInsets.only(top: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _cizgi, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(a.baslik, style: const pw.TextStyle(fontSize: 7, color: _soluk)),
          pw.Text('Sayfa ${c.pageNumber} / ${c.pagesCount}',
              style: const pw.TextStyle(fontSize: 7, color: _soluk)),
        ],
      ),
    );


// ---------------------------------------------------------------------------
// AYLIK YÖNETİM RAPORU (piramidin tepesi): net sonuç, ürün sonuçları, verimlilik karnesi, sapmalar,
// duyarlılık senaryoları ve veri kalitesi. Kişisel veri içermez.

String aylikDosyaAdi(int yil, int ay) => 'Aylik_Yonetim_Raporu_${yil}_${ay.toString().padLeft(2, '0')}.pdf';

String _mnP(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 2)}';

Future<Uint8List> aylikYonetimRaporuPdf({
  required RaporAyari a,
  required GelirGiderHavuzu h1,
  required GelirGiderHavuzu h2,
  UrunKarlilik? tarim,
  List<KarneBolumu> karne = const [],
  List<Sapma> sapmalar = const [],
  List<(String, double)> senaryolar = const [],
  VeriKalitesi? kalite,
}) async {
  final tema = await _temaYukle();
  final ay = h1.sonMuhasebeAyi < 1 ? 1 : h1.sonMuhasebeAyi;
  final donem = '${raporAylari[ay - 1]} ${h1.yil}';
  final t1 = h1.toplam(), t2 = h2.toplam();
  final doc = pw.Document(title: '${a.baslik} — Aylık Yönetim Raporu $donem', author: a.hazirlayan);
  final sonAyAd = raporAylari[(h1.sonAy < 1 ? 1 : h1.sonAy) - 1];
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Aylık Yönetim Raporu', donem),
      ..._hitap(a, '$donem itibarıyla çiftliklerin net sonucu, verimlilik göstergeleri ve sapmalar aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Net Sonuç (Ocak–$sonAyAd ${h1.yil}, mn ₺)'),
      _tablo(
        ['Kalem', 'Maliyet bedeli', 'Piyasa fiyatı'],
        [
          ['Konsolide (ESK hariç)', _mnP(t1.net), _mnP(t2.net)],
          if (h1.sonAy > h1.sonMuhasebeAyi) ...[
            ['  Kesin (Ocak–${raporAylari[ay - 1]})', _mnP(t1.kesinNet), _mnP(t2.kesinNet)],
            ['  Tahmin', _mnP(t1.tahminNet), _mnP(t2.tahminNet)],
          ],
          ['Ziraat', _mnP(h1.toplam(kol: Kol.ziraat).net), _mnP(h2.toplam(kol: Kol.ziraat).net)],
          ['Hayvancılık', _mnP(h1.toplam(kol: Kol.hayvancilik).net), _mnP(h2.toplam(kol: Kol.hayvancilik).net)],
          ['ESK (ayrı izlenir)', _mnP(h1.eskToplam.net), _mnP(h1.eskToplam.net)],
        ],
        genislik: const {0: pw.FlexColumnWidth(2.2)},
      ),
      _not([
        'Maliyet bedeli: grup içi aktarımlar maliyetle; piyasa fiyatı: dışarı satılsaydı / dışarıdan alınsaydı fiyatıyla (muhasebe 2. senaryo).',
        if (h1.konsolideFark != null)
          h1.konsolideFark!.abs() < 1000
              ? 'Muhasebe mutabakatı sağlandı (Ocak–${raporAylari[ay - 1]}).'
              : 'Muhasebe ile ${_mnP(h1.konsolideFark!)} mn ₺ fark var.',
        'Yatırım niteliğindeki alımlar (${_mnP(h1.yatirimToplami)} mn ₺) net sonuca dahil değildir.',
      ].join(' ')),
      if (tarim != null && !tarim.bos) ...[
        _bolum('Ürün Sonuçları – ${tarim.hasatYili} hasat sezonu (mn ₺)'),
        _tablo(
          ['Ürün', 'Dekar', 'Beklenen satış', 'Doğrudan maliyet', 'Net (piyasa)', 'Net (maliyet b.)'],
          [
            for (final u in tarim.urunler)
              [u.urun, sayi(u.dekar), _mnP(u.planSatis), _mnP(u.maliyet), _mnP(u.netKar), _mnP(u.netKarMaliyetBedeli)],
            ['Toplam', sayi(tarim.dekar), _mnP(tarim.planSatis), _mnP(tarim.maliyet), _mnP(tarim.netKar), _mnP(tarim.netKarMaliyetBedeli)],
          ],
          genislik: const {0: pw.FlexColumnWidth(1.6)},
          vurguSon: true,
          kucuk: true,
        ),
        _not('Ortak giderler ekim alanına göre dağıtılmıştır. Henüz faturalanmayan satış plan tonaj ve fiyatıyla yer alır.'),
      ],
      if (karne.isNotEmpty) ...[
        _bolum('Verimlilik Karnesi'),
        for (final k in karne) ...[
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
            child: pw.Text('${k.baslik} · ${k.donem}', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _anaKoyu)),
          ),
          _tablo(
            ['Gösterge', 'Değer', 'Karşılaştırma', 'Değişim'],
            [
              for (final g in k.gostergeler)
                if (g.deger != null || g.gecenYil != null)
                  [
                    '${g.ad} (${g.birim})',
                    g.deger == null ? '—' : sayi(g.deger, ondalik: g.ondalik),
                    g.gecenYil == null ? '—' : sayi(g.gecenYil, ondalik: g.ondalik),
                    g.degisim == null ? '—' : '${g.degisim! >= 0 ? '+' : '−'}%${sayi(g.degisim!.abs())}',
                  ],
            ],
            genislik: const {0: pw.FlexColumnWidth(2.4)},
            kucuk: true,
          ),
        ],
      ],
      _bolum('Sapmalar ve Nedenleri'),
      if (sapmalar.isEmpty)
        _not('Normal seviyenin belirgin üstüne çıkan kalem yok.')
      else
        for (final s in sapmalar)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('${s.alarm ? 'ALARM · ' : ''}${s.ciftlik} · ${s.donem}: ${s.baslik}',
                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: _yazi)),
              for (final n in s.nedenler) pw.Text('• $n', style: const pw.TextStyle(fontSize: 8, color: _soluk)),
            ]),
          ),
      if (senaryolar.isNotEmpty) ...[
        _bolum('Duyarlılık Senaryoları'),
        _tablo(['Senaryo', 'Net sonuca etkisi (mn ₺)'], [for (final s in senaryolar) [s.$1, _mnP(s.$2)]],
            genislik: const {0: pw.FlexColumnWidth(3)}),
      ],
      if (kalite != null) ...[
        _bolum('Veri Kalitesi'),
        _not('${kalite.eskiSayisi} kaynakta veri eski · ${kalite.eksikAylar.length} eksik dönem · ${kalite.konular.length} açık konu.'),
        for (final e in kalite.eksikAylar) _not('• $e'),
        for (final k in kalite.konular.take(8)) _not('• ${k.baslik} (sorumlu: ${k.sorumlu})'),
      ],
      pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Text(
          'Kaynak: 2026 Yılı Çiftlik Raporları (muhasebe), aylık gelir satış ve gider tabloları, Maliyet Takip, Tarımsal Faaliyet, '
          'Sürü Hareketleri. Kesin aylar muhasebeye, sonrası faturalara dayanır.',
          style: const pw.TextStyle(fontSize: 7, color: _soluk),
        ),
      ),
      ..._imza(a),
    ],
  ));
  return doc.save();
}


// ---------------------------------------------------------------------------
// MALİ RAPOR (Rapor Gönder › Mali): muhasebenin Çiftlik Raporları'ndan dönem başından son kapanan aya kadar
// gelir tablosu özeti ve çiftlik bazında net sonuç. Kişisel veri içermez.

String maliDosyaAdi(String donem) => 'Mali_Ozet_${donem.replaceAll(RegExp(r'[^0-9A-Za-zÇĞİÖŞÜçğıöşü]+'), '_')}.pdf';

Future<Uint8List> maliRaporPdf(MaliSonucOzeti m, RaporAyari a) async {
  final tema = await _temaYukle();
  String mn(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 1)}';
  const g = {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1)};
  final doc = pw.Document(title: '${a.baslik} — Mali Özet ${m.donem}', author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Mali Özet', m.donem),
      ..._hitap(a, '${m.donem} dönemine ait mali sonuçlar aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Gelir Tablosu Özeti — Tüm Çiftlikler (${m.donem}, mn ₺)'),
      _tablo(['Kalem', 'Tutar'], [for (final k in m.kalemler) [k.$1, mn(k.$2)]], genislik: g, vurguSon: true),
      _bolum('Çiftlik Bazında Net Sonuç (${m.donem}, mn ₺)'),
      _tablo(['Çiftlik', 'Net sonuç'], [for (final k in m.ciftlikNet) [k.$1, mn(k.$2)], ['Konsolide', mn(m.toplamNet)]],
          genislik: g, vurguSon: true),
      _bolum('Aylara Göre Konsolide Net Sonuç (mn ₺)'),
      _tablo(['Ay', 'Net sonuç'], [for (final k in m.aylikNet) [raporAylari[k.$1 - 1], mn(k.$2)]], genislik: g),
      pw.SizedBox(height: 8),
      pw.Text(
          'Kaynak: Muhasebe Çiftlik Raporları (${m.kaynak}). Tutarlar KDV hariçtir. Satış ve gelir kalemleri Mali Raporlar '
          'dökümüyle karşılaştırılmış olup %1 tolerans içinde tutarlıdır.',
          style: const pw.TextStyle(fontSize: 8, color: _soluk)),
    ],
  ));
  return doc.save();
}


/// Mali aylık rapor: seçilen ayın çiftlik bazında brüt ve net sonucu (muhasebe kapanmış ay).
Future<Uint8List> maliAylikRaporPdf(MaliSonucOzeti m, int ay, RaporAyari a) async {
  final tema = await _temaYukle();
  String mn(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 1)}';
  final l = m.ayCiftlikleri(ay);
  final etiket = '${raporAylari[ay - 1]} ${m.yil ?? ''}'.trim();
  final kons = m.ayKonsolide(ay);
  final doc = pw.Document(title: '${a.baslik} — Mali Özet $etiket', author: a.hazirlayan);
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => _altBilgi(c, a),
    build: (c) => [
      _bant(a, 'Mali Özet · Aylık', etiket),
      ..._hitap(a, '$etiket ayına ait mali sonuçlar aşağıda bilgilerinize sunulmuştur.'),
      _bolum('Çiftlik Bazında Sonuç ($etiket, mn ₺)'),
      _tablo(['Çiftlik', 'Brüt kâr', 'Net sonuç'], [
        for (final x in l) [x.$1, mn(x.$2), mn(x.$3)],
        if (kons != null) ['Konsolide', mn(kons.$1), mn(kons.$2)],
      ], genislik: const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1), 2: pw.FlexColumnWidth(1)}, vurguSon: kons != null),
      _bolum('Dönem Başından İtibaren (${m.donem}, mn ₺)'),
      _tablo(['Kalem', 'Tutar'], [
        ['Konsolide net sonuç (Ocak–${raporAylari[ay - 1]})', mn(m.kumulatifNet(ay))],
      ], genislik: const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1)}),
      pw.SizedBox(height: 8),
      pw.Text('Kaynak: Muhasebe Çiftlik Raporları (${m.kaynak}). Tutarlar KDV hariçtir. Gelir tablosu kalemlerinin ayrıntısı '
          'yıllık (dönem) raporda yer alır.', style: const pw.TextStyle(fontSize: 8, color: _soluk)),
    ],
  ));
  return doc.save();
}
