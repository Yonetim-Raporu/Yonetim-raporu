import 'package:flutter/material.dart';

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
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Irklar')),
            ButtonSegment(value: 1, label: Text('Besi')),
            ButtonSegment(value: 2, label: Text('Yaş Tayini')),
          ],
          selected: {_bolum},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _bolum = s.first),
        ),
        const SizedBox(height: 10),
        if (_bolum < 2)
          Wrap(spacing: 8, children: [
            for (final g in IrkGrubu.values)
              ChoiceChip(label: Text(g.ad), selected: _grup == g, onSelected: (_) => setState(() => _grup = g)),
          ]),
        const SizedBox(height: 8),
        if (_bolum == 0) for (final i in liste) _IrkKarti(irk: i),
        if (_bolum == 1) ...[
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
        const SizedBox(height: 8),
        const Text(irkKaynak, style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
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
