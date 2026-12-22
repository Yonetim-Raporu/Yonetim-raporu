import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../tema.dart';
import '../veri/irk_rehberi.dart';
import 'bilesenler.dart';

/// Irk Rehberi: ırk kartları, besi karşılaştırması ve diş ile yaş tayini (ESK Bilgi Bankası özeti).
class IrkRehberiEkran extends StatefulWidget {
  const IrkRehberiEkran({super.key});

  @override
  State<IrkRehberiEkran> createState() => _IrkRehberiEkranState();
}

class _IrkRehberiEkranState extends State<IrkRehberiEkran> {
  int _bolum = 0;
  IrkGrubu _grup = IrkGrubu.etci;

  @override
  Widget build(BuildContext context) {
    final liste = irklar.where((i) => i.grup == _grup).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Irk Rehberi')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (n, ad) in const [(0, 'Irklar'), (1, 'Besi'), (2, 'Yaş ve Kilo'), (3, 'ESK Fiyatları'), (4, 'Mevzuat')])
            ChoiceChip(label: Text(ad), selected: _bolum == n, onSelected: (_) => setState(() => _bolum = n)),
        ]),
        const Divider(height: 18),
        const SizedBox(height: 10),
        if (_bolum < 2)
          Wrap(spacing: 8, children: [
            for (final g in IrkGrubu.values)
              ChoiceChip(label: Text(g.ad), selected: _grup == g, onSelected: (_) => setState(() => _grup = g)),
          ]),
        const SizedBox(height: 8),
        if (_bolum == 0) for (final i in liste) _IrkKarti(irk: i),
        if (_bolum == 1) ...[
          const BilgiKutusu(yazi: besiPerformansiNotu),
          const BilgiKutusu(yazi: 'Besi alımında kaynakta öne çıkan nitelikler. Sıralama veya puan değildir.'),
          Card(
            child: Column(children: [
              for (final i in liste)
                ListTile(
                  dense: true,
                  title: Text(i.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text([i.besi, for (final s in i.sayisal) '${s.$1}: ${s.$2}'].join('\n')),
                ),
            ]),
          ),
        ],
        if (_bolum == 2) ...[const _GogusCevresi(), const SizedBox(height: 8)],
        if (_bolum == 2)
          Card(
            child: Column(children: [
              for (final y in yasTayini)
                ListTile(
                  dense: true,
                  leading: SizedBox(width: 64, child: Text(y.$1, style: const TextStyle(fontWeight: FontWeight.w700))),
                  title: Text(y.$2),
                ),
            ]),
          ),
        if (_bolum == 3) const _Fiyatlar(),
        if (_bolum == 4) ...[
          const BilgiKutusu(
              yazi: 'Çiftliklerimizi doğrudan ilgilendiren mevzuat. Destek tebliğleri her yıl yenilenir; başvurudan önce güncel '
                  'karar Resmî Gazete\'den kontrol edilmelidir.'),
          for (final m in mevzuatListesi)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(m.kunye, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                  const SizedBox(height: 4),
                  Text(m.aciklama, style: const TextStyle(fontSize: 13, height: 1.35)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse(m.baglanti), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: const Text('Resmî metni aç'),
                    ),
                  ),
                ]),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Text(_bolum == 4 ? 'Kaynak: Resmî Gazete (resmigazete.gov.tr)' : irkKaynak, style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
      ]),
    );
  }
}

class _IrkKarti extends StatelessWidget {
  const _IrkKarti({required this.irk});
  final Irk irk;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ExpansionTile(
          title: Text(irk.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('Köken: ${irk.koken}', style: const TextStyle(fontSize: 12)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final o in irk.ozellikler) Text('• $o'),
            for (final s in irk.sayisal)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${s.$1}: ${s.$2}', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.anaKoyu)),
              ),
          ],
        ),
      );
}

/// Göğüs çevresinden canlı ağırlık tahmini (ESK tablosu).
class _GogusCevresi extends StatefulWidget {
  const _GogusCevresi();
  @override
  State<_GogusCevresi> createState() => _GogusCevresiState();
}

class _GogusCevresiState extends State<_GogusCevresi> {
  int? _cm;

  @override
  Widget build(BuildContext context) {
    final s = _cm == null ? null : gogusCevresiAgirlik(_cm!);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Göğüs çevresinden canlı ağırlık', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          TextField(
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Göğüs çevresi (cm)', isDense: true, border: OutlineInputBorder()),
            onChanged: (v) => setState(() => _cm = int.tryParse(v.trim())),
          ),
          const SizedBox(height: 8),
          Text(
            _cm == null
                ? 'Tablo aralığı: 65–232 cm'
                : s == null
                    ? 'Tablo dışında (65–232 cm)'
                    : s.$1 == s.$2
                        ? 'Tahmini canlı ağırlık: ${s.$1} kg'
                        : 'Tahmini canlı ağırlık: normal ${s.$1} kg · besili ${s.$2} kg',
            style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.anaKoyu),
          ),
        ]),
      ),
    );
  }
}

class _Fiyatlar extends StatelessWidget {
  const _Fiyatlar();

  @override
  Widget build(BuildContext context) {
    final (bas, son) = eskFiyatGecerlilik;
    final gecti = DateTime.now().isAfter(son);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BilgiKutusu(
          uyari: gecti,
          yazi: gecti
              ? 'Aralık 2026 listesinin geçerliliği 04.01.2027\'de sona erdi; güncel liste için ESK sitesini kontrol edin.'
              : 'Aralık 2026 listeleri · geçerlilik ${bas.day.toString().padLeft(2, '0')}.12.2026 – 04.01.2027'),
      for (final (baslik, satirlar) in eskFiyatlari)
        Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w700))),
            for (final (a, f) in satirlar)
              ListTile(dense: true, title: Text(a), trailing: Text(f, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
      for (final (t, d) in eskDuyurular)
        Card(child: ListTile(dense: true, leading: const Icon(Icons.campaign_outlined), title: Text(d), subtitle: Text('ESK duyurusu · $t'))),
    ]);
  }
}
