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
  late final Future<(SimTaban?, AslimBesiTaban?)> _f = _yukle();
  double _fiyat = 0, _yem = 0, _verim = 0;
  double? _antibiyotik;
  final _basC = TextEditingController(), _besiC = TextEditingController();

  /// Aslım besi varsayımları (boşsa varsayılan değer kullanılır).
  final _alisC = TextEditingController(text: '500'),
      _girisC = TextEditingController(text: '300'),
      _artisC = TextEditingController(),
      _karkasC = TextEditingController();

  @override
  void dispose() {
    for (final c in [_basC, _besiC, _alisC, _girisC, _artisC, _karkasC]) {
      c.dispose();
    }
    super.dispose();
  }

  AslimBesiTaban? _aslim;

  Future<(SimTaban?, AslimBesiTaban?)> _yukle() async {
    final r = await CiftlikRaporu.yukle(tum: true);
    final a = AslimBesiTaban.olustur(r.mt, widget.veri.gecmis);
    final m = MaliSonucOzeti.olustur(r);
    if (m.yil == null) return (null, a);
    final t = SimTaban.olustur(
        yil: m.yil!, donem: m.donem, birim: r.birim, net: m.toplamNet, gunluk: widget.veri.gunluk, detay: widget.veri.detay);
    return (t, a);
  }

  static String _tl(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs())} ₺';

  /// Hayvan sayısı girişi (toplantıda elle girilir; sınır yok).
  Widget _sayiAlani(TextEditingController c, String etiket) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: etiket, suffixText: 'baş', isDense: true, border: const OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
      );

  static double _oku(TextEditingController c) => double.tryParse(c.text.trim().replaceAll('.', '')) ?? 0;

  /// Ondalıklı giriş (virgül veya nokta); boş ya da geçersizse [varsayilan].
  static double _ondalik(TextEditingController c, double varsayilan) =>
      double.tryParse(c.text.trim().replaceAll(',', '.')) ?? varsayilan;

  Widget _varsayimAlani(TextEditingController c, String etiket, String birim, {String? ipucu}) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              labelText: etiket, suffixText: birim, hintText: ipucu, isDense: true, border: const OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
        ),
      );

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
  Widget build(BuildContext context) => FutureBuilder<(SimTaban?, AslimBesiTaban?)>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final t = snap.data?.$1;
          _aslim = snap.data?.$2;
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
    final bas = _oku(_basC);
    final (gelir, gider, net) = bosCiftlikAylik(t, bas);
    Widget satir(String a, String d, {Color? renk}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(a, style: const TextStyle(fontSize: 14))),
          Text(d, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: renk ?? Renk.yazi)),
        ]));
    return Panel(
      baslik: 'Boş çiftlik – Aslım (ESK bakım modeli)',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sayiAlani(_basC, 'Günlük ortalama hayvan sayısı'),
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

  /// Kendi besimiz: Aslım'ın sabit gideri hayvan olsa da olmasa da oluşur; her hayvan satıştan alış ve yemini düşer,
  /// kalan tutar sabit gideri karşılar.
  Widget _kendiBesi() {
    const baslik = 'Boş çiftlik – Aslım (kendi besimiz)';
    final a = _aslim;
    if (a == null) {
      return const Panel(baslik: baslik, child: BilgiKutusu(uyari: true, yazi: 'Aslım maliyet takip verisi henüz alınmadı.'));
    }
    final bas = _oku(_besiC);
    final karkasFiyati = _ondalik(_karkasC, a.karkasFiyati ?? 0);
    final girisKg = _ondalik(_girisC, 0);
    final s = aslimBesiSonucu(a,
        bas: bas,
        girisKg: girisKg,
        alisFiyati: _ondalik(_alisC, 0),
        karkasFiyati: karkasFiyati,
        gunlukArtis: _ondalik(_artisC, aslimGunlukArtis));
    Widget satir(String ad, String v, {Color? renk, bool kalin = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(ad, style: TextStyle(fontSize: 14, fontWeight: kalin ? FontWeight.w600 : null))),
          Text(v, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: renk ?? Renk.yazi)),
        ]));
    Color isaret(double v) => v < 0 ? Renk.kirmizi : Renk.yesil;
    final bos = -s.sabitDonem, dolu = bos + s.katki;
    return Panel(
      baslik: baslik,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _sayiAlani(_besiC, 'Alınacak hayvan sayısı'),
        const SizedBox(height: 6),
        Row(children: [
          _varsayimAlani(_girisC, 'Giriş ağırlığı', 'kg'),
          const SizedBox(width: 8),
          _varsayimAlani(_alisC, 'Alış fiyatı', '₺/kg'),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          _varsayimAlani(_karkasC, 'Karkas fiyatı', '₺/kg', ipucu: a.karkasFiyati == null ? null : sayi(a.karkasFiyati!)),
          const SizedBox(width: 8),
          _varsayimAlani(_artisC, 'Günlük artış', 'kg', ipucu: sayi(aslimGunlukArtis, ondalik: 1)),
        ]),
        const SizedBox(height: 8),
        if (bas <= 0 || girisKg <= 0 || karkasFiyati <= 0 || s.gun <= 0)
          const Text('Hayvan sayısını, giriş ağırlığını, alış ve karkas fiyatını girin.', style: TextStyle(color: Renk.soluk))
        else ...[
          satir('Besi süresi', '${sayi(s.gun)} gün (${sayi(s.gun / 30.4, ondalik: 1)} ay)'),
          satir('Hayvan başına: satış', _tl(s.satis)),
          satir('Hayvan başına: alış', _tl(-s.alis)),
          satir('Hayvan başına: yem', _tl(-s.yem)),
          satir('Hayvan başına kalan', _tl(s.katkiBas), renk: isaret(s.katkiBas), kalin: true),
          const Divider(height: 14),
          satir('Aslım sabit gideri (besi süresince)', _tl(-s.sabitDonem)),
          satir('Hayvanların sabit gidere katkısı', _tl(s.katki), renk: isaret(s.katki)),
          satir('Aslım sonucu – hayvan konmazsa', _tl(bos), renk: isaret(bos)),
          satir('Aslım sonucu – ${sayi(bas)} baş ile', _tl(dolu), renk: isaret(dolu), kalin: true),
          if (s.sabitDonem > 0)
            satir('Sabit giderin karşılanan kısmı', '%${sayi(s.katki / s.sabitDonem * 100, ondalik: 1)}', renk: isaret(s.katki)),
          if (s.basabasAlis != null) satir('Hayvanın zarar etmediği en yüksek alış', '${sayi(s.basabasAlis!)} ₺/kg'),
        ],
        const SizedBox(height: 4),
        Text(
            'Aslım ${a.donem} (Maliyet Takip): sabit gider (işçilik, amortisman, diğer) aylık ${_tl(a.sabitAylik)}, hayvan konmasa da '
            'oluşur; yem hayvan başına aylık ${_tl(a.yemAylikBas)}. Karkas fiyatı son Aslım kesim değerlendirmesinden; kesim '
            '${sayi(aslimKesimCanliKg)} kg canlı, randıman %${sayi(aslimRandiman * 100, ondalik: 1)}, günlük artış '
            '${sayi(aslimGunlukArtis, ondalik: 1)} kg: Aslım\'ın son grubunun gerçekleşeni (SAP envanteri, ortalama 271 gün). '
            'İlaç-aşı ve nakliye diğer gidere dahildir.',
            style: const TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
      ]),
    );
  }
}
