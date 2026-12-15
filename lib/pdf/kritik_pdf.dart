// Kritik Göstergeler Raporu – Haftalık (PDF). Rakamlar Kritik Göstergeler ekranıyla aynı hesaptan (KritikServisi) gelir.
// Yalnızca rapor sahibine özeldir. Amaç kişileri değerlendirmek değil, işleyişteki düzensizliği süreç düzeyinde bulmaktır.
// KVKK: tüm değerler çiftlik toplamıdır; kişi adı, küpe numarası, plaka yoktur.
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../bicim.dart';
import '../veri/kritik.dart';

const _ana = PdfColor.fromInt(0xFF1F7A4D);
const _cizgi = PdfColor.fromInt(0xFFD5DEE3);
const _soluk = PdfColor.fromInt(0xFF64748B);
const _yazi = PdfColor.fromInt(0xFF1E293B);
const _vurgu = PdfColor.fromInt(0xFFF1F5F4);
const _kirmizi = PdfColor.fromInt(0xFFB91C1C);

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// "7-13 Aralık 2026", "30 Kasım-6 Aralık 2026", "29 Aralık 2025-4 Ocak 2026"
String kritikHaftaMetni(DateTime pazartesi) {
  final p = DateTime(pazartesi.year, pazartesi.month, pazartesi.day), z = p.add(const Duration(days: 6));
  if (p.year != z.year) return '${p.day} ${_aylar[p.month - 1]} ${p.year}-${z.day} ${_aylar[z.month - 1]} ${z.year}';
  if (p.month != z.month) return '${p.day} ${_aylar[p.month - 1]}-${z.day} ${_aylar[z.month - 1]} ${z.year}';
  return '${p.day}-${z.day} ${_aylar[z.month - 1]} ${z.year}';
}

/// Drive'daki dosya adı (Claude'un önceki haftalarda oluşturduğu dokümanlarla aynı başlık düzeni).
String kritikDosyaAdi(DateTime pazartesi) => 'Kritik Göstergeler Raporu – ${kritikHaftaMetni(pazartesi)}.pdf';

String kritikDurumAdi(KDurum d) => switch (d) {
      KDurum.uyari => 'Uyarı',
      KDurum.izleniyor => 'İzleniyor',
      KDurum.hedefte => 'Hedefte',
      KDurum.veriYok => 'Veri yok',
    };

/// Haftanın özeti: uyarı düzeyindeki göstergeler ve kontroller (en fazla 5).
List<String> kritikOzet(KritikSonuc s) => [
      for (final g in s.gostergeler)
        if (g.durum == KDurum.uyari) '${g.ad}: ${g.deger}${g.alt.isEmpty ? '' : ' (${g.alt})'}',
      for (final k in s.kontroller)
        if (k.durum == KDurum.uyari) '${k.ad}: ${k.sonuc}',
    ].take(5).toList();

String _hedefMetni(KGosterge g) => g.hedef == null
    ? 'Hedef girilmedi; önceki dönem ortalamasıyla karşılaştırıldı.'
    : 'Hedef: ${sayi(g.hedef, ondalik: 1)} ${g.birim}'.trim();

Future<Uint8List> kritikRaporPdf(KritikSonuc s, DateTime pazartesi, DateTime hesap) async {
  final tema = pw.ThemeData.withFont(
    base: pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf')),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf')),
  );
  const kucuk = pw.TextStyle(fontSize: 8.5, color: _yazi);
  pw.Widget bolum(String b) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Text(b, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _ana)));
  pw.Widget metin(String t, {PdfColor renk = _yazi}) =>
      pw.Padding(padding: const pw.EdgeInsets.only(bottom: 3), child: pw.Text(t, style: pw.TextStyle(fontSize: 9, color: renk)));
  pw.Widget tablo(List<String> baslik, List<List<String>> satirlar, Map<int, pw.TableColumnWidth> genislik) => pw.TableHelper.fromTextArray(
        headers: baslik,
        data: satirlar,
        columnWidths: genislik,
        headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
        headerDecoration: const pw.BoxDecoration(color: _ana),
        cellStyle: kucuk,
        cellAlignment: pw.Alignment.topLeft,
        oddRowDecoration: const pw.BoxDecoration(color: _vurgu),
        border: pw.TableBorder.all(color: _cizgi, width: 0.5),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      );

  final ozet = kritikOzet(s);
  final bekleyen = [
    ...s.duzeltmeler,
    for (final g in s.gostergeler)
      if (g.durum == KDurum.uyari && g.yorum.isNotEmpty) '${g.ad}: ${g.yorum}',
  ];
  final kaynaklar = <String>{for (final g in s.gostergeler) g.kaynak}.where((k) => k.isNotEmpty).toList();

  final doc = pw.Document(title: kritikDosyaAdi(pazartesi).replaceAll('.pdf', ''));
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30, 28, 30, 28),
    theme: tema,
    footer: (c) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Text('Kritik Göstergeler Raporu · Yalnızca rapor sahibine özeldir', style: const pw.TextStyle(fontSize: 7.5, color: _soluk)),
      pw.Text('${c.pageNumber} / ${c.pagesCount}', style: const pw.TextStyle(fontSize: 7.5, color: _soluk)),
    ]),
    build: (c) => [
      pw.Text('Kritik Göstergeler Raporu – Haftalık', style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: _ana)),
      pw.SizedBox(height: 4),
      pw.Text('Hafta: ${kritikHaftaMetni(pazartesi)} · Yalnızca rapor sahibine özeldir', style: const pw.TextStyle(fontSize: 10, color: _yazi)),
      pw.Text('Hesaplama zamanı: ${zamanBicim(hesap)} · Kaynak: Yönetim Raporu › Kritik Göstergeler',
          style: const pw.TextStyle(fontSize: 8.5, color: _soluk)),
      bolum('Haftanın özeti'),
      if (ozet.isEmpty)
        metin('Uyarı düzeyinde gösterge ya da kontrol bulunmamaktadır.')
      else
        for (var i = 0; i < ozet.length; i++) metin('${i + 1}. ${ozet[i]}', renk: _kirmizi),
      bolum('Göstergeler'),
      tablo(
        ['Gösterge', 'Değer', 'Durum', 'Açıklama'],
        [
          for (final g in s.gostergeler)
            [g.ad, g.deger, kritikDurumAdi(g.durum), [g.alt, _hedefMetni(g)].where((x) => x.isNotEmpty).join(' · ')],
        ],
        const {0: pw.FlexColumnWidth(2.2), 1: pw.FlexColumnWidth(1.3), 2: pw.FlexColumnWidth(1), 3: pw.FlexColumnWidth(4)},
      ),
      bolum('Gösterge ayrıntıları'),
      for (final g in s.gostergeler) ...[
        pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 3),
            child: pw.Text('${g.ad} · ${g.siklik}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _yazi))),
        if (g.seri.length > 1)
          metin('Dönemler: ${g.seri.map((n) => '${n.etiket}: ${sayi(n.deger, ondalik: 1)}').join(' · ')}'),
        if (g.ayrinti.isNotEmpty)
          tablo(['Kalem', 'Değer'], [for (final a in g.ayrinti) [a.$1, a.$2]], const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(3)}),
        if (g.yorum.isNotEmpty) metin(g.yorum, renk: _soluk),
        metin('Kaynak: ${g.kaynak}', renk: _soluk),
      ],
      bolum('Çapraz kontroller'),
      tablo(
        ['Kontrol', 'Sonuç', 'Durum'],
        [for (final k in s.kontroller) [k.ad, k.sonuc, kritikDurumAdi(k.durum)]],
        const {0: pw.FlexColumnWidth(2.5), 1: pw.FlexColumnWidth(4), 2: pw.FlexColumnWidth(1)},
      ),
      for (final k in s.kontroller) ...[
        pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 3),
            child: pw.Text(k.ad, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _yazi))),
        metin(k.aciklama, renk: _soluk),
        if (k.satirlar.isNotEmpty)
          tablo(['Kalem', 'Değer'], [for (final a in k.satirlar) [a.$1, a.$2]], const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(3)}),
      ],
      bolum('Karar ve yönlendirme bekleyen konular'),
      if (bekleyen.isEmpty)
        metin('Bekleyen konu bulunmamaktadır.')
      else
        for (var i = 0; i < bekleyen.length; i++) metin('${i + 1}. ${bekleyen[i]}'),
      bolum('Kaynaklar ve KVKK'),
      for (final k in kaynaklar) metin('• $k', renk: _soluk),
      metin('Tüm değerler çiftlik toplamıdır; kişi adı, küpe numarası, plaka ve kişi bazında değerlendirme yoktur.', renk: _soluk),
    ],
  ));
  return doc.save();
}
