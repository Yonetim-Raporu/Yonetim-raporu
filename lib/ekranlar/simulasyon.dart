import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/esk_rapor.dart' show EskBirimler;
import '../veri/mali_ozet.dart';
import '../veri/model.dart';
import '../veri/simulasyon.dart';
import '../veri/strateji.dart';
import 'bilesenler.dart';

/// Yönetim Kokpiti › Ne Olur?: süt fiyatı, antibiyotikli süt oranı, yem maliyeti ve verim değişirse konsolide net
/// sonucun nasıl değişeceği. Başlangıç: muhasebenin kapanmış dönemi ve şube raporları; sürgüler varsayımdır.
class SimulasyonEkran extends StatefulWidget {
  const SimulasyonEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<SimulasyonEkran> createState() => _SimulasyonEkranState();
}

class _SimulasyonEkranState extends State<SimulasyonEkran> {
  late final Future<SimTaban?> _f = _yukle();
  double _fiyat = 0, _yem = 0, _verim = 0;
  double? _antibiyotik;
  double _bas = 4000, _kesim = 2000;

  Future<SimTaban?> _yukle() async {
    final r = await CiftlikRaporu.yukle(tum: true);
    final m = MaliSonucOzeti.olustur(r);
    if (m.yil == null) return null;
    return SimTaban.olustur(
        yil: m.yil!, donem: m.donem, birim: r.birim, net: m.toplamNet, gunluk: widget.veri.gunluk, detay: widget.veri.detay);
  }

  static String _mn(double v) => '${v < 0 ? '−' : '+'}${sayi(v.abs() / 1e6, ondalik: 1)} mn ₺';
  static String _mn0(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 1)} mn ₺';

  /// Başlık ve değer üstte; altında eksiltme düğmesi, sürgü ve artırma düğmesi (her basış bir adım).
  Widget _surgu(String ad, String deger, double v, double min, double max, int bolme, ValueChanged<double> degisti) {
    final adim = (max - min) / bolme;
    void ayarla(double x) => setState(() => degisti(double.parse(x.clamp(min, max).toStringAsFixed(4))));
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(ad, style: const TextStyle(fontSize: 14))),
          Text(deger, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ]),
        Row(children: [
          IconButton.outlined(
              tooltip: 'Azalt', onPressed: v <= min ? null : () => ayarla(v - adim), icon: const Icon(Icons.remove, size: 18)),
          Expanded(child: Slider(value: v.clamp(min, max), min: min, max: max, divisions: bolme, onChanged: ayarla)),
          IconButton.outlined(
              tooltip: 'Artır', onPressed: v >= max ? null : () => ayarla(v + adim), icon: const Icon(Icons.add, size: 18)),
        ]),
      ]),
    );
  }

  Future<void> _kaydet(SimTaban t, SimSonuc s) async {
    final degisen = [
      if (_fiyat != 0) 'süt fiyatı ${_fiyat > 0 ? '+' : '−'}${sayi(_fiyat.abs(), ondalik: 2)} ₺/L',
      if (_antibiyotik != null && t.antibiyotikOrani != null && (_antibiyotik! - t.antibiyotikOrani!).abs() > 0.05)
        'antibiyotikli süt %${sayi(t.antibiyotikOrani!, ondalik: 1)} → %${sayi(_antibiyotik!, ondalik: 1)}',
      if (_yem != 0) 'yem maliyeti ${_yem > 0 ? '+' : '−'}%${sayi(_yem.abs())}',
      if (_verim != 0) 'verim ${_verim > 0 ? '+' : '−'}${sayi(_verim.abs(), ondalik: 1)} L/baş/gün',
    ];
    if (degisen.isEmpty) return bildir(context, 'Önce en az bir varsayımı değiştirin.');
    try {
      await VeriDeposu.ben.gelisimEkle(
        tur: stratejiOneri,
        konu: 'Simülasyon: ${degisen.join(', ')}',
        aciklama: '${t.donem} muhasebe sonucuna göre: net sonuç ${_mn0(t.net)} → ${_mn0(s.yeniNet)} '
            '(${_mn(s.yeniNet - t.net)}). ${[for (final k in s.kalemler) if (k.$2.abs() >= 1) '${k.$1} ${_mn(k.$2)}'].join('; ')}.',
      );
      if (mounted) bildir(context, 'Strateji önerilerine kaydedildi.');
    } catch (e) {
      if (mounted) bildir(context, 'Kaydedilemedi: $e');
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SimTaban?>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final t = snap.data;
          if (t == null) {
            return const Padding(
                padding: EdgeInsets.all(16), child: BilgiKutusu(uyari: true, yazi: 'Muhasebe Çiftlik Raporları verisi henüz alınmadı.'));
          }
          final a0 = t.antibiyotikOrani;
          final s = simule(t, fiyatFarki: _fiyat, antibiyotikHedef: _antibiyotik ?? a0, yemYuzde: _yem, verimFarki: _verim);
          final fark = s.yeniNet - t.net;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
            Text('${t.donem} muhasebe sonucu esas alınır; sürgüler varsayımdır.',
                style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
            const SizedBox(height: 8),
            GostergeIzgarasi(kartlar: [
              GostergeKarti(baslik: 'Gerçekleşen Net', deger: _mn0(t.net), ikon: Icons.account_balance_outlined),
              GostergeKarti(
                  baslik: 'Senaryo Net', deger: _mn0(s.yeniNet), ikon: Icons.insights_outlined, renk: s.yeniNet < 0 ? Renk.kirmizi : Renk.yesil),
              GostergeKarti(
                  baslik: 'Fark (dönem)',
                  deger: _mn(fark),
                  alt: 'aylık ort. ${_mn(fark / t.ayAdedi)}',
                  ikon: Icons.compare_arrows,
                  renk: fark < 0 ? Renk.kirmizi : Renk.yesil),
            ]),
            const SizedBox(height: 10),
            Panel(
              baslik: 'Varsayımlar',
              child: Column(children: [
                _surgu('Süt fiyatı', '${_fiyat >= 0 ? '+' : '−'}${sayi(_fiyat.abs(), ondalik: 2)} ₺/L', _fiyat, -3, 3, 24, (x) => _fiyat = x),
                if (a0 != null)
                  _surgu('Antibiyotikli süt', '%${sayi(_antibiyotik ?? a0, ondalik: 1)}', _antibiyotik ?? a0, 0,
                      a0 < 1 ? 1 : a0, ((a0 < 1 ? 1 : a0) * 2).round(), (x) => _antibiyotik = x),
                _surgu('Yem maliyeti', '${_yem >= 0 ? '+' : '−'}%${sayi(_yem.abs())}', _yem, -20, 20, 40, (x) => _yem = x),
                _surgu('Süt verimi', '${_verim >= 0 ? '+' : '−'}${sayi(_verim.abs(), ondalik: 1)} L/baş/gün', _verim, -3, 3, 12,
                    (x) => _verim = x),
                const SizedBox(height: 4),
                Text(
                    'Mevcut: süt ${sayi(t.fiyat, ondalik: 2)} ₺/L · antibiyotikli süt %${a0 == null ? '—' : sayi(a0, ondalik: 1)} (son 28 gün) · '
                    'dönem yem maliyeti ${_mn0(t.yemTl)} · ortalama ${sayi(t.ortSagmal)} sağmal'
                    '${t.sagmalDonemi.isEmpty || t.sagmalDonemi == t.donem ? '' : ' (${t.sagmalDonemi})'}',
                    style: const TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
              ]),
            ),
            Panel(
              baslik: 'Etki (${t.donem})',
              child: Column(children: [
                for (final k in s.kalemler)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(k.$1, style: const TextStyle(fontSize: 14))),
                      Text(k.$2.abs() < 1 ? '—' : _mn(k.$2),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: k.$2 < 0 ? Renk.kirmizi : Renk.yazi)),
                    ]),
                  ),
              ]),
            ),
            _bosCiftlik(),
            _kendiBesi(),
            const SizedBox(height: 8),
            const Text(
                'Varsayımlar: fiyat tüm satılan süte uygulanır; antibiyotikli süt azalınca aynı süt satışa gider; verim değişimi yem '
                'tüketimini değiştirmez; yem değişimi muhasebedeki süt üretimi yem maliyetine uygulanır.',
                style: TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
            const SizedBox(height: 10),
            Row(children: [
              TextButton.icon(
                  onPressed: () => setState(() {
                        _fiyat = 0;
                        _yem = 0;
                        _verim = 0;
                        _antibiyotik = null;
                      }),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Sıfırla')),
              const Spacer(),
              FilledButton.icon(
                  onPressed: () => _kaydet(t, s), icon: const Icon(Icons.bookmark_add_outlined), label: const Text("Strateji'ye kaydet")),
            ]),
          ]);
        },
      );

  /// Boş çiftlik: Aslım'a ESK bakım modeliyle hayvan konursa (Taşağıl sözleşmesi ve sabit gideriyle).
  Widget _bosCiftlik() {
    final t = EskTaban.olustur(EskBirimler.oku(widget.veri.eskBilgi));
    if (t == null) {
      return const Panel(
          baslik: 'Boş çiftlik – Aslım (ESK bakım modeli)',
          child: BilgiKutusu(uyari: true, yazi: 'Taşağıl ESK bilgileri (bakım ücreti, sabit gider) henüz alınmadı.'));
    }
    final (gelir, gider, net) = bosCiftlikAylik(t, _bas);
    Widget satir(String a, String d, {Color? renk}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(a, style: const TextStyle(fontSize: 14))),
          Text(d, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: renk ?? Renk.yazi)),
        ]));
    return Panel(
      baslik: 'Boş çiftlik – Aslım (ESK bakım modeli)',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _surgu('Hayvan sayısı', '${sayi(_bas)} baş', _bas, 0, 9500, 95, (x) => _bas = x),
        const Text('Kullanılabilir kapasite 4.000 baş; bakılabilir kapasite 9.500 başa kadar.',
            style: TextStyle(fontSize: 12, color: Renk.soluk)),
        const SizedBox(height: 6),
        satir('Bakım geliri + kira (aylık)', _mn0(gelir)),
        satir('Sabit işletme gideri (aylık)', _mn0(-gider)),
        satir('Net sonuç (aylık)', _mn(net), renk: net < 0 ? Renk.kirmizi : Renk.yesil),
        satir('Net sonuç (yıllık)', _mn(net * 12), renk: net < 0 ? Renk.kirmizi : Renk.yesil),
        satir('Başabaş', '${sayi(t.basabas)} baş/gün'),
        const SizedBox(height: 4),
        Text(
            'Taşağıl ESK sözleşmesi esas: bakım ${sayi(t.bakimUcreti)} ₺/baş/gün, kira ${_mn0(t.kira)}/ay, sabit işletme gideri '
            '${_mn0(t.sabitGider)}/ay (işçilik ve amortisman ağırlıklı, hayvan sayısıyla değişmez). Aslım\'ın kendi gideri farklı '
            'olabilir; ahır onarımı ve yatırım giderleri dahil değildir.',
            style: const TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
      ]),
    );
  }

  /// Kendi besimiz: Aslım'da Şekersüt düzeniyle besi; Şekersüt kesim değerlendirmesinin baş başı net kazancıyla.
  Widget _kendiBesi() {
    final l = besiDonemleri(widget.veri.gecmis);
    const baslik = 'Boş çiftlik – Aslım (kendi besimiz, Şekersüt düzeni)';
    if (l.isEmpty) {
      return const Panel(baslik: baslik, child: BilgiKutusu(uyari: true, yazi: 'Şekersüt kesim değerlendirmesi kaydı bulunamadı.'));
    }
    return Panel(
      baslik: baslik,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _surgu('Yıllık kesim', '${sayi(_kesim)} baş', _kesim, 0, 10000, 100, (x) => _kesim = x),
        const SizedBox(height: 4),
        for (final d in l)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Expanded(
                  child: Text('${d.donem} esasına göre (${sayi(d.basBasi)} ₺/baş)', style: const TextStyle(fontSize: 14))),
              Text('${_mn(_kesim * d.basBasi)} /yıl',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: d.basBasi < 0 ? Renk.kirmizi : Renk.yesil)),
            ]),
          ),
        const SizedBox(height: 4),
        Text(
            'Şekersüt erkek besi kesim değerlendirmesi: ${[for (final d in l) '${d.donem} ${sayi(d.bas)} baş, net ${_mn0(d.net)}'].join('; ')}. '
            'Baş başı net kazanç kesim değerlendirmesindeki maliyete (hayvan, yem, bakım) göredir; Aslım\'ın ahır onarımı ve '
            'yatırım giderleri dahil değildir.',
            style: const TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
      ]),
    );
  }
}
