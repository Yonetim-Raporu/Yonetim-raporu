// Tarla kontrolü kaydında parsel seçimi için küçük işletme haritası: parseller ürün renginde çizilir,
// dokunulan parsel seçilir / bırakılır. Yalnızca parsel sınırı ve ürün bilgisi kullanılır (KVKK: kişi adı yok).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tema.dart';
import '../veri/tarla.dart';
import 'tarla.dart' show urunRengi;

class ParselSecimHaritasi extends StatelessWidget {
  const ParselSecimHaritasi({
    super.key,
    required this.parseller,
    required this.secilebilir,
    required this.secili,
    required this.degisti,
  });

  /// İşletmenin sınırı çizilmiş tüm parselleri (seçilemeyenler soluk çizilir).
  final List<TarlaParsel> parseller;
  final Set<String> secilebilir, secili;
  final ValueChanged<String> degisti;

  @override
  Widget build(BuildContext context) {
    final l = [for (final p in parseller) if (p.koord.length > 2) p];
    if (l.isEmpty) return const SizedBox.shrink();
    return Container(
      height: 230,
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2EE),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Renk.cizgi),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, k) {
        final boyut = Size(k.maxWidth, k.maxHeight);
        final yollar = _yollar(l, boyut);
        return InteractiveViewer(
          maxScale: 8,
          child: GestureDetector(
            onTapUp: (d) {
              // Küçük parseller büyüklerin üstünde olduğundan önce küçükten aranır.
              final aday = [
                for (final e in yollar.entries)
                  if (secilebilir.contains(e.key.ad) && e.value.contains(d.localPosition)) e
              ]..sort((a, b) => _alan(a.value).compareTo(_alan(b.value)));
              if (aday.isNotEmpty) degisti(aday.first.key.ad);
            },
            child: CustomPaint(size: boyut, painter: _Cizer(yollar, secilebilir, secili)),
          ),
        );
      }),
    );
  }

  /// Boylam düzeltmeli düz izdüşüm; harita kutuya oranı korunarak sığdırılır.
  static Map<TarlaParsel, Path> _yollar(List<TarlaParsel> l, Size s) {
    final tum = [for (final p in l) ...p.koord];
    final lat0 = tum.map((c) => c.$2).reduce((a, b) => a + b) / tum.length;
    final kx = math.cos(lat0 * math.pi / 180);
    final xs = tum.map((c) => c.$1 * kx), ys = tum.map((c) => c.$2);
    final x0 = xs.reduce(math.min), x1 = xs.reduce(math.max), y0 = ys.reduce(math.min), y1 = ys.reduce(math.max);
    const pay = 10.0;
    final olcek = math.min((s.width - 2 * pay) / math.max(x1 - x0, 1e-9), (s.height - 2 * pay) / math.max(y1 - y0, 1e-9));
    final dx = (s.width - (x1 - x0) * olcek) / 2, dy = (s.height - (y1 - y0) * olcek) / 2;
    Offset d((double, double) c) => Offset(dx + (c.$1 * kx - x0) * olcek, dy + (y1 - c.$2) * olcek);
    return {for (final p in l) p: Path()..addPolygon([for (final c in p.koord) d(c)], true)};
  }

  static double _alan(Path p) {
    final b = p.getBounds();
    return b.width * b.height;
  }
}

class _Cizer extends CustomPainter {
  _Cizer(this.yollar, this.secilebilir, this.secili);
  final Map<TarlaParsel, Path> yollar;
  final Set<String> secilebilir, secili;

  @override
  void paint(Canvas canvas, Size size) {
    final sira = yollar.entries.toList()
      ..sort((a, b) => ParselSecimHaritasi._alan(b.value).compareTo(ParselSecimHaritasi._alan(a.value)));
    for (final e in sira) {
      final p = e.key, y = e.value, s = secilebilir.contains(p.ad), sec = secili.contains(p.ad);
      canvas.drawPath(y, Paint()..color = s ? urunRengi(p).withValues(alpha: sec ? 0.9 : 0.55) : Colors.grey.withValues(alpha: 0.25));
      canvas.drawPath(
          y,
          Paint()
            ..color = sec ? Renk.anaKoyu : Colors.black38
            ..style = PaintingStyle.stroke
            ..strokeWidth = sec ? 3 : 1);
    }
    for (final e in sira) {
      if (!secilebilir.contains(e.key.ad)) continue;
      final b = e.value.getBounds();
      if (b.width < 18 || b.height < 12) continue;
      final t = TextPainter(
        text: TextSpan(
            text: _kisaAd(e.key.ad),
            style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
                shadows: const [Shadow(color: Colors.white, blurRadius: 3)])),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: b.width);
      t.paint(canvas, b.center - Offset(t.width / 2, t.height / 2));
    }
  }

  /// "1. parsel" → "1", "2. Parsel 3. Parça" → "2/3".
  static String _kisaAd(String ad) {
    final n = RegExp(r'\d+').allMatches(ad).map((m) => m[0]!).toList();
    return n.isEmpty ? ad : n.join('/');
  }

  @override
  bool shouldRepaint(_Cizer o) => o.secili != secili || o.yollar != yollar;
}
