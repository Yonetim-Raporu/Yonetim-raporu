import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../bicim.dart';
import '../pdf/rapor_pdf.dart';
import '../servis/rapor_arsivi.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart' show CiftlikRaporu, raporAylari;
import '../veri/mali_ozet.dart';
import '../veri/model.dart';
import 'ayarlar.dart';
import 'bilesenler.dart';
import 'tarla.dart' show tarlaHaritaEki, raporSezonu;

/// Üst yöneticiye gönderilecek PDF raporu: önizle, paylaş.
class RaporEkran extends StatefulWidget {
  const RaporEkran({super.key, required this.veri});

  final RaporVerisi veri;

  @override
  State<RaporEkran> createState() => _RaporEkranState();
}

class _RaporEkranState extends State<RaporEkran> {
  /// Rapor alanı: 0 hayvancılık, 1 tarım, 2 mali (ayrı raporlardır).
  int _alan = 0;
  bool get _tarim => _alan == 1;
  bool get _mali => _alan == 2;

  /// Mali rapor muhasebenin Çiftlik Raporları'ndan (son kapanan aya kadar).
  late final Future<CiftlikRaporu?> _muhasebe =
      CiftlikRaporu.yukle(tum: true).then<CiftlikRaporu?>((r) => r).catchError((Object _) => null);

  /// 0 günlük, 1 haftalık, 2 aylık, 3 yıllık (Mali: yalnızca aylık ve yıllık).
  int _tur = 0;
  bool get _haftalik => _tur == 1;
  bool get _aylik => _tur == 2;
  bool get _yillik => _tur == 3;
  DateTime? _yil, _yilSecili;
  MaliSonucOzeti? _maliOz;
  int? _maliAy;

  /// Mali aylık raporda seçili ay (varsayılan: muhasebenin son kapanan ayı).
  int get _maliAySecili => (_maliAy != null && _maliOz!.aylar.contains(_maliAy)) ? _maliAy! : _maliOz!.aylar.last;
  bool _kaydediliyor = false;
  DateTime? _gun;
  DateTime? _hafta;
  DateTime? _ay;
  bool _mesgul = false;

  @override
  void initState() {
    super.initState();
    _muhasebe.then((r) {
      if (r != null && mounted) {
        setState(() {
          _maliDonem = r.donem;
          _maliOz = MaliSonucOzeti.olustur(r);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.veri;
    final ayar = VeriDeposu.ben.ayar;
    final gunler = v.gunler;
    final haftalar = v.haftalar;
    final gun = (_gun != null && gunler.contains(_gun))
        ? _gun
        : (v.sonGun != null && gunler.contains(v.sonGun)
            ? v.sonGun
            : (gunler.isEmpty ? null : gunler.first));
    final hafta = (_hafta != null && haftalar.contains(_hafta))
        ? _hafta
        : (haftalar.isEmpty ? null : haftalar.first);
    final aylar = <DateTime>{for (final d in gunler) DateTime(d.year, d.month)}.toList()
      ..sort((a, b) => b.compareTo(a));
    final ay = (_ay != null && aylar.contains(_ay)) ? _ay : (aylar.isEmpty ? null : aylar.first);
    final yillar = <DateTime>{for (final d in gunler) DateTime(d.year)}.toList()..sort((a, b) => b.compareTo(a));
    final yil = (_yil != null && yillar.contains(_yil)) ? _yil : (yillar.isEmpty ? null : yillar.first);
    _yilSecili = yil;
    final hazir = _mali
        ? (_maliOz != null && _maliOz!.aylar.isNotEmpty)
        : (_yillik ? yil != null : (_aylik ? ay != null : (_haftalik ? hafta != null : gun != null)));

    return ListView(
      key: const Key('rapor-liste'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: 0, label: Text('Hayvancılık'), icon: Icon(Icons.pets_outlined)),
            ButtonSegment(value: 1, label: Text('Tarım'), icon: Icon(Icons.agriculture_outlined)),
            ButtonSegment(value: 2, label: Text('Mali'), icon: Icon(Icons.account_balance_outlined)),
          ],
          selected: {_alan},
          onSelectionChanged: (s) => setState(() {
            _alan = s.first;
            if (_mali && _tur < 2) _tur = 3;
          }),
        ),
        const SizedBox(height: 8),
        if (_mali)
          FutureBuilder<CiftlikRaporu?>(
            future: _muhasebe,
            builder: (context, s) => s.connectionState != ConnectionState.done
                ? const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                : s.data == null
                    ? const BilgiKutusu(uyari: true, yazi: 'Muhasebe Çiftlik Raporları verisi henüz alınmadı.')
                    : Panel(
                        baslik: 'Mali raporun içeriği · ${s.data!.donem}',
                        child: Text(
                          _aylik
                              ? '• Seçilen ayın çiftlik bazında brüt kârı ve net sonucu\n'
                                  '• Konsolide sonuç ve dönem başından itibaren net sonuç\n'
                                  '• Yalnızca muhasebede kapanmış aylar seçilebilir'
                              : '• Gelir tablosu özeti (tüm çiftlikler): net satışlar, satışların maliyeti, brüt kâr, '
                                  'faaliyet giderleri, diğer gelir ve giderler, FAVÖK, dönem net kârı\n'
                                  '• Çiftlik bazında net sonuç\n'
                                  '• Aylara göre konsolide net sonuç\n'
                                  '• Dönem: muhasebenin son kapanan ayına kadar (Ocak–son ay)',
                          style: const TextStyle(fontSize: 14, height: 1.5, color: Renk.yazi),
                        ),
                      ),
          ),
        if (_mali) const SizedBox(height: 4),
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            if (!_mali) ...const [
              ButtonSegment(value: 0, label: Text('Günlük'), icon: Icon(Icons.today_outlined)),
              ButtonSegment(value: 1, label: Text('Haftalık'), icon: Icon(Icons.date_range_outlined)),
            ],
            const ButtonSegment(value: 2, label: Text('Aylık'), icon: Icon(Icons.calendar_month_outlined)),
            const ButtonSegment(value: 3, label: Text('Yıllık'), icon: Icon(Icons.event_note_outlined)),
          ],
          selected: {_tur},
          onSelectionChanged: (s) => setState(() => _tur = s.first),
        ),
        const SizedBox(height: 12),
        if (!_mali && _tur == 0 && gun != null)
          Secici<DateTime>(
            secenekler: gunler,
            secili: gun,
            etiket: tarihUzun,
            degisti: (d) => setState(() => _gun = d),
          ),
        if (!_mali && _haftalik && hafta != null)
          Secici<DateTime>(
            secenekler: haftalar,
            secili: hafta,
            etiket: haftaEtiketi,
            degisti: (d) => setState(() => _hafta = d),
          ),
        if (_mali && _aylik && _maliOz != null && _maliOz!.aylar.isNotEmpty)
          Secici<int>(
            secenekler: _maliOz!.aylar.reversed.toList(),
            secili: _maliAySecili,
            etiket: (m) => '${raporAylari[m - 1]} ${_maliOz!.yil ?? ''}'.trim(),
            degisti: (m) => setState(() => _maliAy = m),
          ),
        if (!_mali && _yillik && yil != null)
          Secici<DateTime>(
            secenekler: yillar,
            secili: yil,
            etiket: (d) => '${d.year} yılı',
            degisti: (d) => setState(() => _yil = d),
          ),
        if (!_mali && _aylik && ay != null)
          Secici<DateTime>(
            secenekler: aylar,
            secili: ay,
            etiket: ayEtiketi,
            degisti: (d) => setState(() => _ay = d),
          ),
        if (!hazir)
          const BilgiKutusu(
              uyari: true, yazi: 'Rapor oluşturmak için henüz veri yok.'),
        if (!_mali) Panel(
          baslik: _tarim ? 'Tarım raporunun içeriği' : 'Hayvancılık raporunun içeriği',
          child: Text(
            _tarim
                ? '• ${_yillik ? 'Yılın' : _aylik ? 'Ayın' : (_haftalik ? 'Haftanın' : 'Günün')} tarımsal faaliyetleri (çiftlik bazlı)\n'
                    '• Ekim alanları ve hasat/verim özeti\n'
                    '• Eylül–Aralık: yeni sezonun ekim durumu (plan / ekilen / ekilecek) ve yeni yıl dosyasındaki faaliyetler\n'
                    '• Tarla haritası: her sayfada iki çiftlik, altında ürün bazında ekim alanları'
                : _yillik
                ? '• Özet göstergeler (yıllık süt, ortalama verim, satılan süt, '
                    'personel, doğan buzağı, kayıplar, kesilen dana)\n'
                    '• Aylara göre süt üretimi ve satılamayan süt\n'
                    '• İşletme bazlı canlı hayvan tablosu (yıl toplamı)\n'
                    '• Sürüden çıkanlar, doğumlar ve girişler\n'
                    '• Fethiye / Erentepe yıl başı–yıl sonu sürü değişimi\n'
                    '• Besi planı ve kesim'
                : _aylik
                ? '• Özet göstergeler (aylık süt, ortalama verim, satılan süt, '
                    'personel, doğan buzağı, kayıplar, kesilen dana)\n'
                    '• Haftalara göre süt üretimi ve satılamayan süt\n'
                    '• İşletme bazlı canlı hayvan tablosu (ay toplamı)\n'
                    '• Sürüden çıkanlar, doğumlar ve girişler\n'
                    '• Fethiye / Erentepe ay başı–ay sonu sürü değişimi\n'
                    '• Besi planı ve kesim\n'
                    '• Günlük süt üretimi tablosu'
                : _haftalik
                ? '• Özet göstergeler (haftalık süt, ortalama verim, satılan süt, '
                    'personel, doğan buzağı, kesilen dana)\n'
                    '• Günlük süt üretimi tablosu\n'
                    '• İşletme bazlı canlı hayvan tablosu\n'
                    '• Fethiye / Erentepe sürü değişimi\n'
                    '• Besi planı ve kesim'
                : '• Özet göstergeler (hayvan, sağılan, süt, satılan süt, '
                    'personel, doğan buzağı, kesilen dana)\n'
                    '• İşletme bazlı canlı hayvan tablosu\n'
                    '• Fethiye / Erentepe önceki günle karşılaştırma',
            style: const TextStyle(fontSize: 14, height: 1.5, color: Renk.yazi),
          ),
        ),
        if (ayar.hazirlayan.trim().isEmpty || ayar.alici.trim().isEmpty)
          BilgiKutusu(
            yazi: 'Raporun başına hitap (ör. "Sayın Genel Müdürüm") ve sonuna '
                'adınız/ünvanınız eklenebilir. Ayarlar\'dan girin.',
          ),
        if (ayar.hazirlayan.trim().isEmpty || ayar.alici.trim().isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const AyarlarEkran()));
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Rapor bilgilerini düzenle'),
            ),
          ),
        const SizedBox(height: 8),
        Buton(
          yazi: 'Önizle',
          ikon: Icons.visibility_outlined,
          renk: ButonRenk.ikincil,
          onTap: hazir ? () => _onizle(v, gun, hafta, ay, ayar) : null,
        ),
        if (!_mali && _aylik) ...[
          const SizedBox(height: 10),
          Buton(
            yazi: 'Drive\'a kaydet (Haftalık Faaliyet Raporları)',
            ikon: Icons.cloud_upload_outlined,
            renk: ButonRenk.ikincil,
            mesgul: _kaydediliyor,
            onTap: hazir ? () => _aylikDriveKaydet(v, ay!, ayar) : null,
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'Her ay için tek dosya tutulur; ay devam ederken tekrar kaydedilirse dosya güncellenir.',
              style: TextStyle(fontSize: 12, color: Renk.soluk),
            ),
          ),
        ],
        if (!_mali && _haftalik) ...[
          const SizedBox(height: 10),
          Buton(
            yazi: 'Drive\'a kaydet (Haftalık Faaliyet Raporları)',
            ikon: Icons.cloud_upload_outlined,
            renk: ButonRenk.ikincil,
            mesgul: _kaydediliyor,
            onTap: hazir ? () => _driveKaydet(v, hafta!, ayar) : null,
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'Bu haftanın raporu, yeni veri geldikçe Drive\'da otomatik güncellenir.',
              style: TextStyle(fontSize: 12, color: Renk.soluk),
            ),
          ),
          if (RaporArsivi.sonDurum != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
              child: Text('Son otomatik kayıt: ${RaporArsivi.sonDurum}',
                  style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            ),
        ],
        const SizedBox(height: 10),
        Buton(
          yazi: 'Paylaş (e-posta, WhatsApp…)',
          ikon: Icons.share_outlined,
          mesgul: _mesgul,
          onTap: hazir ? () => _paylas(v, gun, hafta, ay, ayar) : null,
        ),
      ],
    );
  }

  RaporTuru get _raporTuru =>
      _yillik ? RaporTuru.yillik : (_aylik ? RaporTuru.aylik : (_haftalik ? RaporTuru.haftalik : RaporTuru.gunluk));

  /// Tarım raporunun başlangıç günü (gün, hafta başı, ay başı ya da yıl başı).
  DateTime _tarimT(DateTime? gun, DateTime? hafta, DateTime? ay) =>
      _yillik ? _yilSecili! : (_aylik ? ay! : (_haftalik ? hafta! : gun!));

  Future<Uint8List> _olustur(RaporVerisi v, DateTime? gun, DateTime? hafta,
      DateTime? ay, RaporAyari a) async {
    if (_mali) {
      final m = _maliOz;
      if (m == null) throw StateError('Muhasebe Çiftlik Raporları verisi henüz alınmadı.');
      return _aylik ? maliAylikRaporPdf(m, _maliAySecili, a) : maliRaporPdf(m, a);
    }
    if (_tarim) {
      final t = _tarimT(gun, hafta, ay);
      final son = _yillik
          ? DateTime(t.year, 12, 31)
          : (_aylik ? DateTime(t.year, t.month + 1, 0) : (_haftalik ? t.add(const Duration(days: 6)) : t));
      final harita = await tarlaHaritaEki(v, raporSezonu(son));
      return tarimRaporPdf(v, _raporTuru, t, a, harita: harita);
    }
    if (_yillik) return yillikRaporPdf(v, _yilSecili!.year, a);
    if (_aylik) return aylikRaporPdf(v, ay!, a);
    return _haftalik
        ? haftalikRaporPdf(v, hafta!, a)
        : gunlukRaporPdf(v, gun!, a);
  }

  String _maliDonem = '';

  String get _maliEtiket => _aylik && _maliOz != null && _maliOz!.aylar.isNotEmpty
      ? '${raporAylari[_maliAySecili - 1]} ${_maliOz!.yil ?? ''}'.trim()
      : _maliDonem;

  String _dosyaAdi(DateTime? gun, DateTime? hafta, DateTime? ay) => _mali
      ? maliDosyaAdi(_maliEtiket)
      : _tarim
      ? tarimDosyaAdi(_raporTuru, _tarimT(gun, hafta, ay))
      : _yillik
      ? yillikRaporDosyaAdi(_yilSecili!.year)
      : _aylik
      ? aylikRaporDosyaAdi(ay!)
      : (_haftalik ? haftalikDosyaAdi(hafta!) : gunlukDosyaAdi(gun!));

  void _onizle(RaporVerisi v, DateTime? gun, DateTime? hafta, DateTime? ay,
      RaporAyari a) {
    final ad = _dosyaAdi(gun, hafta, ay);
    final baslik = _mali
        ? _maliEtiket
        : _yillik
        ? '${_yilSecili!.year} yılı'
        : _aylik
        ? ayEtiketi(ay!)
        : (_haftalik ? haftaEtiketi(hafta!) : tarihKisa(gun!));
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text('${_mali ? 'Mali' : (_tarim ? 'Tarım' : 'Hayvancılık')} · $baslik')),
        body: PdfPreview(
          build: (_) => _olustur(v, gun, hafta, ay, a),
          pdfFileName: ad,
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          allowPrinting: true,
          allowSharing: true,
        ),
      ),
    ));
  }

  Future<void> _driveKaydet(RaporVerisi v, DateTime hafta, RaporAyari a) async {
    try {
      final b = await _olustur(v, null, hafta, null, a);
      await _driveyeYaz(b, _dosyaAdi(null, hafta, null));
    } catch (e) {
      if (mounted) bildir(context, 'Rapor oluşturulamadı: $e');
    }
  }

  Future<void> _aylikDriveKaydet(RaporVerisi v, DateTime ay, RaporAyari a) async {
    try {
      final b = await _olustur(v, null, null, ay, a);
      await _driveyeYaz(b, _dosyaAdi(null, null, ay));
    } catch (e) {
      if (mounted) bildir(context, 'Rapor oluşturulamadı: $e');
    }
  }

  Future<void> _driveyeYaz(Uint8List b, String ad) async {
    if (_kaydediliyor) return;
    setState(() => _kaydediliyor = true);
    try {
      final m = await VeriDeposu.ben.raporuDriveKaydet(ad, b);
      if (mounted) bildir(context, m);
    } catch (e) {
      if (mounted) bildir(context, 'Drive\'a kaydedilemedi: $e');
    } finally {
      if (mounted) setState(() => _kaydediliyor = false);
    }
  }

  Future<void> _paylas(RaporVerisi v, DateTime? gun, DateTime? hafta,
      DateTime? ay, RaporAyari a) async {
    setState(() => _mesgul = true);
    try {
      final b = await _olustur(v, gun, hafta, ay, a);
      // Haftalık rapor paylaşılırken Drive'daki arşive de otomatik kaydedilir.
      if (!_mali && _haftalik) unawaited(_driveyeYaz(b, _dosyaAdi(gun, hafta, ay)));
      await Printing.sharePdf(bytes: b, filename: _dosyaAdi(gun, hafta, ay));
    } catch (e) {
      if (mounted) bildir(context, 'Rapor oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }
}
