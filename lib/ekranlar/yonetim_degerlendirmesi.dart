import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bicim.dart';
import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/degerlendirme.dart';
import '../veri/havuz.dart';
import '../veri/karne_sapma.dart';
import '../veri/model.dart';
import 'duyarlilik.dart';
import 'net_sonuc.dart' show mtKgMaliyetleri;
import 'ortak_kaynaklar.dart' show ButceEkran;
import 'urun_karlilik.dart' show maliyetTakipVerisi;

/// Claude'daki stratejik çerçeve panosu (yalnızca sahibin hesabıyla açılır).
const _panoBaglantisi = 'https://claude.ai/artifact/EFRXvUkSAx1uU23NTMhS8B';

String _mn(double v) => '${v < 0 ? '−' : ''}${sayi(v.abs() / 1e6, ondalik: 2)} mn ₺';

/// Asistan › Yönetim Değerlendirmesi: mevcut durum, sapmaların kaynağına göre sınıflandırılması,
/// kaldıraç parametreleri, varsayım kaydı ve karar defteri. Rakamlar uygulamanın kendi kaynaklarından gelir.
class YonetimDegerlendirmesiEkran extends StatefulWidget {
  const YonetimDegerlendirmesiEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<YonetimDegerlendirmesiEkran> createState() => _YonetimDegerlendirmesiEkranState();
}

class _YonetimDegerlendirmesiEkranState extends State<YonetimDegerlendirmesiEkran> {
  late final Future<CiftlikRaporu?> _muhasebe =
      CiftlikRaporu.yukle().then<CiftlikRaporu?>((r) => r).catchError((Object _) => null);

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Yönetim Değerlendirmesi'),
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(text: 'Mevcut durum'),
              Tab(text: 'Sapmalar'),
              Tab(text: 'Kaldıraçlar'),
              Tab(text: 'Varsayımlar'),
              Tab(text: 'Karar defteri'),
            ]),
          ),
          body: FutureBuilder<CiftlikRaporu?>(
            future: _muhasebe,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              final v = VeriDeposu.ben.veri ?? widget.veri;
              final r = snap.data;
              final h1 = GelirGiderHavuzu.hesapla(
                  faturalar: v.mali.gelirGider, muhasebe: r, mtKgMaliyet: mtKgMaliyetleri(v), yil: Donem.yil);
              final sap = r == null || h1.sonMuhasebeAyi == 0
                  ? const <Sapma>[]
                  : sapmalar(
                      muhasebe: r,
                      suru: v.suruHareketleri,
                      faturalar: v.mali.gelirGider,
                      yil: h1.yil,
                      sonAy: h1.sonMuhasebeAyi,
                      mt: maliyetTakipVerisi(),
                      tam: v.ciftlikRaporTam,
                      yilIci: true);
              return TabBarView(children: [
                _MevcutDurum(v: v, h1: h1),
                _Sapmalar(liste: sapmaSiniflandir(sap)),
                _Kaldiraclar(v: v),
                const _KayitListesi(
                  anahtar: 'yd_varsayimlar',
                  aciklama: 'Yerleşik uygulamaları varsayım olarak yazın ve veriyle sınayın. '
                      'Örnek: "Kaba yemi kendimiz üretmek satın almaktan ucuzdur."',
                  alanlar: [
                    ('varsayim', 'Varsayım', null),
                    ('kanit', 'Sınama verisi / kaynak', null),
                    ('durum', 'Durum', ['Sınanacak', 'Doğrulandı', 'Çürütüldü']),
                  ],
                ),
                const _KayitListesi(
                  anahtar: 'yd_kararlar',
                  aciklama: 'Her stratejik karar gerekçesiyle kaydedilir. KVKK: kişi adı yazılmaz, yalnızca rol ve birim yazılır.',
                  alanlar: [
                    ('konu', 'Konu', null),
                    ('hipotez', 'Hipotez', null),
                    ('kanit', 'Kanıt (veri kaynağı)', null),
                    ('karsi', 'Karşı argüman', null),
                    ('karar', 'Karar', null),
                    ('gozden', 'Gözden geçirme tarihi', null),
                  ],
                ),
              ]);
            },
          ),
        ),
      );
}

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
              '3. Karar yönetilir: varsayım kaydı, karar defteri, strateji planı (Bütçe ve Hedef).\n'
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
  const _Sapmalar({required this.liste});
  final List<(Sapma, SapmaTuru)> liste;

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
                if (t == tur) _Satir('${s.ciftlik} · ${s.baslik}', s.donem),
            ]),
          ),
    ]);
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

/// Telefonda (SharedPreferences) yıl bazında tutulan basit kayıt listesi.
class _KayitListesi extends StatefulWidget {
  const _KayitListesi({required this.anahtar, required this.aciklama, required this.alanlar});
  final String anahtar, aciklama;
  final List<(String, String, List<String>?)> alanlar;

  @override
  State<_KayitListesi> createState() => _KayitListesiState();
}

class _KayitListesiState extends State<_KayitListesi> {
  List<DegerlendirmeKaydi> _l = [];
  String get _anahtar => '${widget.anahtar}_${Donem.yil}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _l = DegerlendirmeKaydi.listeOku(p.getString(_anahtar)));
    });
  }

  Future<void> _yaz() async => (await SharedPreferences.getInstance()).setString(_anahtar, DegerlendirmeKaydi.listeYaz(_l));

  Future<void> _duzenle([int? i]) async {
    final eski = i == null ? null : _l[i];
    final t = {for (final a in widget.alanlar) a.$1: TextEditingController(text: eski?[a.$1] ?? '')};
    final secim = {for (final a in widget.alanlar) if (a.$3 != null) a.$1: (eski?[a.$1] ?? '').isEmpty ? a.$3!.first : eski![a.$1]};
    final tamam = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, yenile) => AlertDialog(
          title: Text(i == null ? 'Yeni kayıt' : 'Kaydı düzenle'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final a in widget.alanlar)
                a.$3 == null
                    ? TextField(controller: t[a.$1], maxLines: null, decoration: InputDecoration(labelText: a.$2))
                    : DropdownButtonFormField<String>(
                        initialValue: secim[a.$1],
                        decoration: InputDecoration(labelText: a.$2),
                        items: [for (final o in a.$3!) DropdownMenuItem(value: o, child: Text(o))],
                        onChanged: (x) => yenile(() => secim[a.$1] = x ?? a.$3!.first),
                      ),
            ]),
          ),
          actions: [
            if (i != null) TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Sil')),
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
          ],
        ),
      ),
    );
    if (tamam == null) return;
    setState(() {
      if (tamam) {
        final k = DegerlendirmeKaydi({
          for (final a in widget.alanlar) a.$1: a.$3 == null ? t[a.$1]!.text.trim() : secim[a.$1]!,
        });
        if (i == null) {
          _l.add(k);
        } else {
          _l[i] = k;
        }
      } else if (i != null) {
        _l.removeAt(i);
      }
    });
    await _yaz();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton(onPressed: _duzenle, child: const Icon(Icons.add)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 88), children: [
          Text(widget.aciklama, style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
          const SizedBox(height: 8),
          for (var i = 0; i < _l.length; i++)
            Panel(
              baslik: _l[i][widget.alanlar.first.$1],
              eylem: IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _duzenle(i)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final a in widget.alanlar.skip(1))
                  if (_l[i][a.$1].isNotEmpty) _Satir(a.$2, _l[i][a.$1]),
              ]),
            ),
        ]),
      );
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
