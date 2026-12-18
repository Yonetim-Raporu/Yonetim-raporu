import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bicim.dart';
import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import 'bilesenler.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/degerlendirme.dart';
import '../veri/havuz.dart';
import '../veri/karne_sapma.dart';
import '../veri/maliyet_takip.dart' show MaliyetTakip;
import '../veri/model.dart';
import 'duyarlilik.dart';
import 'net_sonuc.dart' show mtKgMaliyetleri;
import 'ortak_kaynaklar.dart' show ButceEkran;
import 'urun_karlilik.dart' show maliyetTakipVerisi;

/// Claude'daki stratejik çerçeve panosu (yalnızca sahibin hesabıyla açılır).
const _panoBaglantisi = 'https://claude.ai/artifact/EFRXvUkSAx1uU23NTMhS8B';

String _mn(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 2)} mn ₺';

/// Asistan › Yönetim Değerlendirmesi: mevcut durum, sapmaların kaynağına göre sınıflandırılması,
/// kaldıraç parametreleri ve sapmaya bağlı kararlar. Rakamlar uygulamanın kendi kaynaklarından gelir.
class YonetimDegerlendirmesiEkran extends StatefulWidget {
  const YonetimDegerlendirmesiEkran({super.key, required this.veri, this.gomulu = false});
  final RaporVerisi veri;
  final bool gomulu;

  @override
  State<YonetimDegerlendirmesiEkran> createState() => _YonetimDegerlendirmesiEkranState();
}

class _YonetimDegerlendirmesiEkranState extends State<YonetimDegerlendirmesiEkran> {
  late final Future<CiftlikRaporu?> _muhasebe =
      CiftlikRaporu.yukle().then<CiftlikRaporu?>((r) => r).catchError((Object _) => null);
  List<YonetimKarari>? _kararlar;
  String? _kararHata;

  @override
  void initState() {
    super.initState();
    _kararlariYukle();
  }

  Future<void> _kararlariYukle() async {
    try {
      final l = await VeriDeposu.ben.kararlar();
      if (mounted) {
        setState(() {
          _kararlar = l;
          _kararHata = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _kararHata = '$e');
    }
  }

  Future<void> _islem(Future<List<YonetimKarari>> Function() f, String mesaj) async {
    try {
      final l = await f();
      if (!mounted) return;
      setState(() {
        _kararlar = l;
        _kararHata = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mesaj)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Sapmaya karar: sapmanın bilgisi otomatik gelir; yalnızca karar ve kontrol tarihi girilir.
  Future<void> _kararVer(Sapma s) async {
    final t = TextEditingController();
    final n = DateTime.now();
    var kontrol = DateTime(n.year, n.month + 2, n.day);
    final tamam = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, yenile) => AlertDialog(
          title: const Text('Karar ver'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${s.ciftlik} · ${s.donem}', style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(s.baslik, style: const TextStyle(fontSize: 13, color: Renk.soluk)),
              const SizedBox(height: 12),
              TextField(
                controller: t,
                maxLines: 3,
                minLines: 2,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Alınan karar', helperText: 'KVKK: kişi adı yazılmaz; rol ve birim yazılır.'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await showDatePicker(
                      context: c, initialDate: kontrol, firstDate: n, lastDate: DateTime(n.year + 3, 12, 31));
                  if (d != null) yenile(() => kontrol = d);
                },
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text('Kontrol tarihi: ${tarihKisa(kontrol)}'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    final karar = t.text.trim();
    if (tamam != true || karar.isEmpty) return;
    final g = s.gosterge.isEmpty ? s.baslik : s.gosterge;
    await _islem(() => VeriDeposu.ben.kararEkle(sapma: s, gosterge: g, karar: karar, kontrol: kontrol), 'Karar kaydedildi.');
  }

  Future<void> _kararSil(YonetimKarari k) async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Kararı sil'),
        content: Text('"${k.karar}" kararı silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
        ],
      ),
    );
    if (evet == true) await _islem(() => VeriDeposu.ben.kararSil(k.id), 'Karar silindi.');
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: widget.gomulu ? null : AppBar(title: const Text('Yönetim Değerlendirmesi'), bottom: _sekmeler),
          body: _sar(FutureBuilder<CiftlikRaporu?>(
            future: _muhasebe,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              final v = VeriDeposu.ben.veri ?? widget.veri;
              final r = snap.data;
              final h1 = GelirGiderHavuzu.hesapla(
                  faturalar: v.mali.gelirGider, muhasebe: r, mtKgMaliyet: mtKgMaliyetleri(v), yil: Donem.yil);
              final mt = maliyetTakipVerisi();
              final sap = r == null || h1.sonMuhasebeAyi == 0
                  ? const <Sapma>[]
                  : sapmalar(
                      muhasebe: r,
                      suru: v.suruHareketleri,
                      faturalar: v.mali.gelirGider,
                      yil: h1.yil,
                      sonAy: h1.sonMuhasebeAyi,
                      mt: mt,
                      tam: v.ciftlikRaporTam,
                      yilIci: true);
              return TabBarView(children: [
                _MevcutDurum(v: v, h1: h1),
                _Sapmalar(liste: sapmaSiniflandir(sap), kararlar: _kararlar ?? const [], kararVer: _kararVer),
                _Kaldiraclar(v: v),
                _Kararlar(
                  kararlar: _kararlar,
                  hata: _kararHata,
                  yenile: _kararlariYukle,
                  sil: _kararSil,
                  sonDeger: (k) => r == null ? null : _sonDeger(k, r, mt, h1.yil, h1.sonMuhasebeAyi),
                ),
              ]);
            },
          )),
        ),
      );

  static const _sekmeler = TabBar(isScrollable: true, tabs: [
    Tab(text: 'Mevcut durum'),
    Tab(text: 'Sapmalar'),
    Tab(text: 'Kaldıraçlar'),
    Tab(text: 'Kararlar'),
  ]);

  Widget _sar(Widget g) => widget.gomulu ? gomuluSekmeler(sekmeler: _sekmeler, govde: g) : g;
}

/// Kararın göstergesinin son kesin aydaki değeri (karar ayından sonraki aylar arasında en yenisi).
(int, int, double)? _sonDeger(YonetimKarari k, CiftlikRaporu r, MaliyetTakip? mt, int yil, int sonAy) {
  for (var i = 0; i < 24 && sonAy > 0; i++) {
    final t = DateTime(yil, sonAy - i);
    if (t.year * 12 + t.month <= k.yil * 12 + k.ay) break;
    final d = sapmaGostergeDegeri(gosterge: k.gosterge, ciftlik: k.ciftlik, yil: t.year, ay: t.month, muhasebe: r, mt: mt);
    if (d != null) return (t.year, t.month, d);
  }
  return null;
}

String _degerYaz(String gosterge, double v) =>
    gosterge.startsWith('sut') ? '${sayi(v, ondalik: 2)} ₺/L' : _mn(v);

class _MevcutDurum extends StatelessWidget {
  const _MevcutDurum({required this.v, required this.h1});
  final RaporVerisi v;
  final GelirGiderHavuzu h1;

  @override
  Widget build(BuildContext context) {
    final t = h1.toplam();
    final d = veridenDegiskenler(v);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Panel(
        baslik: 'Değerlendirme çerçevesi',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text(
              '1. Dış çevre okunur: jeopolitik riskler, uzun vadeli eğilimler, lokal krizler.\n'
              '2. İç yapı ölçülür: mevcut durum, bilanço, kaldıraç parametreleri.\n'
              '3. Karar yönetilir: sapmaya bağlı kararlar ve sonuçlarının takibi, strateji planı (Bütçe ve Hedef).\n'
              'Her sapma kaynağına göre ele alınır: kalıcı eğilime yapısal karar, dönemsel dalgalanmaya zamanlama, lokal krize operasyonel müdahale.',
              style: TextStyle(fontSize: 13, height: 1.4)),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => launchUrl(Uri.parse(_panoBaglantisi), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Stratejik çerçeve panosunu aç'),
            ),
          ),
        ]),
      ),
      Panel(
        baslik: 'Mevcut durum – ${h1.yil}',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Satir('Konsolide net sonuç (ESK hariç)', _mn(t.net), renk: t.net >= 0 ? Renk.yesil : Renk.kirmizi),
          _Satir('Ziraat', _mn(h1.toplam(kol: Kol.ziraat).net)),
          _Satir('Hayvancılık', _mn(h1.toplam(kol: Kol.hayvancilik).net)),
          const SizedBox(height: 6),
          const Text(
              'Bilanço (varlık ve devir bakiyeleri) bu bölümde henüz yoktur; varlık değerleri muhasebe veya SAP kaynağı bağlandığında eklenecektir.',
              style: TextStyle(fontSize: 12, color: Renk.soluk)),
        ]),
      ),
      Panel(
        baslik: 'Dış risk senaryoları',
        child: FutureBuilder(
          future: kayitliSenaryolar(),
          builder: (context, s) {
            final l = s.data ?? const [];
            if (l.isEmpty) {
              return const Text('Kayıtlı senaryo yok. Duyarlılık Analizi\'nde gübre, akaryakıt, yem ve süt fiyatı senaryoları kaydedilebilir.',
                  style: TextStyle(fontSize: 13, color: Renk.soluk));
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final x in l) _Satir(x.ad, _mn(x.etki(d)), renk: x.etki(d) >= 0 ? Renk.yesil : Renk.kirmizi),
            ]);
          },
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ButceEkran())),
        icon: const Icon(Icons.flag_outlined),
        label: const Text('Strateji planı: Bütçe ve Hedef'),
      ),
    ]);
  }
}

class _Sapmalar extends StatelessWidget {
  const _Sapmalar({required this.liste, required this.kararlar, required this.kararVer});
  final List<(Sapma, SapmaTuru)> liste;
  final List<YonetimKarari> kararlar;
  final void Function(Sapma) kararVer;

  @override
  Widget build(BuildContext context) {
    if (liste.isEmpty) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Seçili yılda kesinleşmiş muhasebe ayı olmadığı için sapma listesi oluşmadı.', textAlign: TextAlign.center)));
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final tur in SapmaTuru.values)
        if (liste.any((x) => x.$2 == tur))
          Panel(
            baslik: '${sapmaTuruAdi[tur]} (${liste.where((x) => x.$2 == tur).length})',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(sapmaTuruMudahale[tur]!, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
              for (final (s, t) in liste)
                if (t == tur) _SapmaSatiri(s: s, karar: kararlar.where((k) => k.sapmaya(s)).firstOrNull, kararVer: kararVer),
            ]),
          ),
    ]);
  }
}

class _SapmaSatiri extends StatelessWidget {
  const _SapmaSatiri({required this.s, required this.karar, required this.kararVer});
  final Sapma s;
  final YonetimKarari? karar;
  final void Function(Sapma) kararVer;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Satir('${s.ciftlik} · ${s.baslik}', s.donem),
          if (karar != null)
            Text('Karar: ${karar!.karar} · kontrol ${tarihKisa(karar!.kontrol)}',
                style: const TextStyle(fontSize: 12.5, color: Renk.ana, fontWeight: FontWeight.w500))
          else if (!s.tekSeferlik)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => kararVer(s),
                icon: const Icon(Icons.gavel_outlined, size: 18),
                label: const Text('Karar ver'),
              ),
            ),
          const Divider(height: 8),
        ]),
      );
}

/// Kararlar: sapma ayındaki değer ile kararın ardından gelen son kesin ayın değeri yan yana; kontrol tarihi gelenler üstte.
class _Kararlar extends StatelessWidget {
  const _Kararlar({required this.kararlar, required this.hata, required this.yenile, required this.sil, required this.sonDeger});
  final List<YonetimKarari>? kararlar;
  final String? hata;
  final Future<void> Function() yenile;
  final void Function(YonetimKarari) sil;
  final (int, int, double)? Function(YonetimKarari) sonDeger;

  @override
  Widget build(BuildContext context) {
    if (kararlar == null) {
      if (hata == null) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Kararlar yüklenemedi: $hata', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: yenile, icon: const Icon(Icons.refresh), label: const Text('Tekrar dene')),
          ]),
        ),
      );
    }
    final bugun = DateTime.now();
    final l = [...kararlar!]..sort((a, b) => a.kontrol.compareTo(b.kontrol));
    return RefreshIndicator(
      onRefresh: yenile,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Sapmalar sekmesinde "Karar ver" ile kaydedilir. Kontrol tarihi gelen kararlar üstte; '
            'sapma ayındaki değer ile kararın ardından gelen son kesin ay karşılaştırılır.',
            style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
        const SizedBox(height: 8),
        if (l.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Text('Henüz kayıtlı karar yok.', textAlign: TextAlign.center)),
        for (final k in l) _KararKarti(k: k, son: sonDeger(k), geldi: !k.kontrol.isAfter(bugun), sil: () => sil(k)),
      ]),
    );
  }
}

class _KararKarti extends StatelessWidget {
  const _KararKarti({required this.k, required this.son, required this.geldi, required this.sil});
  final YonetimKarari k;
  final (int, int, double)? son;
  final bool geldi;
  final VoidCallback sil;

  @override
  Widget build(BuildContext context) {
    final once = k.deger, s = son;
    final fark = once != null && once != 0 && s != null ? (s.$3 / once - 1) * 100 : null;
    return Panel(
      baslik: '${k.ciftlik} · ${raporAylari[(k.ay - 1).clamp(0, 11)]} ${k.yil}',
      eylem: IconButton(icon: const Icon(Icons.delete_outline, size: 20), tooltip: 'Sil', onPressed: sil),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(k.baslik, style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
        const SizedBox(height: 4),
        Text(k.karar, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        if (once != null) _Satir('Sapma ayındaki değer', _degerYaz(k.gosterge, once)),
        if (s != null)
          _Satir('Son kesin ay (${raporAylari[s.$2 - 1]} ${s.$1})',
              '${_degerYaz(k.gosterge, s.$3)}${fark == null ? '' : ' (${fark >= 0 ? '+' : '−'}%${sayi(fark.abs(), ondalik: 1)})'}',
              renk: fark == null ? null : (fark <= 0 ? Renk.yesil : Renk.kirmizi))
        else
          const _Satir('Son kesin ay', 'Karardan sonra kesinleşmiş ay yok'),
        _Satir('Kontrol tarihi', geldi ? '${tarihKisa(k.kontrol)} · kontrol zamanı geldi' : tarihKisa(k.kontrol),
            renk: geldi ? Renk.turuncu : null),
      ]),
    );
  }
}

class _Kaldiraclar extends StatelessWidget {
  const _Kaldiraclar({required this.v});
  final RaporVerisi v;

  @override
  Widget build(BuildContext context) {
    final d = [...veridenDegiskenler(v)]..sort((a, b) => b.baz.abs().compareTo(a.baz.abs()));
    if (d.isEmpty) return const Center(child: Text('Gelir / gider verisi bulunamadı.'));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Panel(
        baslik: 'Net sonucu en çok etkileyen kalemler',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('%10\'luk olumsuz değişimin net sonuca etkisi', style: TextStyle(fontSize: 12, color: Renk.soluk)),
          for (final x in d.take(5)) _Satir(x.ad, _mn(-x.baz.abs() / 10), renk: Renk.kirmizi),
        ]),
      ),
    ]);
  }
}

class _Satir extends StatelessWidget {
  const _Satir(this.etiket, this.deger, {this.renk});
  final String etiket, deger;
  final Color? renk;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(etiket, style: const TextStyle(color: Renk.soluk, fontSize: 14))),
          const SizedBox(width: 8),
          Flexible(
              child: Text(deger,
                  textAlign: TextAlign.right, style: TextStyle(color: renk ?? Renk.yazi, fontSize: 14, fontWeight: FontWeight.w500))),
        ]),
      );
}
