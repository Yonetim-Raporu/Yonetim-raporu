import 'package:flutter/material.dart';

import '../servis/koordinasyon_servisi.dart';
import '../servis/kritik_servisi.dart';
import '../veri/gosterge_rehberi.dart';
import '../veri/koordinasyon.dart';
import '../veri/kritik.dart';
import '../veri/model.dart';
import '../veri/strateji.dart';
import 'kokpit.dart';
import 'veri_kontrol.dart';

/// Gösterge Rehberi: bir göstergeyi adıyla arar; tanımını, kaynağını, güncel değerini, bulunduğu ekranı ve
/// karıştırıldığı göstergelerden farkını gösterir.
class GostergeRehberiEkran extends StatefulWidget {
  const GostergeRehberiEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<GostergeRehberiEkran> createState() => _GostergeRehberiEkranState();
}

class _GostergeRehberiEkranState extends State<GostergeRehberiEkran> {
  late final Future<List<RehberKaydi>> _f = _yukle();
  String _sorgu = '';

  Future<List<RehberKaydi>> _yukle() async {
    // Bir kaynak okunamazsa diğer göstergeler yine listelenir.
    KritikSonuc? k;
    OrtakVeriMerkezi? m;
    try {
      k = (await KritikServisi.hazirla(widget.veri)).sonuc;
    } catch (_) {}
    try {
      m = await KoordinasyonServisi.hazirla();
    } catch (_) {}
    return rehberKayitlari(kritik: k, merkez: m, olcumler: durumOlcumleri(widget.veri));
  }

  void _git(RehberEkran e) {
    final w = switch (e) {
      RehberEkran.kokpitGostergeler => KokpitEkran(veri: widget.veri, ilkSayfa: 1),
      RehberEkran.kokpitStrateji => KokpitEkran(veri: widget.veri, ilkSayfa: 3),
      RehberEkran.veriMutabakat => VeriKontrolEkran(veri: widget.veri, ilkSayfa: 1),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Gösterge Rehberi')),
        body: FutureBuilder<List<RehberKaydi>>(
          future: _f,
          builder: (context, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final tum = s.data!, l = rehberAra(tum, _sorgu);
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: TextField(
                  autofocus: true,
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search), hintText: 'Gösterge ara (ör. süt, yem, maliyet)', border: OutlineInputBorder(), isDense: true),
                  onChanged: (t) => setState(() => _sorgu = t),
                ),
              ),
              Expanded(
                child: l.isEmpty
                    ? const Center(child: Text('Aramaya uyan gösterge bulunamadı.'))
                    : ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 16), children: [for (final r in l) _kart(r, tum)]),
              ),
            ]);
          },
        ),
      );

  Widget _kart(RehberKaydi r, List<RehberKaydi> tum) {
    final t = Theme.of(context).textTheme, notlar = karistirmaNotlari(r, tum);
    Widget satir(String b, String d) => d.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text.rich(TextSpan(children: [TextSpan(text: '$b: ', style: const TextStyle(fontWeight: FontWeight.w600)), TextSpan(text: d)]),
                style: t.bodySmall),
          );
    return Card(
      child: ExpansionTile(
        title: Text(r.ad, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(r.deger, maxLines: 2, overflow: TextOverflow.ellipsis),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          satir('Tanım', r.tanim),
          satir('Kaynak', r.kaynak),
          satir('Sıklık', r.siklik),
          satir('Güncel değer', r.deger),
          for (final (ad, not) in notlar)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(6)),
              child: Text('Karıştırılmasın — $ad: $not', style: t.bodySmall),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
                onPressed: () => _git(r.ekran), icon: const Icon(Icons.open_in_new, size: 18), label: Text(rehberEkranAdi[r.ekran]!)),
          ),
        ],
      ),
    );
  }
}
