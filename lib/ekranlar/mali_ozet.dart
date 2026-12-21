import 'package:flutter/material.dart';

import '../bicim.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/mali_ozet.dart';
import 'bilesenler.dart';

/// Tarım › Mali: muhasebenin Çiftlik Raporları'ndan dönem başından son kapanan aya kadar mali özet
/// (Rapor Gönder › Mali PDF'iyle aynı rakamlar).
class MaliOzetBolumu extends StatefulWidget {
  const MaliOzetBolumu({super.key});

  @override
  State<MaliOzetBolumu> createState() => _MaliOzetBolumuState();
}

class _MaliOzetBolumuState extends State<MaliOzetBolumu> {
  late final Future<CiftlikRaporu?> _f =
      CiftlikRaporu.yukle(tum: true).then<CiftlikRaporu?>((r) => r).catchError((Object _) => null);

  bool _aylik = false;
  int? _ay;

  static String _mn(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 1)} mn ₺';

  Widget _satir(String a, String b, {bool kalin = false, Color? renk}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(fontSize: 14, fontWeight: kalin ? FontWeight.w700 : FontWeight.w400))),
          Text(b, style: TextStyle(fontSize: 14, fontWeight: kalin ? FontWeight.w700 : FontWeight.w500, color: renk ?? Renk.yazi)),
        ]),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<CiftlikRaporu?>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
          }
          if (s.data == null) return const BilgiKutusu(uyari: true, yazi: 'Muhasebe Çiftlik Raporları verisi henüz alınmadı.');
          final m = MaliSonucOzeti.olustur(s.data!);
          Color r(double v) => v < 0 ? Renk.kirmizi : Renk.yazi;
          final secici = SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Aylık'), icon: Icon(Icons.calendar_month_outlined)),
              ButtonSegment(value: false, label: Text('Yıllık'), icon: Icon(Icons.event_note_outlined)),
            ],
            selected: {_aylik},
            onSelectionChanged: (x) => setState(() => _aylik = x.first),
          );
          if (_aylik && m.aylar.isNotEmpty) {
            final ay = _ay != null && m.aylar.contains(_ay) ? _ay! : m.aylar.last;
            final l = m.ayCiftlikleri(ay);
            final k = m.ayKonsolide(ay);
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              secici,
              const SizedBox(height: 8),
              Secici<int>(
                secenekler: m.aylar.reversed.toList(),
                secili: ay,
                etiket: (x) => '${raporAylari[x - 1]} ${m.yil ?? ''}'.trim(),
                degisti: (x) => setState(() => _ay = x),
              ),
              if (k != null)
                GostergeIzgarasi(kartlar: [
                  GostergeKarti(baslik: 'Brüt Kâr (Ay)', deger: _mn(k.$1), ikon: Icons.trending_up, renk: k.$1 < 0 ? Renk.kirmizi : Renk.yesil),
                  GostergeKarti(
                      baslik: 'Net Sonuç (Ay)', deger: _mn(k.$2), ikon: Icons.account_balance_outlined, renk: k.$2 < 0 ? Renk.kirmizi : Renk.yesil),
                  GostergeKarti(baslik: 'Ocak–${raporAylari[ay - 1]} Net', deger: _mn(m.kumulatifNet(ay)), ikon: Icons.summarize_outlined),
                ]),
              const SizedBox(height: 12),
              Panel(
                baslik: 'Çiftlik Bazında Sonuç (brüt kâr · net sonuç)',
                child: Column(children: [
                  for (final x in l)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(children: [
                        Expanded(child: Text(x.$1, style: const TextStyle(fontSize: 14))),
                        Text(_mn(x.$2), style: TextStyle(fontSize: 13, color: r(x.$2))),
                        const SizedBox(width: 12),
                        SizedBox(
                            width: 96,
                            child: Text(_mn(x.$3),
                                textAlign: TextAlign.right,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: r(x.$3)))),
                      ]),
                    ),
                ]),
              ),
              const Text('Kaynak: Muhasebe Çiftlik Raporları; yalnızca muhasebede kapanmış aylar listelenir.',
                  style: TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
            ]);
          }
          final net = m.kalem('Dönem net kârı/zararı') ?? m.toplamNet;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            secici,
            const SizedBox(height: 8),
            Text('${m.donem} · muhasebenin son kapanan ayına kadar · KDV hariç',
                style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
            const SizedBox(height: 8),
            GostergeIzgarasi(kartlar: [
              GostergeKarti(baslik: 'Net Satışlar', deger: _mn(m.kalem('Net satışlar') ?? 0), ikon: Icons.point_of_sale_outlined),
              GostergeKarti(baslik: 'FAVÖK', deger: _mn(m.kalem('FAVÖK (EBITDA)') ?? 0), ikon: Icons.trending_up, renk: Renk.yesil),
              GostergeKarti(
                  baslik: 'Dönem Net Kârı', deger: _mn(net), ikon: Icons.account_balance_outlined, renk: net < 0 ? Renk.kirmizi : Renk.yesil),
            ]),
            const SizedBox(height: 12),
            Panel(
              baslik: 'Çiftlik Bazında Net Sonuç',
              child: Column(children: [
                for (final k in m.ciftlikNet) _satir(k.$1, _mn(k.$2), renk: r(k.$2)),
                const Divider(height: 12),
                _satir('Konsolide', _mn(m.toplamNet), kalin: true, renk: r(m.toplamNet)),
              ]),
            ),
            Panel(
              baslik: 'Aylara Göre Konsolide Net Sonuç',
              child: Column(children: [for (final k in m.aylikNet) _satir(raporAylari[k.$1 - 1], _mn(k.$2), renk: r(k.$2))]),
            ),
            Panel(
              baslik: 'Gelir Tablosu Özeti (Tüm Çiftlikler)',
              child: Column(children: [
                for (final (i, k) in m.kalemler.indexed) _satir(k.$1, _mn(k.$2), kalin: i == m.kalemler.length - 1, renk: r(k.$2)),
              ]),
            ),
            const Text(
                'Kaynak: Muhasebe Çiftlik Raporları. Satış ve gelir kalemleri Mali Raporlar dökümüyle karşılaştırılmış olup '
                '%1 tolerans içinde tutarlıdır. Rapor Gönder › Mali ile PDF olarak paylaşılabilir.',
                style: TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
          ]);
        },
      );
}
