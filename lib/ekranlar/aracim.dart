import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../bicim.dart';
import '../servis/arac_deposu.dart';
import '../tema.dart';
import '../veri/arac_takip.dart';
import 'bilesenler.dart';
import 'esk.dart' show tl;

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
String _ayAdi(DateTime a) => '${_aylar[a.month - 1]} ${a.year}';
String _saat(int dk) => '${(dk ~/ 60).toString().padLeft(2, '0')}:${(dk % 60).toString().padLeft(2, '0')}';

/// Aylık kullanım bildirimi metni (şirkete iletilecek özet; saatlik döküm içermez).
String aylikBildirim(DateTime ay, AracAyOzeti o) {
  final y = (o.ozelOran * 100).toStringAsFixed(1).replaceAll('.', ',');
  return 'Şirket Aracı Kullanım Bildirimi – ${_ayAdi(ay)}\n'
      'Toplam kullanım: ${sayi(o.toplamKm)} km\n'
      'Görev (mesai) kullanımı: ${sayi(o.mesaiKm)} km\n'
      'Özel kullanım: ${sayi(o.ozelKm)} km (%$y)\n'
      'Alınan akaryakıt: ${sayi(o.litre, ondalik: 1)} L, ${tl(o.yakitTutar)}\n'
      'Özel kullanıma düşen akaryakıt tutarı: ${tl(o.ozelYakitPayi)}';
}

/// Makine ve Bakım › Aracım: şirket aracının km ve akaryakıt kaydı; mesai / özel kullanım ayrımı.
class AracimEkran extends StatefulWidget {
  const AracimEkran({super.key});

  @override
  State<AracimEkran> createState() => _AracimEkranState();
}

class _AracimEkranState extends State<AracimEkran> {
  final d = AracDeposu.ben;
  DateTime ay = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    d.yukle();
  }

  Future<String?> _fotograf() async {
    final kaynak = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          if (!kIsWeb)
            ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Fotoğraf çek'),
                onTap: () => Navigator.pop(c, 'kamera')),
          if (!kIsWeb)
            ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galeriden seç'),
                onTap: () => Navigator.pop(c, 'galeri')),
          ListTile(
              leading: const Icon(Icons.edit_outlined), title: const Text('Elle gir'), onTap: () => Navigator.pop(c, 'elle')),
        ]),
      ),
    );
    if (kaynak == null) return null;
    if (kaynak == 'elle') return '';
    final f = await ImagePicker().pickImage(
        source: kaynak == 'kamera' ? ImageSource.camera : ImageSource.gallery, maxWidth: 2400, imageQuality: 90);
    if (f == null) return null;
    return fotograftanMetin(f.path);
  }

  Future<void> _kmEkle() async {
    final metin = await _fotograf();
    if (metin == null || !mounted) return;
    final aday = kmCoz(metin, onceki: d.sonKm);
    final k = await showDialog<KmKaydi>(
        context: context, builder: (_) => _KmDiyalog(km: aday, sonKm: d.sonKm, okundu: metin.isNotEmpty));
    if (k != null) await d.kmEkle(k);
  }

  Future<void> _yakitEkle() async {
    final metin = await _fotograf();
    if (metin == null || !mounted) return;
    final f = fisCoz(metin);
    final y = await showDialog<YakitKaydi>(
        context: context,
        builder: (_) => _YakitDiyalog(tarih: f.tarih, litre: f.litre, tutar: f.tutar, okundu: metin.isNotEmpty));
    if (y != null) await d.yakitEkle(y);
  }

  Future<void> _mesaiAyari() async {
    final m = await showDialog<MesaiAyari>(context: context, builder: (_) => _MesaiDiyalog(m: d.mesai));
    if (m != null) await d.mesaiAyarla(m);
  }

  Future<bool> _silOnay(String ne) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Kaydı sil'),
          content: Text('$ne silinsin mi?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: d,
        builder: (context, _) {
          final ozet = aylikOzet(d.km, d.yakit, d.mesai)[ayAnahtari(ay)] ?? AracAyOzeti();
          bool buAy(DateTime t) => t.year == ay.year && t.month == ay.month;
          final kmler = d.km.where((k) => buAy(k.zaman)).toList().reversed.toList();
          final fisler = d.yakit.where((y) => buAy(y.tarih)).toList().reversed.toList();
          final m = d.mesai;
          final cmt = m.cumartesi ? ', Cumartesi ${_saat(m.cmtBasla)}–${_saat(m.cmtBitir)}' : '';
          return Scaffold(
            appBar: AppBar(title: const Text('Aracım'), actions: [
              IconButton(tooltip: 'Mesai saatleri', onPressed: _mesaiAyari, icon: const Icon(Icons.schedule_outlined)),
              IconButton(
                tooltip: 'Aylık bildirimi paylaş',
                onPressed: ozet.toplamKm <= 0 && ozet.yakitTutar <= 0
                    ? null
                    : () => Share.share(aylikBildirim(ay, ozet), subject: 'Şirket Aracı Kullanım Bildirimi – ${_ayAdi(ay)}'),
                icon: const Icon(Icons.ios_share),
              ),
            ]),
            body: !d.yuklendi
                ? const Center(child: CircularProgressIndicator())
                : ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
                    Row(children: [
                      IconButton(
                          onPressed: () => setState(() => ay = DateTime(ay.year, ay.month - 1)),
                          icon: const Icon(Icons.chevron_left)),
                      Expanded(
                          child: Text(_ayAdi(ay),
                              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                      IconButton(
                          onPressed: () => setState(() => ay = DateTime(ay.year, ay.month + 1)),
                          icon: const Icon(Icons.chevron_right)),
                    ]),
                    GostergeIzgarasi(kartlar: [
                      GostergeKarti(
                          baslik: 'Görev (mesai) kullanımı', deger: '${sayi(ozet.mesaiKm)} km', ikon: Icons.work_outline),
                      GostergeKarti(
                          baslik: 'Özel kullanım',
                          deger: '${sayi(ozet.ozelKm)} km',
                          alt: '%${(ozet.ozelOran * 100).toStringAsFixed(1).replaceAll('.', ',')}',
                          ikon: Icons.person_outline,
                          renk: Renk.turuncu),
                      GostergeKarti(
                          baslik: 'Akaryakıt',
                          deger: tl(ozet.yakitTutar),
                          alt: '${sayi(ozet.litre, ondalik: 1)} L · ${ozet.tuketim100 == null ? '—' : '${sayi(ozet.tuketim100, ondalik: 1)} L/100 km'}',
                          ikon: Icons.local_gas_station_outlined,
                          renk: Renk.mavi),
                      GostergeKarti(
                          baslik: 'Özel kullanıma düşen akaryakıt',
                          deger: tl(ozet.ozelYakitPayi),
                          ikon: Icons.receipt_long_outlined,
                          renk: Renk.amber),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                          child: FilledButton.icon(
                              onPressed: _kmEkle, icon: const Icon(Icons.speed), label: const Text('Kilometre Fotoğrafı'))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: FilledButton.tonalIcon(
                              onPressed: _yakitEkle,
                              icon: const Icon(Icons.local_gas_station_outlined),
                              label: const Text('Akaryakıt Fişi'))),
                    ]),
                    const SizedBox(height: 12),
                    BilgiKutusu(
                        yazi: 'Mesai: hafta içi ${_saat(m.basla)}–${_saat(m.bitir)}$cmt (saat simgesinden değiştirilir). '
                            'İki km okuması arasındaki yol, bu saatlere denk gelen süre oranında görev, kalan süre oranında '
                            'özel kullanım sayılır. İşe varışta ve iş çıkışında birer fotoğraf yeterlidir.'),
                    if (kmler.isNotEmpty) const BolumBasligi('Kilometre okumaları'),
                    for (final k in kmler)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.speed, color: Renk.ana),
                        title: Text('${sayi(k.km.toDouble())} km'),
                        subtitle: Text(zamanBicim(k.zaman)),
                        trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Renk.soluk),
                            onPressed: () async {
                              if (await _silOnay('${zamanBicim(k.zaman)} tarihli km okuması')) await d.kmSil(k);
                            }),
                      ),
                    if (fisler.isNotEmpty) const BolumBasligi('Akaryakıt fişleri'),
                    for (final y in fisler)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.local_gas_station_outlined, color: Renk.mavi),
                        title: Text('${sayi(y.litre, ondalik: 2)} L · ${tl(y.tutar)}'),
                        subtitle: Text('${tarihKisa(y.tarih)} · ${sayi(y.birimFiyat, ondalik: 2)} TL/L'),
                        trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Renk.soluk),
                            onPressed: () async {
                              if (await _silOnay('${tarihKisa(y.tarih)} tarihli akaryakıt fişi')) await d.yakitSil(y);
                            }),
                      ),
                    const SizedBox(height: 8),
                    Text(
                        'Kayıtlar telefonda tutulur ve Drive\'ınızdaki "Aracım – Km ve Akaryakıt" dosyasına yedeklenir '
                        '(${d.drive == null ? 'eşitleniyor' : d.drive == 'tamam' ? 'güncel' : 'eşitlenemedi: ${d.drive}'}). '
                        'Fotoğraflar saklanmaz; plaka ve kart bilgisi kaydedilmez. Şirkete yalnızca aylık özet paylaşılır.',
                        style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                  ]),
          );
        },
      );
}

double? _sayiOku(String s) {
  final t = s.trim().replaceAll('.', '').replaceAll(',', '.');
  return double.tryParse(t);
}

class _KmDiyalog extends StatefulWidget {
  const _KmDiyalog({required this.km, required this.sonKm, required this.okundu});
  final int? km, sonKm;
  final bool okundu;

  @override
  State<_KmDiyalog> createState() => _KmDiyalogState();
}

class _KmDiyalogState extends State<_KmDiyalog> {
  late final c = TextEditingController(text: widget.km?.toString() ?? '');
  DateTime zaman = DateTime.now();

  Future<void> _zamanSec() async {
    final g = await showDatePicker(
        context: context, initialDate: zaman, firstDate: DateTime(2025), lastDate: DateTime.now().add(const Duration(days: 1)));
    if (g == null || !mounted) return;
    final s = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(zaman));
    if (s == null) return;
    setState(() => zaman = DateTime(g.year, g.month, g.day, s.hour, s.minute));
  }

  @override
  Widget build(BuildContext context) {
    final v = int.tryParse(c.text.replaceAll(RegExp(r'\D'), ''));
    final dusuk = v != null && widget.sonKm != null && v < widget.sonKm!;
    return AlertDialog(
      title: const Text('Kilometre okuması'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            widget.okundu
                ? (widget.km == null ? 'Fotoğraftan km okunamadı; lütfen girin.' : 'Fotoğraftan okunan değeri kontrol edin.')
                : 'Kilometreyi girin.',
            style: const TextStyle(color: Renk.soluk)),
        const SizedBox(height: 8),
        TextField(
          controller: c,
          keyboardType: TextInputType.number,
          autofocus: widget.km == null,
          decoration: InputDecoration(
              labelText: 'Kilometre',
              suffixText: 'km',
              errorText: dusuk ? 'Son okumadan (${sayi(widget.sonKm!.toDouble())} km) düşük' : null),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        TextButton.icon(onPressed: _zamanSec, icon: const Icon(Icons.event), label: Text(zamanBicim(zaman))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
            onPressed: v == null || v <= 0 ? null : () => Navigator.pop(context, KmKaydi(zaman: zaman, km: v)),
            child: const Text('Kaydet')),
      ],
    );
  }
}

class _YakitDiyalog extends StatefulWidget {
  const _YakitDiyalog({required this.tarih, required this.litre, required this.tutar, required this.okundu});
  final DateTime? tarih;
  final double? litre, tutar;
  final bool okundu;

  @override
  State<_YakitDiyalog> createState() => _YakitDiyalogState();
}

class _YakitDiyalogState extends State<_YakitDiyalog> {
  final _f = NumberFormat('0.##', 'tr_TR');
  late final l = TextEditingController(text: widget.litre == null ? '' : _f.format(widget.litre));
  late final t = TextEditingController(text: widget.tutar == null ? '' : _f.format(widget.tutar));
  late DateTime tarih = widget.tarih ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    final lv = _sayiOku(l.text), tv = _sayiOku(t.text);
    final eksik = widget.okundu && (widget.litre == null || widget.tutar == null || widget.tarih == null);
    return AlertDialog(
      title: const Text('Akaryakıt fişi'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
            widget.okundu
                ? (eksik ? 'Fişteki bazı değerler okunamadı; eksikleri girin.' : 'Fişten okunan değerleri kontrol edin.')
                : 'Fiş bilgilerini girin.',
            style: const TextStyle(color: Renk.soluk)),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () async {
            final g = await showDatePicker(
                context: context, initialDate: tarih, firstDate: DateTime(2025), lastDate: DateTime.now().add(const Duration(days: 1)));
            if (g != null) setState(() => tarih = g);
          },
          icon: const Icon(Icons.event),
          label: Text(tarihKisa(tarih)),
        ),
        TextField(
            controller: l,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Miktar', suffixText: 'L'),
            onChanged: (_) => setState(() {})),
        TextField(
            controller: t,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Toplam tutar', suffixText: 'TL'),
            onChanged: (_) => setState(() {})),
        if (lv != null && tv != null && lv > 0)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Litre fiyatı: ${sayi(tv / lv, ondalik: 2)} TL', style: const TextStyle(color: Renk.soluk))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
            onPressed: lv == null || tv == null || lv <= 0 || tv <= 0
                ? null
                : () => Navigator.pop(context, YakitKaydi(tarih: tarih, litre: lv, tutar: tv)),
            child: const Text('Kaydet')),
      ],
    );
  }
}

class _MesaiDiyalog extends StatefulWidget {
  const _MesaiDiyalog({required this.m});
  final MesaiAyari m;

  @override
  State<_MesaiDiyalog> createState() => _MesaiDiyalogState();
}

class _MesaiDiyalogState extends State<_MesaiDiyalog> {
  late int b = widget.m.basla, e = widget.m.bitir, cb = widget.m.cmtBasla, ce = widget.m.cmtBitir;
  late bool cmt = widget.m.cumartesi;

  Widget _saatSec(String ad, int dk, ValueChanged<int> ata) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(ad),
        trailing: Text(_saat(dk), style: const TextStyle(fontWeight: FontWeight.w700)),
        onTap: () async {
          final s = await showTimePicker(context: context, initialTime: TimeOfDay(hour: dk ~/ 60, minute: dk % 60));
          if (s != null) setState(() => ata(s.hour * 60 + s.minute));
        },
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Araç mesai saatleri'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          _saatSec('Hafta içi başlangıç', b, (v) => b = v),
          _saatSec('Hafta içi bitiş', e, (v) => e = v),
          SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Cumartesi mesai var'),
              value: cmt,
              onChanged: (v) => setState(() => cmt = v)),
          if (cmt) _saatSec('Cumartesi başlangıç', cb, (v) => cb = v),
          if (cmt) _saatSec('Cumartesi bitiş', ce, (v) => ce = v),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: e <= b || (cmt && ce <= cb)
                  ? null
                  : () => Navigator.pop(
                      context, MesaiAyari(basla: b, bitir: e, cumartesi: cmt, cmtBasla: cb, cmtBitir: ce)),
              child: const Text('Kaydet')),
        ],
      );
}
