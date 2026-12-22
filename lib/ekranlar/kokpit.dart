import 'package:flutter/material.dart';

import '../veri/model.dart';
import 'bilesenler.dart';
import 'hedef_karar.dart';
import 'kritik.dart';
import 'simulasyon.dart';
import 'strateji.dart';
import 'yonetim_degerlendirmesi.dart';
import 'yonetim_ozeti.dart';

/// Yönetim Kokpiti: "Durumumuz ne, ne yapmalıyız?" sorusunun tek adresi. Yönetim Özeti, Kritik Göstergeler,
/// Yönetim Değerlendirmesi ve Strateji ve Sunum tek menüde, üstteki seçiciyle geçilen sayfalar olarak yer alır.
class KokpitEkran extends StatefulWidget {
  const KokpitEkran({super.key, required this.veri, this.sahip = true, this.ilkSayfa = 0});
  final RaporVerisi veri;

  /// Paylaşım bağlantısıyla açan kişi yalnızca Durum sayfasını görür.
  final bool sahip;
  final int ilkSayfa;

  @override
  State<KokpitEkran> createState() => _KokpitEkranState();
}

class _KokpitEkranState extends State<KokpitEkran> {
  late int _sayfa = widget.ilkSayfa;

  static const _adlar = ['Durum', 'Göstergeler', 'Değerlendirme', 'Strateji', 'Ne Olur?', 'Hedefler', 'Kararlar'];

  Widget _govde() => switch (_sayfa) {
        1 => KritikEkran(veri: widget.veri, gomulu: true),
        2 => YonetimDegerlendirmesiEkran(veri: widget.veri, gomulu: true),
        3 => StratejiEkran(veri: widget.veri, gomulu: true),
        4 => SimulasyonEkran(veri: widget.veri),
        5 => HedefKararEkran(veri: widget.veri, karar: false, git: (i) => setState(() => _sayfa = i)),
        6 => HedefKararEkran(veri: widget.veri, karar: true, git: (i) => setState(() => _sayfa = i)),
        _ => YonetimOzetiEkran(veri: widget.veri, gomulu: true),
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.sahip ? 'Yönetim Kokpiti · ${_adlar[_sayfa]}' : 'Yönetim Özeti'),
          actions: [if (_sayfa == 0) const TabloGuncelleButonu()],
        ),
        body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.sahip)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                for (final (i, ad) in _adlar.indexed)
                  ChoiceChip(label: Text(ad), selected: _sayfa == i, onSelected: (_) => setState(() => _sayfa = i)),
              ]),
            ),
          // Sayfa değişince iç ekran yeniden kurulur (her sayfa kendi verisini bir kez yükler).
          Expanded(child: KeyedSubtree(key: ValueKey(_sayfa), child: _govde())),
        ]),
      );
}
