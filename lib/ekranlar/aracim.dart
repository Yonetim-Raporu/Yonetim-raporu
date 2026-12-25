import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../bicim.dart';
import '../servis/arac_deposu.dart';
import '../tema.dart';
import '../veri/arac_takip.dart';
import '../veri/puantaj.dart';
import 'bilesenler.dart';

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
String _ayAdi(DateTime a) => '${_aylar[a.month - 1]} ${a.year}';

/// Tutarlar bordro ve fişle aynı görünsün diye kuruşuyla yazılır (yuvarlanmaz).
String _tl(double? v) => v == null ? '—' : '${sayi(v, ondalik: 2)} TL';

String _saat(DateTime bas, DateTime son) =>
    bas.year == son.year && bas.month == son.month && bas.day == son.day
        ? DateFormat('HH:mm').format(son)
        : zamanBicim(son);

const _gunler = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

/// Şirkete e-posta ile gönderilecek kullanım bildirimi: seçilen tarih aralığındaki görev zamanları
/// (puantajdan) ve km kayıtlarındaki mesai dışı görev / mesai içi acil özel kullanımlar. Ad ve plaka içermez.
({String konu, String metin}) kullanimBildirimi(
    DateTime bas, DateTime son, List<GorevZamani> calismalar, List<KmParcasi> parcalar,
    {List<DateTime> sirkette = const [], String seyahatler = ''}) {
  final aralik = '${tarihKisa(bas)}–${tarihKisa(son)}';
  String gun(DateTime t) => '${tarihKisa(t)} ${_gunler[t.weekday - 1]}';
  String surus(KmParcasi p) =>
      '- ${zamanBicim(p.basZaman)} – ${_saat(p.basZaman, p.sonZaman)}: ${sayi((p.son - p.bas).toDouble())} km';
  final g = parcalar.where((p) => !p.ozel).toList(), o = parcalar.where((p) => p.ozel).toList();
  final sey = [for (final x in seyahatler.split('\n')) if (x.trim().isNotEmpty) x.trim()];
  final bos = calismalar.isEmpty && g.isEmpty && sey.isEmpty;
  return (
    konu: 'Şirket Aracı Kullanım Bildirimi – $aralik',
    metin: [
      'Merhaba,',
      '',
      '$aralik dönemine ait şirket aracı kullanımıma ilişkin bilgiler aşağıdadır.',
      if (bos) ...[
        '',
        'Bu dönemde mesai saatleri dışında görev kapsamında kullanım bulunmamaktadır.',
      ],
      if (calismalar.isNotEmpty) ...[
        '',
        'Görev kapsamındaki çalışma zamanları (mesai saatleri dışı):',
        for (final c in calismalar) '- ${gun(c.tarih)}, ${c.aciklama}: ${c.bas}–${c.bit}',
      ],
      if (g.isNotEmpty) ...[
        '',
        'Mesai saatleri dışındaki görev sürüşleri:',
        for (final p in g) surus(p),
      ],
      if (sey.isNotEmpty) ...[
        '',
        'Görev seyahatleri:',
        for (final x in sey) '- $x',
      ],
      if (o.isNotEmpty) ...[
        '',
        'Mesai saatleri içindeki acil durum özel kullanımları:',
        for (final p in o) surus(p),
      ],
      if (sirkette.isNotEmpty) ...[
        '',
        'Aracın şirkette kaldığı (kullanılmadığı) günler:',
        for (final t in sirkette) '- ${gun(t)}',
      ],
      '',
      if (!bos)
        'Yukarıda belirtilen görev zamanlarındaki kullanımın özel kullanım kesintisinden düşülmesini rica ederim. '
            'Bu zamanlar dışındaki mesai saatleri dışı kullanımlar özel kullanımımdır.',
      '',
      'Saygılarımla,',
    ].join('\n'),
  );
}

/// Aracım: şirket aracının km ve akaryakıt kaydı; görev / özel kullanım ayrımı her km okumasında seçilir.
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
    d.puantajYukle(ay);
    d.baglantiYukle();
  }

  void _ayDegis(int fark) {
    setState(() => ay = DateTime(ay.year, ay.month + fark));
    d.puantajYukle(ay);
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
    try {
      final m = await fotograftanMetin(f.path);
      if (m.trim().isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Fotoğrafta yazı bulunamadı; değeri girin ya da daha yakından, net bir fotoğraf çekin.')));
      }
      return m.trim().isEmpty ? ' ' : m;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 8), content: Text('Fotoğraf okunamadı ($e). Değeri elle girin.')));
      }
      return '';
    }
  }

  Future<void> _kmEkle() async {
    final metin = await _fotograf();
    if (metin == null || !mounted) return;
    final aday = kmCoz(metin, onceki: d.sonKm);
    final k = await showDialog<KmKaydi>(
        context: context,
        builder: (_) => _KmDiyalog(km: aday, sonKm: d.sonKm, okundu: metin.isNotEmpty));
    if (k != null) await d.kmEkle(k);
  }

  Future<void> _yakitEkle() async {
    final metin = await _fotograf();
    if (metin == null || !mounted) return;
    final f = fisCoz(metin);
    final y = await showDialog<YakitKaydi>(
        context: context,
        builder: (_) => _YakitDiyalog(
            tarih: f.tarih, litre: f.litre, tutar: f.tutar, km: null, dolu: true, sonKm: d.sonKm, okundu: metin.isNotEmpty));
    if (y != null) await d.yakitEkle(y);
  }

  Future<void> _yakitDuzenle(YakitKaydi e) async {
    final y = await showDialog<YakitKaydi>(
        context: context,
        builder: (_) => _YakitDiyalog(
            tarih: e.tarih, litre: e.litre, tutar: e.tutar, km: e.km, dolu: e.dolu, sonKm: null, okundu: false, duzenle: true));
    if (y != null) await d.yakitGuncelle(e, y);
  }

  Future<void> _cezaEkle() async {
    final metin = await _fotograf();
    if (metin == null || !mounted) return;
    final f = cezaCoz(metin);
    final c = await showDialog<CezaKaydi>(
        context: context,
        builder: (_) => _CezaDiyalog(tarih: f.tarih, tutar: f.tutar, tur: f.tur, okundu: metin.isNotEmpty));
    if (c != null) await d.cezaEkle(c);
  }

  Future<void> _cezaDuzenle(CezaKaydi e) async {
    final c = await showDialog<CezaKaydi>(context: context, builder: (_) => _CezaDiyalog(mevcut: e, okundu: false));
    if (c != null) await d.cezaGuncelle(e, c);
  }

  Future<void> _bordroGir() async {
    final b = await showDialog<BordroKesinti>(context: context, builder: (_) =>
            _BordroDiyalog(ay: ay, mevcut: d.bordroAy, donem: (a) => bordroDonemi(a, kayitlar: d.bordro)));
    if (b == null) return;
    await d.bordroYaz(b);
    // Karşılaştırma kartı görünsün diye ekran, kesintinin girildiği aya geçer.
    final p = b.ay.split('-');
    if (mounted) setState(() => ay = DateTime(int.parse(p[0]), int.parse(p[1])));
  }

  Future<void> _ayarlar() async {
    final f = NumberFormat('0.####', 'tr_TR');
    String m(double? v) => v == null ? '' : f.format(v);
    final c = TextEditingController(text: m(d.kmFiyat)),
        t = TextEditingController(text: m(d.teslimKm)),
        h = TextEditingController(text: m(d.depoHacmi));
    InputDecoration dk(String l, String s, String y) => InputDecoration(labelText: l, suffixText: s, helperText: y);
    final kaydet = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Araç ayarları'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: c,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: dk('Özel kullanım birim fiyatı', 'TL/km', 'Şirketin km başı kesinti tutarı')),
            TextField(
                controller: t,
                keyboardType: TextInputType.number,
                decoration: dk('Teslim kilometresi', 'km', 'Araç teslim alındığında göstergedeki km')),
            TextField(
                controller: h,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: dk('Depo hacmi', 'L', 'Genel ortalamanın sapma payı için')),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bluetooth_drive_outlined),
              title: const Text('Şirket aracı bağlantısı'),
              subtitle: Text(d.baglantiAdi == null
                  ? 'Seçilmedi'
                  : '${d.baglantiAdi} · ${d.baglantilar.length} kullanım kaydı'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                Navigator.pop(ctx);
                await _aracBaglantisiSec();
              },
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (kaydet == true) await d.ayarYaz(fiyat: _sayiOku(c.text), teslim: _sayiOku(t.text), depo: _sayiOku(h.text));
  }

  /// Tarih aralığı seçilir (şirketin gönderdiği kullanım dönemi); puantaj ve km kayıtlarından bildirim hazırlanır.
  Future<void> _bildirimHazirla() async {
    final aralik = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 31)),
      initialDateRange: () {
        final a = aktifDonem(DateTime.now(), kayitlar: d.bordro);
        final son = a.bit.subtract(const Duration(days: 1));
        final bugun = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
        return DateTimeRange(start: a.bas, end: son.isAfter(bugun) ? bugun : son);
      }(),
      helpText: 'Bildirim dönemi (şirketin kesinti dönemi)',
      saveText: 'Hazırla',
    );
    if (aralik == null || !mounted) return;
    final bas = aralik.start, son = aralik.end;
    for (var a = DateTime(bas.year, bas.month); !a.isAfter(son); a = DateTime(a.year, a.month + 1)) {
      await d.puantajYukle(a);
    }
    bool icinde(DateTime t) => !t.isBefore(bas) && t.isBefore(DateTime(son.year, son.month, son.day + 1));
    final gunler = [
      for (var g = bas; !g.isAfter(son); g = DateTime(g.year, g.month, g.day + 1)) d.puantajGunu(g)
    ].whereType<PuantajGunu>();
    final sirkette = [
      for (var g = bas; !g.isAfter(son); g = DateTime(g.year, g.month, g.day + 1))
        if (d.sirkette.contains(gunAnahtari(g))) g
    ];
    final seyahat = TextEditingController();
    ({String konu, String metin}) hazirla() => kullanimBildirimi(bas, son, bildirilecekCalismalar(gunler), [
          ...bildirilecekGorevler(d.km, d.yakit, puantaj: d.puantajGunu).where((p) => icinde(p.basZaman)),
          for (final x in surusOzeti(d.surus.where((x) => icinde(x.bas)), puantaj: d.puantajGunu).bildirilecek)
            KmParcasi(0, x.km.round(), x.bas, x.bit, false),
        ], sirkette: sirkette, seyahatler: seyahat.text);
    var b = hazirla();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, yenile) => AlertDialog(
        title: Text(b.konu, style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
              controller: seyahat,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                  labelText: 'Görev seyahatleri (isteğe bağlı)',
                  helperText: 'Her satıra tarih ve güzergâh; EBA onayları İdari İşler\'e ulaşmadığı için yazılır'),
              onChanged: (_) => yenile(() => b = hazirla())),
          const SizedBox(height: 12),
          SelectableText(b.metin),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat')),
          FilledButton.icon(
              onPressed: () {
                Navigator.pop(c);
                Share.share(b.metin, subject: b.konu);
                d.bildirimKaydet(aktifDonem(son, kayitlar: d.bordro).ay);
              },
              icon: const Icon(Icons.send_outlined),
              label: const Text('E-postayla gönder')),
        ],
      )),
    );
  }

  /// Aracın şirkette bırakıldığı (kullanılmadığı) günler: bildirime eklenir.
  Future<void> _sirketteEkle() async {
    final a = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2025),
        lastDate: DateTime.now().add(const Duration(days: 60)),
        helpText: 'Aracın şirkette kaldığı günler');
    if (a == null) return;
    await d.sirketteYaz(a.start, a.end);
  }

  /// Telefonla eşleşmiş Bluetooth cihazlarından şirket aracı seçilir (Android Auto da aynı bağlantıyı kullanır).
  Future<void> _aracBaglantisiSec() async {
    List<({String ad, String adres})> l;
    try {
      l = await d.eslesmisCihazlar();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Bluetooth izni gerekli. İzni verdikten sonra yeniden deneyin.')));
      }
      return;
    }
    if (!mounted) return;
    final secim = await showDialog<({String ad, String adres})?>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Şirket aracını seçin'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
                'Telefon bu araca bağlandığında yalnızca bağlanma ve ayrılma saati kaydedilir; konum kaydedilmez.',
                style: TextStyle(fontSize: 12, color: Renk.soluk)),
          ),
          for (final x in l)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(c, x),
                child: Text(x.ad, style: TextStyle(fontWeight: x.ad == d.baglantiAdi ? FontWeight.w700 : null))),
          if (l.isEmpty)
            const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Eşleşmiş Bluetooth cihazı bulunamadı. Önce telefonu araca Bluetooth ile bağlayın.')),
          if (d.baglantiAdi != null)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(c, (ad: '', adres: '')),
                child: const Text('Seçimi kaldır', style: TextStyle(color: Renk.kirmizi))),
        ],
      ),
    );
    if (secim == null) return;
    await d.aracSec(secim.adres.isEmpty ? null : secim);
  }

  /// Google Haritalar Zaman Çizelgesi dışa aktarım dosyasından sürüşler (yalnızca saat ve mesafe okunur).
  Future<void> _surusAktar() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
    final bayt = r?.files.single.bytes;
    if (bayt == null || !mounted) return;
    List<Surus> l;
    try {
      l = zamanCizelgesiOku(utf8.decode(bayt));
    } catch (_) {
      l = const [];
    }
    if (l.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Dosyada araçla yapılmış yolculuk bulunamadı. Zaman Çizelgesi dışa aktarım dosyasını seçin.')));
      }
      return;
    }
    final yeni = await d.surusAktar(l);
    if (!mounted) return;
    await _surusListesi(yeni.where((x) => ayAnahtari(x.bas) == ayAnahtari(ay)).toList(),
        baslik: '${yeni.length} yolculuk alındı');
  }

  /// Ayın yolculukları; dokunarak "şirket aracı değil" olarak işaretlenir.
  Future<void> _surusListesi(List<Surus> l, {String? baslik}) async {
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, yenile) => AlertDialog(
          title: Text(baslik ?? '${_ayAdi(ay)} yolculukları'),
          content: SizedBox(
            width: double.maxFinite,
            height: MediaQuery.of(c).size.height * .6,
            child: Column(children: [
              Text(
                  d.baglantiAdi == null
                      ? 'Şirket aracıyla yapılmayan yolculukların işaretini kaldırın.'
                      : 'Araç bağlantısı olan günlerde şirket aracı kendiliğinden ayrıldı; diğer günleri kontrol edin.',
                  style: const TextStyle(fontSize: 12, color: Renk.soluk)),
              Expanded(
                child: ListView(children: [
                  for (final x in l)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: d.surus.firstWhere((s) => s.anahtar == x.anahtar, orElse: () => x).sirket,
                      onChanged: (v) async {
                        await d.surusIsaretle(x, v ?? true);
                        yenile(() {});
                      },
                      title: Text('${zamanBicim(x.bas)} – ${_saat(x.bas, x.bit)}'),
                      secondary: Text('${sayi(x.km, ondalik: 1)} km'),
                    ),
                ]),
              ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
        ),
      ),
    );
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
          final ozet = aylikOzet(d.km, d.yakit)[ayAnahtari(ay)] ?? AracAyOzeti();
          bool buAy(DateTime t) => t.year == ay.year && t.month == ay.month;
          final kmler = d.km.where((k) => buAy(k.zaman)).toList().reversed.toList();
          final fisler = d.yakit.where((y) => buAy(y.tarih)).toList().reversed.toList();
          final donemler = {for (final x in yakitAraliklari(d.km, d.yakit)) x.son: x};
          final bugun = DateTime.now();
          // Bu ayın cezaları ve önceki aylardan ödenmemiş olanlar.
          // Cezalar ödendiği / bordrodan kesildiği aya yazılır; ödenmemişler her ay listede kalır.
          final cezalar = d.ceza.where((c) => !c.odendi || buAy(c.odeme!)).toList().reversed.toList();
          final ayCeza = d.ceza
              .where((c) => c.odendi && buAy(c.odeme!))
              .fold<double>(0, (t, c) => t + c.odenecek(bugun));
          final bekleyen = d.ceza.where((c) => !c.odendi).toList();
          final bildir = bildirilecekGorevler(d.km, d.yakit, puantaj: d.puantajGunu)
              .where((p) => buAy(p.basZaman))
              .toList();
          final bordro = d.bordroAy(ayAnahtari(ay));
          final genel = d.teslimKm == null || d.guncelKm == null
              ? null
              : genelOrtalama(d.yakit,
                  teslimKm: d.teslimKm!, guncelKm: d.guncelKm!, guncelZaman: d.guncelZaman, depo: d.depoHacmi);
          // Km okuması olmayan aylarda: toplam kullanım akaryakıttan (genel ortalama ile) tahmin edilir; özel kullanım
          // şirketin bordro kesintisinden (kesinti ÷ birim fiyat), yoksa kesintili ayların özel kullanım oranından.
          final ozetler = aylikOzet(d.km, d.yakit);
          double? tahminiToplam(String a) {
            final l = ozetler[a]?.litre ?? 0;
            return genel == null || l <= 0 ? null : l / genel.ortalama * 100;
          }

          double? sirketOzel(String a) {
            final b = d.bordroAy(a), f = b?.kmFiyat ?? d.kmFiyat;
            return b == null || f == null || f <= 0 || b.yakit <= 0 ? null : b.yakit / f;
          }

          final oranlar = [
            for (final b in d.bordro)
              if (sirketOzel(b.ay) != null && (tahminiToplam(b.ay) ?? 0) > 0) sirketOzel(b.ay)! / tahminiToplam(b.ay)!
          ];
          final ortOran = oranlar.isEmpty ? null : oranlar.reduce((a, b) => a + b) / oranlar.length;
          final kayitsiz = ozet.toplamKm <= 0 ? tahminiToplam(ayAnahtari(ay)) : null;
          final tOzel = kayitsiz == null
              ? null
              : sirketOzel(ayAnahtari(ay)) ?? (ortOran == null ? null : kayitsiz * ortOran);
          final tGorev = tOzel == null ? null : (kayitsiz! - tOzel).clamp(0, kayitsiz).toDouble();
          final sirketKaydi = kayitsiz != null && sirketOzel(ayAnahtari(ay)) != null;
          // Zaman Çizelgesi sürüşleri (şirket aracı) varsa ay kartları bunlardan hesaplanır.
          final aySurus = d.surus.where((x) => buAy(x.bas)).toList();
          final aySirkette = [
            for (final k in d.sirkette.toList()..sort())
              if (DateTime.tryParse(k) != null && buAy(DateTime.parse(k))) DateTime.parse(k)
          ];
          // Şirketin kesinti e-postası dönem bitiminin ertesi günü gelir ve bildirim o gün yapılmalıdır:
          // dönem sonuna 3 gün kala ve bittiği gün uyarı gösterilir.
          final aktif = aktifDonem(bugun, kayitlar: d.bordro);
          final kalan = aktif.bit.difference(DateTime(bugun.year, bugun.month, bugun.day)).inDays;
          final bildirimZamani = kalan <= 3
              ? 'Kesinti dönemi ${tarihKisa(aktif.bas)}–${tarihKisa(aktif.bit.subtract(const Duration(days: 1)))}. '
                  'Mesai dışı görev, hafta sonu, tatil, seyahat ve aracın şirkette kaldığı günler şirketin e-postası '
                  'geldiği gün bildirilmezse özel kullanım sayılır.'
              : null;
          final so = surusOzeti(aySurus, puantaj: d.puantajGunu);
          final surusVar = so.gorev + so.ozel > 0;
          // Bordro döneminde kendi kaydındaki özel km ile şirketin uyguladığı birim fiyat.
          final donem = bordro == null ? null : bordroDonemi(bordro.ay, kayitlar: d.bordro);
          final donemOzel = donem == null
              ? 0.0
              : surusOzeti(d.surus.where((x) => !x.bas.isBefore(donem.bas) && x.bas.isBefore(donem.bit)),
                      puantaj: d.puantajGunu)
                  .ozel;
          final fiiliFiyat = bordro != null && bordro.yakit > 0 && donemOzel > 0 ? bordro.yakit / donemOzel : null;
          final beklenenFiyat = bordro?.kmFiyat ?? d.kmFiyat;
          // Puantaj karşılaştırması: ayın çalışma ve izin / tatil günleri.
          final gunler = [
            for (var g = DateTime(ay.year, ay.month); g.month == ay.month; g = DateTime(g.year, g.month, g.day + 1))
              d.puantajGunu(g)
          ].whereType<PuantajGunu>().toList();
          final calisma = gunler.where((g) => calismaDurumlari.contains(g.durum)).length;
          final disi = gunler.where((g) => g.durum.isNotEmpty && !calismaDurumlari.contains(g.durum)).length;
          final ayCalisma = bildirilecekCalismalar(gunler);
          final kiyas = bordro == null
              ? null
              : BordroKiyas(ozet, bordro,
                  tuketim100: ozet.tuketim100 ?? genelTuketim(d.km, d.yakit),
                  litreFiyati: ortalamaLitreFiyati(d.yakit),
                  kmFiyat: bordro.kmFiyat ?? d.kmFiyat,
                  cezaKayitli: d.ceza
                      .where((c) => c.bordro && c.odeme != null && buAy(c.odeme!))
                      .fold<double>(0, (t, c) => t + c.odenecek(bugun)));
          return Scaffold(
            appBar: AppBar(title: const Text('Aracım'), actions: [
              IconButton(tooltip: 'Araç ayarları', onPressed: _ayarlar, icon: const Icon(Icons.tune)),
              IconButton(
                tooltip: 'Kullanım bildirimi hazırla',
                onPressed: _bildirimHazirla,
                icon: const Icon(Icons.forward_to_inbox_outlined),
              ),
            ]),
            body: !d.yuklendi
                ? const Center(child: CircularProgressIndicator())
                : ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
                    if (bildirimZamani != null)
                      Card(
                        color: Renk.amber.withValues(alpha: .12),
                        child: ListTile(
                          leading: const Icon(Icons.notification_important_outlined, color: Renk.amber),
                          title: const Text('Kullanım bildirimi zamanı'),
                          subtitle: Text(bildirimZamani),
                          trailing: TextButton(onPressed: _bildirimHazirla, child: const Text('Hazırla')),
                        ),
                      ),
                    Row(children: [
                      IconButton(
                          onPressed: () => _ayDegis(-1),
                          icon: const Icon(Icons.chevron_left)),
                      Expanded(
                          child: Text(_ayAdi(ay),
                              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                      IconButton(
                          onPressed: () => _ayDegis(1),
                          icon: const Icon(Icons.chevron_right)),
                    ]),
                    GostergeIzgarasi(kartlar: [
                      GostergeKarti(
                          baslik: 'Görev kullanımı',
                          deger: surusVar
                              ? '${sayi(so.gorev)} km'
                              : '${tGorev == null ? '' : '≈ '}${sayi(tGorev ?? ozet.mesaiKm)} km',
                          alt: surusVar
                              ? 'Sürüş kaydı (${aySurus.where((x) => x.sirket).length} yolculuk)'
                              : tGorev == null
                                  ? null
                                  : 'Tahmini (akaryakıt ve ortalama tüketimden)',
                          ikon: Icons.work_outline),
                      GostergeKarti(
                          baslik: 'Özel kullanım',
                          deger: surusVar
                              ? '${sayi(so.ozel)} km'
                              : '${tOzel == null || sirketKaydi ? '' : '≈ '}${sayi(tOzel ?? ozet.ozelKm)} km',
                          alt: surusVar
                              ? 'Sürüş kaydı · %${(so.ozel / (so.gorev + so.ozel) * 100).toStringAsFixed(1).replaceAll('.', ',')}'
                              : tOzel == null
                              ? '%${(ozet.ozelOran * 100).toStringAsFixed(1).replaceAll('.', ',')}'
                              : '${sirketKaydi ? 'Şirket kaydı (bordro)' : 'Tahmini'} · '
                                  '%${(tOzel / kayitsiz! * 100).toStringAsFixed(1).replaceAll('.', ',')}',
                          ikon: Icons.person_outline,
                          renk: Renk.turuncu),
                      GostergeKarti(
                          baslik: 'Akaryakıt',
                          deger: _tl(ozet.yakitTutar),
                          alt: '${sayi(ozet.litre, ondalik: 2)} L · ${ozet.tuketim100 == null ? '—' : '${sayi(ozet.tuketim100, ondalik: 1)} L/100 km'}',
                          ikon: Icons.local_gas_station_outlined,
                          renk: Renk.mavi),
                      GostergeKarti(
                          baslik: 'Özel kullanıma düşen akaryakıt',
                          deger: bordro != null && bordro.yakit > 0
                              ? _tl(bordro.yakit)
                              : tOzel != null && d.kmFiyat != null
                                  ? '≈ ${_tl(tOzel * d.kmFiyat!)}'
                                  : _tl(ozet.ozelYakitPayi),
                          alt: bordro != null && bordro.yakit > 0
                              ? 'Bordro kesintisi'
                              : tOzel != null && d.kmFiyat != null
                                  ? 'Tahmini kesinti (≈ ${sayi(tOzel)} km × ${sayi(d.kmFiyat, ondalik: 2)} TL); bordro gelince kesinleşir'
                                  : 'Uygulama hesabı',
                          ikon: Icons.receipt_long_outlined,
                          renk: Renk.amber),
                      GostergeKarti(
                          baslik: 'Teslimden bu yana ortalama',
                          deger: genel == null ? '—' : '${sayi(genel.ortalama, ondalik: 1)} L/100 km',
                          alt: genel == null
                              ? (d.teslimKm == null ? 'Ayarlardan teslim km girin' : 'Km ve akaryakıt kaydı bekleniyor')
                              : '${sayi((d.guncelKm! - d.teslimKm!).toDouble())} km'
                                  '${genel.sapma > 0 ? ' · ±${sayi(genel.sapma, ondalik: 1)}' : ''}',
                          ikon: Icons.speed_outlined,
                          renk: Renk.mavi),
                      GostergeKarti(
                          baslik: 'Bu ay ödenen trafik cezası',
                          deger: _tl(ayCeza),
                          alt: bekleyen.isEmpty
                              ? 'Bekleyen ödeme yok'
                              : 'Bekleyen: ${bekleyen.length} adet · ${_tl(bekleyen.fold<double>(0, (t, c) => t + c.odenecek(bugun)))}',
                          ikon: Icons.gavel_outlined,
                          renk: Renk.kirmizi),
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
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: _cezaEkle, icon: const Icon(Icons.gavel_outlined), label: const Text('Trafik Cezası'))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: _bordroGir,
                              icon: const Icon(Icons.request_quote_outlined),
                              label: const Text('Bordro Kesintisi'))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: _surusAktar,
                              icon: const Icon(Icons.route_outlined),
                              label: const Text('Zaman Çizelgesi'))),
                      if (aySurus.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Expanded(
                            child: OutlinedButton.icon(
                                onPressed: () => _surusListesi(aySurus),
                                icon: const Icon(Icons.list_alt_outlined),
                                label: Text('Yolculuklar (${aySurus.length})'))),
                      ],
                    ]),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                        onPressed: _sirketteEkle,
                        icon: const Icon(Icons.local_parking_outlined),
                        label: const Text('Araç Şirkette Kaldı')),
                    if (aySirkette.isNotEmpty)
                      Wrap(spacing: 6, children: [
                        for (final g in aySirkette)
                          InputChip(
                            label: Text('${tarihKisa(g)} şirkette'),
                            onDeleted: () => d.sirketteYaz(g, g, kaldir: true),
                          ),
                      ]),
                    if (gunler.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                            'Puantaj: $calisma çalışma günü · $disi izin / tatil günü. Çalışma saatleri (mesai ve '
                            'puantajdaki giriş–çıkış) görev, izin ve tatil günleri özel kullanım olarak değerlendirilir.',
                            style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                      ),
                    if (bildir.isNotEmpty || ayCalisma.isNotEmpty || so.bildirilecek.isNotEmpty) ...[
                      Row(children: [
                        const Expanded(child: BolumBasligi('Şirkete bildirilecek kullanımlar')),
                        IconButton(
                            tooltip: 'Kullanım bildirimi hazırla',
                            icon: const Icon(Icons.forward_to_inbox_outlined),
                            onPressed: _bildirimHazirla),
                      ]),
                      for (final c in ayCalisma)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event_available_outlined, color: Renk.ana),
                          title: Text('${tarihKisa(c.tarih)} · ${c.bas}–${c.bit}'),
                          subtitle: Text('${c.aciklama} (puantaj)'),
                        ),
                      for (final x in so.bildirilecek)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.route_outlined, color: Renk.turuncu),
                          title: Text('${zamanBicim(x.bas)} – ${_saat(x.bas, x.bit)}'),
                          subtitle: const Text('Mesai dışı görev yolculuğu (Zaman Çizelgesi)'),
                          trailing: Text('${sayi(x.km, ondalik: 1)} km', style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      for (final p in bildir)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(p.ozel ? Icons.emergency_outlined : Icons.work_history_outlined,
                              color: p.ozel ? Renk.kirmizi : Renk.turuncu),
                          title: Text('${zamanBicim(p.basZaman)} – ${_saat(p.basZaman, p.sonZaman)}'),
                          subtitle: Text(p.ozel ? 'Mesai içi acil durum özel kullanımı' : 'Mesai dışı görev kullanımı'),
                          trailing: Text('${sayi((p.son - p.bas).toDouble())} km',
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      const Text('Mesai dışında (06:00–19:30 dışı, hafta sonu, izin ve tatil) yapılan görev kullanımları '
                          'bildirilmezse özel sayılır; mesai içindeki özel kullanım yalnızca acil durumda yapılır ve bildirilir.',
                          style: TextStyle(fontSize: 12, color: Renk.soluk)),
                    ],
                    if (kiyas != null) ...[
                      const BolumBasligi('Bordro karşılaştırması'),
                      _BordroKarti(k: kiyas),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                            d.bildirimler[bordro!.ay] == null
                                ? 'Bu dönem için kullanım bildirimi kaydı yok.'
                                : 'Kullanım bildirimi ${tarihKisa(DateTime.parse(d.bildirimler[bordro.ay]!))} tarihinde hazırlandı. '
                                    'Şirketin kullanım raporunda bildirilen görev saatlerindeki sürüşlerin özel kullanım olarak '
                                    'yer almadığını kontrol edin; yer alıyorsa düzeltme isteyin.',
                            style: TextStyle(
                                fontSize: 12, color: d.bildirimler[bordro.ay] == null ? Renk.turuncu : Renk.soluk)),
                      ),
                      if (fiiliFiyat != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                              'Kendi kaydına göre (${tarihKisa(donem!.bas)}–${tarihKisa(donem.bit.subtract(const Duration(days: 1)))}): '
                              '${sayi(donemOzel, ondalik: 1)} km özel kullanım → ${sayi(fiiliFiyat, ondalik: 2)} TL/km.'
                              '${beklenenFiyat != null && (fiiliFiyat - beklenenFiyat).abs() / beklenenFiyat > 0.05 ? ' Birim fiyat (${sayi(beklenenFiyat, ondalik: 2)}) değişmiş ya da kayıt eksik olabilir.' : ''}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: beklenenFiyat != null &&
                                          (fiiliFiyat - beklenenFiyat).abs() / beklenenFiyat > 0.05
                                      ? Renk.kirmizi
                                      : Renk.soluk)),
                        ),
                    ],
                    const SizedBox(height: 12),
                    const BilgiKutusu(
                        yazi: 'Kilometreyi sıfırlamanız gerekmez; göstergedeki toplam km kullanılır. Her akaryakıt alımında fişi ve '
                            'toplam km\'yi girin; her ay bordrodaki yakıt ve trafik cezası kesintisini girin. Mesai dışında '
                            'görev için kullandığınızda çıkışta ve dönüşte göstergeyi "Görev" olarak kaydedin. Şirketin '
                            'kesintisini denetlemek istediğiniz ayda mesai başı ve sonu okumaları yeterlidir.'),
                    if (kmler.isNotEmpty) const BolumBasligi('Kilometre okumaları'),
                    for (final k in kmler)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(k.ozel ? Icons.person_outline : Icons.work_outline, color: k.ozel ? Renk.turuncu : Renk.ana),
                        title: Text('${sayi(k.km.toDouble())} km · sonrası ${k.ozel ? 'Özel' : 'Görev'}'),
                        subtitle: Text(zamanBicim(k.zaman)),
                        trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Renk.soluk),
                            onPressed: () async {
                              if (await _silOnay('${zamanBicim(k.zaman)} tarihli km okuması')) await d.kmSil(k);
                            }),
                      ),
                    if (fisler.isNotEmpty) const BolumBasligi('Akaryakıt alımları'),
                    for (final y in fisler)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.local_gas_station_outlined, color: Renk.mavi),
                        title: Text('${sayi(y.litre, ondalik: 2)} L · ${_tl(y.tutar)} · ${sayi(y.birimFiyat, ondalik: 2)} TL/L'),
                        subtitle: Text([
                          '${zamanBicim(y.tarih)} · ${y.km == null ? 'km girilmedi' : '${sayi(y.km!.toDouble())} km'}'
                              '${y.dolu ? ' · depo dolu' : ' · kısmi'}',
                          if (donemler[y] case final x?)
                            'Önceki dolumdan beri ${sayi(x.km.toDouble())} km · ${sayi(x.tuketim100, ondalik: 1)} L/100 km · '
                                '${sayi(x.kmMaliyet, ondalik: 2)} TL/km · görev ${sayi(x.gorevKm)} / özel ${sayi(x.ozelKm)} km',
                        ].join('\n'),
                            style: TextStyle(color: y.km == null ? Renk.kirmizi : Renk.soluk)),
                        onTap: () => _yakitDuzenle(y),
                        trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Renk.soluk),
                            onPressed: () async {
                              if (await _silOnay('${tarihKisa(y.tarih)} tarihli akaryakıt alımı')) await d.yakitSil(y);
                            }),
                      ),
                    if (cezalar.isNotEmpty) const BolumBasligi('Trafik cezaları'),
                    for (final c in cezalar)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.gavel_outlined, color: c.odendi ? Renk.soluk : Renk.kirmizi),
                        title: Text('${c.tur} · ${_tl(c.tutar)} · ${c.ozel ? 'Özel' : 'Görev'}'),
                        subtitle: Text(
                            '${tarihKisa(c.tarih)} · ${c.odendi ? '${c.bordro ? 'Bordrodan kesildi' : 'Ödendi'} ${tarihKisa(c.odeme!)} · ${_tl(c.odenecek(bugun))}' : _cezaDurum(c, bugun)}',
                            style: TextStyle(
                                color: c.odendi ? Renk.soluk : c.kalanGun(bugun) <= 5 ? Renk.kirmizi : Renk.turuncu)),
                        onTap: () => _cezaDuzenle(c),
                        trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Renk.soluk),
                            onPressed: () async {
                              if (await _silOnay('${tarihKisa(c.tarih)} tarihli trafik cezası')) await d.cezaSil(c);
                            }),
                      ),
                    const SizedBox(height: 8),
                    Text(
                        'Kayıtlar telefonda tutulur ve Drive\'ınızdaki "Aracım – Km ve Akaryakıt" dosyasına yedeklenir '
                        '(${d.drive == null ? 'eşitleniyor' : d.drive == 'tamam' ? 'güncel' : 'eşitlenemedi: ${d.drive}'}). '
                        'Fotoğraflar saklanmaz; plaka, kart, tutanak no ve sürücü bilgisi kaydedilmez. Şirkete yalnızca aylık özet '
                        'paylaşılır; trafik cezaları bu özete eklenmez.',
                        style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                  ]),
          );
        },
      );
}

String _cezaDurum(CezaKaydi c, DateTime bugun) {
  final k = c.kalanGun(bugun);
  return k >= 0
      ? 'Bekliyor · indirimli ${_tl(c.indirimli)} için son gün ${tarihKisa(c.indirimSon)} ($k gün)'
      : 'Bekliyor · indirim süresi geçti';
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
  final d = AracDeposu.ben;
  DateTime zaman = DateTime.now();
  // Varsayılan: kendi çalışma zamanın (şirket mesaisi 06:00–19:30 ve puantajdaki Giriş–Çıkış) görev; diğer saatler, hafta sonu, puantajdaki izin ve
  // resmî tatil özel. Kullanıcı değiştirirse zaman değişse de seçimi korunur.
  late bool ozel = _kural();
  bool elle = false;

  bool _kural() => !calismaZamani(zaman, gun: d.puantajGunu(zaman));

  /// Mesai saatlerinde özel kullanım yalnızca acil durumda yapılır ve şirkete bildirilir.
  bool get _mesaiIci => !_kural();

  @override
  void initState() {
    super.initState();
    d.puantajYukle(zaman).then((_) {
      if (mounted && !elle) setState(() => ozel = _kural());
    });
  }

  Future<void> _zamanSec() async {
    final g = await showDatePicker(
        context: context, initialDate: zaman, firstDate: DateTime(2025), lastDate: DateTime.now().add(const Duration(days: 1)));
    if (g == null || !mounted) return;
    final s = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(zaman));
    if (s == null) return;
    setState(() => zaman = DateTime(g.year, g.month, g.day, s.hour, s.minute));
    await d.puantajYukle(zaman);
    if (mounted && !elle) setState(() => ozel = _kural());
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
        const SizedBox(height: 4),
        const Text('Bu okumadan sonraki kullanım', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          segments: [
            const ButtonSegment(value: false, label: Text('Görev'), icon: Icon(Icons.work_outline)),
            ButtonSegment(
                value: true, label: Text(_mesaiIci ? 'Özel (acil)' : 'Özel'), icon: const Icon(Icons.person_outline)),
          ],
          selected: {ozel},
          onSelectionChanged: (s) => setState(() {
            ozel = s.first;
            elle = true;
          }),
        ),
        if (_mesaiIci && ozel)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Mesai saatlerinde özel kullanım yalnızca acil durumda yapılır ve şirkete bildirilmelidir.',
                style: TextStyle(fontSize: 12, color: Renk.kirmizi)),
          ),
        if (!ozel && mesaiDisi(zaman, gun: d.puantajGunu(zaman)))
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Mesai dışı görev kullanımı: şirkete bildirilmezse özel kullanım sayılır.',
                style: TextStyle(fontSize: 12, color: Renk.turuncu)),
          ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
            onPressed: v == null || v <= 0
                ? null
                : () => Navigator.pop(context, KmKaydi(zaman: zaman, km: v, ozel: ozel)),
            child: const Text('Kaydet')),
      ],
    );
  }
}

class _YakitDiyalog extends StatefulWidget {
  const _YakitDiyalog(
      {required this.tarih,
      required this.litre,
      required this.tutar,
      required this.km,
      required this.dolu,
      required this.sonKm,
      required this.okundu,
      this.duzenle = false});
  final DateTime? tarih;
  final double? litre, tutar;
  final int? km, sonKm;
  final bool dolu, okundu, duzenle;

  @override
  State<_YakitDiyalog> createState() => _YakitDiyalogState();
}

class _YakitDiyalogState extends State<_YakitDiyalog> {
  final _f = NumberFormat('0.##', 'tr_TR');
  late final l = TextEditingController(text: widget.litre == null ? '' : _f.format(widget.litre));
  late final t = TextEditingController(text: widget.tutar == null ? '' : _f.format(widget.tutar));
  late final k = TextEditingController(text: widget.km?.toString() ?? '');
  late DateTime tarih = widget.tarih ?? DateTime.now();
  late bool dolu = widget.dolu;

  Future<void> _zamanSec() async {
    final g = await showDatePicker(
        context: context, initialDate: tarih, firstDate: DateTime(2025), lastDate: DateTime.now().add(const Duration(days: 1)));
    if (g == null || !mounted) return;
    final s = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(tarih));
    setState(() => tarih = DateTime(g.year, g.month, g.day, s?.hour ?? tarih.hour, s?.minute ?? tarih.minute));
  }

  @override
  Widget build(BuildContext context) {
    final lv = _sayiOku(l.text), tv = _sayiOku(t.text);
    final kv = int.tryParse(k.text.replaceAll(RegExp(r'\D'), ''));
    final eksik = widget.okundu && (widget.litre == null || widget.tutar == null || widget.tarih == null);
    final dusuk = kv != null && widget.sonKm != null && kv < widget.sonKm!;
    return AlertDialog(
      title: Text(widget.duzenle ? 'Akaryakıt alımını düzenle' : 'Akaryakıt alımı'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!widget.duzenle)
            Text(
                widget.okundu
                    ? (eksik ? 'Fişteki bazı değerler okunamadı; eksikleri girin.' : 'Fişten okunan değerleri kontrol edin.')
                    : 'Fiş bilgilerini girin.',
                style: const TextStyle(color: Renk.soluk)),
          const SizedBox(height: 8),
          TextButton.icon(onPressed: _zamanSec, icon: const Icon(Icons.event), label: Text('Fiş tarihi: ${zamanBicim(tarih)}')),
          TextField(
              controller: k,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: 'Kilometre sayacı',
                  suffixText: 'km',
                  helperText: kv == null
                      ? 'Bilinmiyorsa boş bırakın; bu alımda tüketim hesaplanmaz'
                      : widget.sonKm == null
                          ? 'Göstergedeki toplam km'
                          : 'Son okuma: ${sayi(widget.sonKm!.toDouble())} km',
                  errorText: dusuk ? 'Son okumadan düşük' : null),
              onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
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
          SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Depo dolu'),
              subtitle: const Text('Tüketim iki "depo dolu" alım arasında hesaplanır'),
              value: dolu,
              onChanged: (v) => setState(() => dolu = v)),
          if (lv != null && tv != null && lv > 0)
            Text('Litre fiyatı: ${sayi(tv / lv, ondalik: 2)} TL', style: const TextStyle(color: Renk.soluk)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
            onPressed: lv == null || tv == null || lv <= 0 || tv <= 0 || (kv != null && kv <= 0)
                ? null
                : () => Navigator.pop(context, YakitKaydi(tarih: tarih, litre: lv, tutar: tv, km: kv, dolu: dolu)),
            child: const Text('Kaydet')),
      ],
    );
  }
}

class _CezaDiyalog extends StatefulWidget {
  const _CezaDiyalog({this.tarih, this.tutar, this.tur, this.mevcut, required this.okundu});
  final DateTime? tarih;
  final double? tutar;
  final String? tur;
  final CezaKaydi? mevcut;
  final bool okundu;

  @override
  State<_CezaDiyalog> createState() => _CezaDiyalogState();
}

class _CezaDiyalogState extends State<_CezaDiyalog> {
  final _f = NumberFormat('0.##', 'tr_TR');
  late final m = widget.mevcut;
  late final t = TextEditingController(text: (m?.tutar ?? widget.tutar) == null ? '' : _f.format(m?.tutar ?? widget.tutar));
  late DateTime tarih = m?.tarih ?? widget.tarih ?? DateTime.now();
  late DateTime teblig = m?.teblig ?? widget.tarih ?? DateTime.now();
  late String tur = m?.tur ?? widget.tur ?? 'Diğer';
  late bool ozel = m?.ozel ?? false;
  late DateTime? odeme = m?.odeme;
  late bool bordro = m?.bordro ?? false;
  late final o = TextEditingController(text: m?.odenen == null ? '' : _f.format(m!.odenen));

  Future<DateTime?> _gun(DateTime ilk) => showDatePicker(
      context: context, initialDate: ilk, firstDate: DateTime(2025), lastDate: DateTime.now().add(const Duration(days: 1)));

  @override
  Widget build(BuildContext context) {
    final tv = _sayiOku(t.text);
    final gecici = CezaKaydi(tarih: tarih, teblig: teblig, tur: tur, tutar: tv ?? 0);
    final eksik = widget.okundu && (widget.tarih == null || widget.tutar == null);
    return AlertDialog(
      title: Text(m == null ? 'Trafik cezası' : 'Trafik cezasını düzenle'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (m == null)
            Text(
                widget.okundu
                    ? (eksik ? 'Tutanaktaki bazı değerler okunamadı; eksikleri girin.' : 'Tutanaktan okunan değerleri kontrol edin.')
                    : 'Ceza bilgilerini girin.',
                style: const TextStyle(color: Renk.soluk)),
          TextButton.icon(
              onPressed: () async {
                final g = await _gun(tarih);
                if (g != null) setState(() => tarih = g);
              },
              icon: const Icon(Icons.event),
              label: Text('Ceza tarihi: ${tarihKisa(tarih)}')),
          TextButton.icon(
              onPressed: () async {
                final g = await _gun(teblig);
                if (g != null) setState(() => teblig = g);
              },
              icon: const Icon(Icons.mark_email_read_outlined),
              label: Text('Tebliğ tarihi: ${tarihKisa(teblig)}')),
          DropdownButtonFormField<String>(
              initialValue: tur,
              decoration: const InputDecoration(labelText: 'İhlal türü'),
              items: [for (final x in cezaTurleri) DropdownMenuItem(value: x, child: Text(x))],
              onChanged: (v) => setState(() => tur = v ?? tur)),
          TextField(
              controller: t,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                  labelText: 'Ceza tutarı',
                  suffixText: 'TL',
                  helperText: tv == null || tv <= 0
                      ? null
                      : 'İndirimli: ${_tl(gecici.indirimli)} · son gün ${tarihKisa(gecici.indirimSon)}'),
              onChanged: (_) => setState(() {})),
          const SizedBox(height: 12),
          const Text('Ceza alındığında kullanım', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Görev'), icon: Icon(Icons.work_outline)),
              ButtonSegment(value: true, label: Text('Özel'), icon: Icon(Icons.person_outline)),
            ],
            selected: {ozel},
            onSelectionChanged: (s) => setState(() => ozel = s.first),
          ),
          SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text('Ödendi'),
              subtitle: odeme == null
                  ? null
                  : Text('${bordro ? 'Kesildiği bordro tarihi' : 'Ödeme tarihi'}: ${tarihKisa(odeme!)} · ${_ayAdi(odeme!)}'),
              value: odeme != null,
              onChanged: (v) async {
                if (!v) return setState(() => odeme = null);
                final g = await _gun(DateTime.now());
                if (g != null) setState(() => odeme = g);
              }),
          if (odeme != null) ...[
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Şahsen ödendi')),
                ButtonSegment(value: true, label: Text('Bordrodan kesildi')),
              ],
              selected: {bordro},
              onSelectionChanged: (s) => setState(() => bordro = s.first),
            ),
            TextField(
                controller: o,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: bordro ? 'Bordrodan kesilen tutar' : 'Ödenen tutar',
                    suffixText: 'TL',
                    helperText: 'Boş bırakılırsa ${_tl(gecici.odenecek(odeme!))} kabul edilir'),
                onChanged: (_) => setState(() {})),
          ],
          const Text('İndirim: tebliğden itibaren bir ay içinde ödenirse %25.',
              style: TextStyle(fontSize: 12, color: Renk.soluk)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
            onPressed: tv == null || tv <= 0
                ? null
                : () => Navigator.pop(
                    context,
                    CezaKaydi(
                        tarih: tarih,
                        teblig: teblig,
                        tur: tur,
                        tutar: tv,
                        ozel: ozel,
                        odeme: odeme,
                        bordro: odeme != null && bordro,
                        odenen: odeme == null ? null : _sayiOku(o.text))),
            child: const Text('Kaydet')),
      ],
    );
  }
}

class _BordroKarti extends StatelessWidget {
  const _BordroKarti({required this.k});
  final BordroKiyas k;

  @override
  Widget build(BuildContext context) {
    String fark(double f) =>
        f.abs() < 1 ? 'uyumlu' : f > 0 ? '${_tl(f)} fazla kesilmiş' : '${_tl(-f)} eksik kesilmiş';
    Widget satir(String a, String b, {Color? renk}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(a, style: const TextStyle(color: Renk.soluk))),
            Text(b, style: TextStyle(fontWeight: FontWeight.w600, color: renk)),
          ]),
        );
    final y = k.yakitFark, c = k.cezaFark;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Özel kullanım (şirketin takip cihazı kaydı)', style: TextStyle(fontWeight: FontWeight.w700)),
          satir('Bordrodan kesilen akaryakıt', _tl(k.b.yakit)),
          satir('Karşılığı yakıt', k.ozelLitre == null ? 'litre fiyatı yok' : '≈ ${sayi(k.ozelLitre, ondalik: 2)} L'),
          satir(k.kmFiyat == null ? 'Özel kullanım' : 'Şirketin saydığı özel kullanım',
              k.ozelKm == null ? 'tüketim verisi yok' : '${k.kmFiyat == null ? '≈ ' : ''}${sayi(k.ozelKm)} km'),
          if (k.gorevKm != null) satir('Görev kullanımı (kalan)', '≈ ${sayi(k.gorevKm)} km'),
          if (k.kayitVar) ...[
            const Divider(),
            const Text('Kendi kaydınızla kontrol', style: TextStyle(fontWeight: FontWeight.w700)),
            if (k.beklenen != null) ...[
              satir('Kaydınızdaki özel kullanım', '${sayi(k.o.ozelKm)} km'),
              satir('Beklenen kesinti (özel km × birim fiyat)', _tl(k.beklenen!)),
            ] else
              satir('Uygulamaya göre özel kullanım', _tl(k.o.ozelYakitPayi)),
            satir('Fark', fark(y), renk: y.abs() < 1 ? Renk.ana : Renk.kirmizi),
          ],
          if (k.b.ceza > 0 || k.cezaKayitli > 0) ...[
            const Divider(),
            const Text('Trafik cezası', style: TextStyle(fontWeight: FontWeight.w700)),
            satir('Bordrodan kesilen', _tl(k.b.ceza)),
            satir('Kayıtlı cezalar (bordrodan)', _tl(k.cezaKayitli)),
            satir('Fark', fark(c), renk: c.abs() < 1 ? Renk.ana : Renk.kirmizi),
          ],
          const SizedBox(height: 4),
          const Text(
              'Mesai dışı kullanım, görev olarak bildirilmedikçe özel sayılır. Km tahmini: kesinti ÷ ortalama litre fiyatı '
              've ortalama tüketim.',
              style: TextStyle(fontSize: 11, color: Renk.soluk)),
        ]),
      ),
    );
  }
}

class _BordroDiyalog extends StatefulWidget {
  const _BordroDiyalog({required this.ay, required this.mevcut, required this.donem});
  final DateTime ay;
  final BordroKesinti? Function(String ay) mevcut;
  final ({DateTime bas, DateTime bit}) Function(String ay) donem;

  @override
  State<_BordroDiyalog> createState() => _BordroDiyalogState();
}

class _BordroDiyalogState extends State<_BordroDiyalog> {
  final _f = NumberFormat('0.##', 'tr_TR');
  late DateTime ay = widget.ay;
  final y = TextEditingController(), c = TextEditingController(), f = TextEditingController();
  late DateTime db, ds;

  @override
  void initState() {
    super.initState();
    _doldur();
  }

  /// Seçilen ayın kayıtlı kesintisini alanlara getirir.
  void _doldur() {
    final m = widget.mevcut(ayAnahtari(ay));
    y.text = (m?.yakit ?? 0) > 0 ? _f.format(m!.yakit) : '';
    c.text = (m?.ceza ?? 0) > 0 ? _f.format(m!.ceza) : '';
    f.text = m?.kmFiyat == null ? '' : _f.format(m!.kmFiyat);
    final d = widget.donem(ayAnahtari(ay));
    db = d.bas;
    ds = d.bit.subtract(const Duration(days: 1));
  }

  Future<void> _donemSec() async {
    final a = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2025),
        lastDate: DateTime(2030),
        initialDateRange: DateTimeRange(start: db, end: ds),
        helpText: 'Kesinti dönemi (şirketin e-postasındaki tarihler)');
    if (a != null) {
      setState(() {
        db = a.start;
        ds = a.end;
      });
    }
  }

  void _ay(int fark) => setState(() {
        ay = DateTime(ay.year, ay.month + fark);
        _doldur();
      });

  @override
  Widget build(BuildContext context) {
    final yv = _sayiOku(y.text) ?? 0, cv = _sayiOku(c.text) ?? 0;
    return AlertDialog(
      title: const Text('Bordro kesintisi'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          IconButton(onPressed: () => _ay(-1), icon: const Icon(Icons.chevron_left)),
          Expanded(
              child: Text('Bordro ayı: ${_ayAdi(ay)}',
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700))),
          IconButton(onPressed: () => _ay(1), icon: const Icon(Icons.chevron_right)),
        ]),
        const Text('Bordronun "Özel Kesintiler" bölümündeki araç kalemlerini girin. Maaş ve diğer kesintiler girilmez.',
            style: TextStyle(color: Renk.soluk)),
        TextField(
            controller: y,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Araç yakıt kesintisi', suffixText: 'TL'),
            onChanged: (_) => setState(() {})),
        TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Trafik cezası kesintisi', suffixText: 'TL'),
            onChanged: (_) => setState(() {})),
        TextField(
            controller: f,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Bu ayın birim fiyatı',
                suffixText: 'TL/km',
                helperText: 'Boş bırakılırsa genel ayardaki fiyat kullanılır'),
            onChanged: (_) => setState(() {})),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.date_range_outlined),
          title: Text('Kesinti dönemi: ${tarihKisa(db)}–${tarihKisa(ds)}'),
          subtitle: const Text('Şirketin kesinti e-postasındaki tarihler'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: _donemSec,
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
            onPressed: yv < 0 || cv < 0
                ? null
                : () => Navigator.pop(context, BordroKesinti(
                    ay: ayAnahtari(ay),
                    yakit: yv,
                    ceza: cv,
                    kmFiyat: (_sayiOku(f.text) ?? 0) > 0 ? _sayiOku(f.text) : null,
                    donemBas: db,
                    donemBit: ds)),
            child: const Text('Kaydet')),
      ],
    );
  }
}
