import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/kritik_servisi.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/degerlendirme.dart';
import '../veri/gelisim.dart';
import '../veri/kritik.dart';
import '../veri/model.dart';
import '../veri/strateji.dart';
import 'bilesenler.dart';

/// Tek hedef ve tek karar listesi (22.12.2026): uygulamadaki hedef ve kararlar kaynaklarından okunur, burada
/// yalnızca bir araya getirilir. Satıra dokununca kaydın bulunduğu Kokpit sayfası açılır.
/// KVKK: yeni veri tutulmaz; kayıtlarda kişi adı bulunmaz.
class HedefKararSatiri {
  const HedefKararSatiri(this.baslik, this.ayrinti, this.durum, this.kaynak, this.sayfa, {this.oncelik = 1, this.tarih});
  final String baslik, ayrinti, durum, kaynak;

  /// Kokpit sayfa numarası.
  final int sayfa;

  /// 0: sapmada / gecikmiş, 1: izleniyor / açık, 2: hedefte / kapalı.
  final int oncelik;
  final DateTime? tarih;
}

String _tarih(DateTime t) => '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}.${t.year}';

/// Strateji hedefleri ve Kritik Göstergeler'deki hedefler.
List<HedefKararSatiri> hedefSatirlari(List<GelisimKaydi> kayitlar, List<Olcum> olcumler, KritikSonuc? kritik) {
  final l = <HedefKararSatiri>[
    for (final k in kayitlar)
      if (k.tur == stratejiHedef && k.durum != 'Reddedildi' && k.durum != 'İptal')
        () {
          final h = hedefDurumu(k, olcumler);
          final takip = k.takip == null ? '' : ' · takip ${_tarih(k.takip!)}';
          if (!k.acik) return HedefKararSatiri(k.konu, 'Durum: ${k.durum}$takip', k.durum, 'Strateji hedefi', 3, oncelik: 2);
          if (h == null) return HedefKararSatiri(k.konu, 'Ölçüm bağlı değil$takip', 'Ölçüm yok', 'Strateji hedefi', 3);
          return HedefKararSatiri(
              k.konu,
              'Güncel ${sayi(h.gercek, ondalik: 1)} ${h.olcum.birim} · hedef ${sayi(h.hedef, ondalik: 1)} ${h.olcum.birim}$takip',
              h.tuttu ? 'Hedefte' : 'Sapmada',
              'Strateji hedefi',
              3,
              oncelik: h.tuttu ? 2 : 0);
        }(),
    for (final g in kritik?.gostergeler ?? const <KGosterge>[])
      if (g.hedef != null || g.hedefAdi.isNotEmpty)
        HedefKararSatiri(
          g.ad,
          'Güncel ${g.deger}${g.birim.isEmpty || g.deger.endsWith(g.birim) ? '' : ' ${g.birim}'} · '
              'hedef ${g.hedefAdi.isNotEmpty ? g.hedefAdi : '${sayi(g.hedef!, ondalik: 1)} ${g.birim}'}',
          switch (g.durum) {
            KDurum.hedefte => 'Hedefte',
            KDurum.uyari => 'Sapmada',
            KDurum.izleniyor => 'İzleniyor',
            KDurum.veriYok => 'Veri yok',
          },
          'Kritik gösterge',
          1,
          oncelik: switch (g.durum) { KDurum.uyari => 0, KDurum.hedefte => 2, _ => 1 },
        ),
  ];
  return l..sort((a, b) => a.oncelik.compareTo(b.oncelik));
}

/// Strateji ve Yönetici Gelişimi kararları ile Yönetim Değerlendirmesi'ndeki sapma kararları.
List<HedefKararSatiri> kararSatirlari(List<GelisimKaydi> kayitlar, List<YonetimKarari> sapma, DateTime bugun) {
  final g = DateTime(bugun.year, bugun.month, bugun.day);
  final l = <HedefKararSatiri>[
    for (final k in kayitlar)
      if (k.tur == stratejiKarar)
        () {
          final gecikti = k.acik && k.takip != null && k.takip!.isBefore(g);
          final t = [if (k.tarih != null) 'alındı ${_tarih(k.tarih!)}', if (k.takip != null) 'takip ${_tarih(k.takip!)}'].join(' · ');
          return HedefKararSatiri(k.konu, t.isEmpty ? k.aciklama : t, gecikti ? 'Gecikmiş' : k.durum, 'Strateji / Yönetici Gelişimi', 3,
              oncelik: gecikti ? 0 : k.acik ? 1 : 2, tarih: k.takip ?? k.tarih);
        }(),
    for (final k in sapma)
      HedefKararSatiri(
        k.karar.isEmpty ? k.baslik : k.karar,
        '${k.ciftlik} · ${k.gosterge} · kontrol ${_tarih(k.kontrol)}',
        k.kontrol.isBefore(g) ? 'Kontrol tarihi geçti' : 'Kontrol bekliyor',
        'Yönetim Değerlendirmesi',
        2,
        oncelik: k.kontrol.isBefore(g) ? 0 : 1,
        tarih: k.kontrol,
      ),
  ];
  return l
    ..sort((a, b) {
      final o = a.oncelik.compareTo(b.oncelik);
      if (o != 0) return o;
      return (a.tarih ?? DateTime(2100)).compareTo(b.tarih ?? DateTime(2100));
    });
}

/// Kokpit › Hedefler veya Kararlar.
class HedefKararEkran extends StatefulWidget {
  const HedefKararEkran({super.key, required this.veri, required this.karar, required this.git});
  final RaporVerisi veri;
  final bool karar;
  final ValueChanged<int> git;

  @override
  State<HedefKararEkran> createState() => _HedefKararEkranState();
}

class _HedefKararEkranState extends State<HedefKararEkran> {
  late final Future<List<HedefKararSatiri>> _f = _yukle();

  Future<List<HedefKararSatiri>> _yukle() async {
    final ozel = await VeriDeposu.ben.ozelGetir();
    if (widget.karar) {
      var sapma = const <YonetimKarari>[];
      try {
        sapma = await VeriDeposu.ben.kararlar();
      } catch (_) {}
      return kararSatirlari(ozel.gelisim, sapma, DateTime.now());
    }
    KritikSonuc? k;
    try {
      k = (await KritikServisi.hazirla(widget.veri)).sonuc;
    } catch (_) {}
    return hedefSatirlari(ozel.gelisim, durumOlcumleri(VeriDeposu.ben.veri ?? widget.veri), k);
  }

  static Color _renk(int o) => switch (o) { 0 => Renk.kirmizi, 2 => Renk.yesil, _ => Renk.soluk };

  @override
  Widget build(BuildContext context) => FutureBuilder<List<HedefKararSatiri>>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (s.hasError) {
            return Padding(padding: const EdgeInsets.all(16), child: BilgiKutusu(uyari: true, yazi: 'Kayıtlar okunamadı: ${s.error}'));
          }
          final l = s.data ?? const [];
          final sorunlu = l.where((x) => x.oncelik == 0).length;
          return ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
            BilgiKutusu(
                uyari: sorunlu > 0,
                yazi: widget.karar
                    ? '${l.length} karar · $sorunlu gecikmiş. Strateji, Yönetici Gelişimi ve Yönetim Değerlendirmesi kararları tek listede.'
                    : '${l.length} hedef · $sorunlu sapmada. Strateji hedefleri ve Kritik Göstergeler hedefleri tek listede.'),
            if (l.isEmpty) const Text('Kayıt yok.', style: TextStyle(color: Renk.soluk)),
            for (final x in l)
              Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  onTap: () => widget.git(x.sayfa),
                  title: Text(x.baslik, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${x.ayrinti}\n${x.kaynak}', style: const TextStyle(fontSize: 12)),
                  isThreeLine: true,
                  trailing: Text(x.durum, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _renk(x.oncelik))),
                ),
              ),
          ]);
        },
      );
}
