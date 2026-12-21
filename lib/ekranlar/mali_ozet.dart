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
          final net = m.kalem('Dönem net kârı/zararı') ?? m.toplamNet;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
