import 'package:flutter/material.dart';

import '../veri/model.dart';
import 'birlesik_panel.dart';
import 'koordinasyon.dart';
import 'veri_kalitesi.dart';

/// Veri Kontrol Merkezi: "Veri doğru mu?" sorusunun tek adresi. Birleşik Panel (tutarsızlıklar, dengeler, veri
/// tazeliği), Koordinasyon Merkezi (çapraz analiz, mutabakat, yıl sonu kapanış) ve Veri Kalitesi (kaynak güncelliği,
/// kapsam, açık konular) tek menüde; aynı ortak veri merkezini okurlar.
class VeriKontrolEkran extends StatefulWidget {
  const VeriKontrolEkran({super.key, required this.veri, this.ilkSayfa = 0});
  final RaporVerisi veri;
  final int ilkSayfa;

  @override
  State<VeriKontrolEkran> createState() => _VeriKontrolEkranState();
}

class _VeriKontrolEkranState extends State<VeriKontrolEkran> {
  late int _sayfa = widget.ilkSayfa;

  static const _adlar = ['Tutarsızlıklar ve Dengeler', 'Mutabakat ve Kapanış', 'Kaynak Kalitesi'];

  Widget _govde() => switch (_sayfa) {
        1 => const KoordinasyonEkran(gomulu: true),
        2 => VeriKalitesiEkran(veri: widget.veri, gomulu: true),
        _ => BirlesikPanelEkran(veri: widget.veri, gomulu: true),
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Veri Kontrol Merkezi')),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final (i, ad) in _adlar.indexed)
                ChoiceChip(label: Text(ad), selected: _sayfa == i, onSelected: (_) => setState(() => _sayfa = i)),
            ]),
          ),
          Expanded(child: KeyedSubtree(key: ValueKey(_sayfa), child: _govde())),
        ]),
      );
}
