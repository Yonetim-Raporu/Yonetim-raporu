import 'package:flutter/material.dart';

import '../bicim.dart';
import '../tema.dart';
import '../veri/dogrulama.dart';

/// Muhasebe doğrulama rozeti: tek satır; dokununca kalem bazında fark alttan açılır.
class DogrulamaRozeti extends StatelessWidget {
  const DogrulamaRozeti(this.d, {super.key});
  final Dogrulama d;

  static (IconData, Color, Color, String) gorunum(DogrulamaDurumu s, [String karsi = 'Muhasebe']) => switch (s) {
        DogrulamaDurumu.dogrulandi => (Icons.verified_outlined, Renk.yesil, Renk.yesilAcik, '$karsi ile doğrulandı'),
        DogrulamaDurumu.fark => (Icons.error_outline, Renk.amber, Renk.amberAcik, '$karsi ile fark var'),
        DogrulamaDurumu.buyukFark => (Icons.report_outlined, Renk.kirmizi, Renk.kirmiziAcik, '$karsi ile büyük fark'),
        DogrulamaDurumu.kesinlesmedi =>
          (Icons.hourglass_empty, Renk.soluk, Renk.zemin, karsi == 'Muhasebe' ? 'Muhasebe kesinleşmedi' : '$karsi kaydı yok'),
      };

  String _miktar(double v) => d.birim == 'kg' && v.abs() >= 10000 ? '${sayi(v / 1000, ondalik: 1)} ton' : '${sayi(v)} ${d.birim}';

  @override
  Widget build(BuildContext context) {
    final (ikon, renk, zemin, baslik) = gorunum(d.durum, d.karsi);
    final o = d.oran;
    final alt = d.muhasebe == null
        ? '${d.donem}: ${d.karsi == 'Muhasebe' ? 'muhasebe' : d.karsi} kaydı henüz yok'
        : '${d.donem}: uygulama ${_miktar(d.uygulama)} · ${d.karsi == 'Muhasebe' ? 'muhasebe' : d.karsi} ${_miktar(d.muhasebe!)} (${o! >= 0 ? '+' : '−'}%${sayi(o.abs(), ondalik: 1)})';
    return Semantics(
      button: d.kalemler.isNotEmpty,
      label: '$baslik. $alt',
      child: Material(
        color: zemin,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: d.kalemler.isEmpty ? null : () => _ayrinti(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(children: [
                Icon(ikon, color: renk, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(baslik, style: TextStyle(fontWeight: FontWeight.w700, color: renk, fontSize: 14)),
                    Text(alt, style: const TextStyle(fontSize: 12.5, color: Renk.yazi)),
                  ]),
                ),
                if (d.kalemler.isNotEmpty) const Icon(Icons.chevron_right, color: Renk.soluk),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  void _ayrinti(BuildContext context) {
    // En büyük farklar önce: incelenmesi gereken kalemler üstte, aşağı kaydırma az.
    final l = [...d.kalemler]..sort((a, b) => ((b.$2 - (b.$3 ?? 0)).abs()).compareTo((a.$2 - (a.$3 ?? 0)).abs()));
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
            Text('${d.olcu} · ${d.donem}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (d.kaynak.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 8),
                child: Text('${d.karsi} kaynağı: ${d.kaynak}', style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
              ),
            Row(children: [
              Expanded(child: Text('Kalem', style: TextStyle(fontWeight: FontWeight.w700, color: Renk.soluk, fontSize: 12.5))),
              SizedBox(width: 82, child: Text('Uygulama', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, color: Renk.soluk, fontSize: 12.5))),
              SizedBox(width: 82, child: Text(d.karsi, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.soluk, fontSize: 12.5))),
              SizedBox(width: 54, child: Text('Fark', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, color: Renk.soluk, fontSize: 12.5))),
            ]),
            const Divider(),
            for (final (ad, u, m) in l)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(ad, style: const TextStyle(fontSize: 13.5))),
                  SizedBox(width: 82, child: Text(u > 0 ? sayi(u) : '—', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5))),
                  SizedBox(width: 82, child: Text(m == null ? '—' : sayi(m), textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5))),
                  SizedBox(
                    width: 54,
                    child: Text(m == null || m == 0 ? '—' : '%${sayi((u - m) / m * 100, ondalik: 0)}',
                        textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            const SizedBox(height: 8),
            const Text('Miktarlar kg. Muhasebe malzeme adları uygulamadaki hammadde adlarıyla otomatik eşleştirilir; '
                'eşleşmeyenler ayrı satırda görünür. Muhasebe kaydı esas alınır.',
                style: TextStyle(fontSize: 12, color: Renk.soluk)),
          ]),
        ),
      ),
    );
  }
}
