import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/birlesik_panel_servisi.dart';
import '../tema.dart';
import '../veri/birlesik_panel.dart';
import '../veri/model.dart';

/// Birleşik Panel: Hayvancılık, Tarım ve Mali göstergeleri tek ekranda; aynı verinin bütün kaynak dosyalardaki
/// değerleri yan yana, farklı olanlar kırmızı. Eski menüler yerinde durur; bu ekran yalnızca okur.
class BirlesikPanelEkran extends StatefulWidget {
  const BirlesikPanelEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<BirlesikPanelEkran> createState() => _BirlesikPanelEkranState();
}

class _BirlesikPanelEkranState extends State<BirlesikPanelEkran> {
  late Future<BirlesikPanel> _f = BirlesikPanelServisi.hazirla();
  PanelAlani? _alan;
  String? _ciftlik;
  int? _yil;

  /// null: bütün aylar; 0: yalnızca yıllık satırlar.
  int? _ay;
  bool _yalnizTutarsiz = false;

  void _yenile() => setState(() => _f = BirlesikPanelServisi.hazirla(yenile: true));

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Birleşik Panel'),
            actions: [IconButton(tooltip: 'Kaynakları yeniden oku', onPressed: _yenile, icon: const Icon(Icons.refresh))],
            bottom: TabBar(tabs: [
              const Tab(text: 'Göstergeler'),
              Tab(
                child: ListenableBuilder(
                  listenable: PanelDegisiklikServisi.ben,
                  builder: (_, __) {
                    final n = PanelDegisiklikServisi.ben.gorulmemis;
                    return Text(n > 0 ? 'Değişiklikler ($n)' : 'Değişiklikler');
                  },
                ),
              ),
            ]),
          ),
          body: FutureBuilder<BirlesikPanel>(
            future: _f,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Kaynak dosyalar okunuyor…'),
                ]));
              }
              if (s.hasError || s.data == null) {
                return Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('Panel kurulamadı: ${s.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _yenile, child: const Text('Yeniden dene')),
                  ]),
                ));
              }
              final p = s.data!;
              return TabBarView(children: [_gostergeler(p), const _Degisiklikler()]);
            },
          ),
        ),
      );

  Widget _gostergeler(BirlesikPanel p) {
    final l = p.suz(alan: _alan, ciftlik: _ciftlik, yil: _yil, ay: _ay, yalnizTutarsiz: _yalnizTutarsiz);
    final tum = p.suz(alan: _alan, ciftlik: _ciftlik, yil: _yil, ay: _ay);
    final tutarsiz = tum.where((x) => x.tutarsiz).length;
    final aylar = <int>{for (final x in p.satirlar) if (_yil == null || x.yil == _yil) x.ay}.toList()..sort();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 32),
      itemCount: l.length + 2,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Suzgecler(
              alan: _alan,
              ciftlik: _ciftlik,
              yil: _yil,
              ay: _ay,
              yalnizTutarsiz: _yalnizTutarsiz,
              ciftlikler: p.ciftlikler,
              yillar: p.yillar,
              aylar: aylar,
              degisti: (alan, ciftlik, yil, ay, yt) => setState(() {
                _alan = alan;
                _ciftlik = ciftlik;
                if (yil != _yil) ay = null;
                _yil = yil;
                _ay = ay;
                _yalnizTutarsiz = yt;
              }),
            ),
            const SizedBox(height: 10),
            Row(children: [
              _Ozet('Karşılaştırılan', '${tum.where((x) => !x.bilgi).length}', Renk.mavi, Renk.maviAcik),
              const SizedBox(width: 8),
              _Ozet('Tutarsız', '$tutarsiz', tutarsiz > 0 ? Renk.kirmizi : Renk.yesil, tutarsiz > 0 ? Renk.kirmiziAcik : Renk.yesilAcik),
              const SizedBox(width: 8),
              ListenableBuilder(
                listenable: PanelDegisiklikServisi.ben,
                builder: (_, __) {
                  final n = PanelDegisiklikServisi.ben.gorulmemis;
                  return _Ozet('Yeni değişiklik', '$n', n > 0 ? Renk.amber : Renk.soluk, n > 0 ? Renk.amberAcik : Renk.zemin);
                },
              ),
            ]),
            if (p.hatalar.isNotEmpty) ...[
              const SizedBox(height: 8),
              _Uyari('Okunamayan kaynaklar: ${p.hatalar.keys.join(', ')}. Bu kaynakların değerleri panelde yok.'),
            ],
            const SizedBox(height: 8),
          ]);
        }
        if (i == l.length + 1) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              l.isEmpty
                  ? 'Bu süzgeçle karşılaştırılabilecek gösterge yok.'
                  : 'Kırmızı: aynı veri kaynak dosyalarda farklı. Hiçbir kaynak esas alınmaz; düzeltilecek dosyaya siz karar verirsiniz. '
                      'Değerleme satırlarında iki değer bilerek farklıdır (maliyet bazlı ve piyasa bazlı sayfalar).',
              style: const TextStyle(fontSize: 12, color: Renk.soluk),
            ),
          );
        }
        return _SatirKarti(l[i - 1]);
      },
    );
  }
}

class _Suzgecler extends StatelessWidget {
  const _Suzgecler({
    required this.alan,
    required this.ciftlik,
    required this.yil,
    required this.ay,
    required this.yalnizTutarsiz,
    required this.ciftlikler,
    required this.yillar,
    required this.aylar,
    required this.degisti,
  });

  final PanelAlani? alan;
  final String? ciftlik;
  final int? yil, ay;
  final bool yalnizTutarsiz;
  final List<String> ciftlikler;
  final List<int> yillar, aylar;
  final void Function(PanelAlani?, String?, int?, int?, bool) degisti;

  static const _ayAd = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

  @override
  Widget build(BuildContext context) {
    Widget acilir<T>(String etiket, T? deger, List<(T?, String)> secenekler, void Function(T?) sec) => Expanded(
          child: DropdownButtonFormField<T?>(
            key: ValueKey('$etiket|$deger'),
            initialValue: secenekler.any((s) => s.$1 == deger) ? deger : null,
            isExpanded: true,
            decoration: InputDecoration(labelText: etiket, isDense: true, border: const OutlineInputBorder()),
            items: [for (final s in secenekler) DropdownMenuItem<T?>(value: s.$1, child: Text(s.$2, overflow: TextOverflow.ellipsis))],
            onChanged: sec,
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final a in [null, ...PanelAlani.values])
          ChoiceChip(
            label: Text(a?.ad ?? 'Tümü'),
            selected: alan == a,
            onSelected: (_) => degisti(a, ciftlik, yil, ay, yalnizTutarsiz),
          ),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        acilir<String>('Çiftlik', ciftlik, [(null, 'Tümü'), for (final c in ciftlikler) (c, c)],
            (v) => degisti(alan, v, yil, ay, yalnizTutarsiz)),
        const SizedBox(width: 8),
        acilir<int>('Yıl', yil, [(null, 'Tümü'), for (final y in yillar) (y, '$y')], (v) => degisti(alan, ciftlik, v, ay, yalnizTutarsiz)),
        const SizedBox(width: 8),
        acilir<int>('Dönem', ay, [
          (null, 'Tümü'),
          for (final a in aylar.reversed) (a, a == 0 ? 'Yıllık' : _ayAd[a - 1]),
        ], (v) => degisti(alan, ciftlik, yil, v, yalnizTutarsiz)),
      ]),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Yalnızca tutarsız olanlar'),
        value: yalnizTutarsiz,
        onChanged: (v) => degisti(alan, ciftlik, yil, ay, v),
      ),
    ]);
  }
}

class _Ozet extends StatelessWidget {
  const _Ozet(this.baslik, this.deger, this.renk, this.zemin);
  final String baslik, deger;
  final Color renk, zemin;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(color: zemin, borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(deger, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: renk)),
            const SizedBox(height: 2),
            Text(baslik, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
          ]),
        ),
      );
}

class _Uyari extends StatelessWidget {
  const _Uyari(this.yazi);
  final String yazi;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Renk.amberAcik, borderRadius: BorderRadius.circular(8)),
        child: Text(yazi, style: const TextStyle(fontSize: 12.5, color: Renk.amber)),
      );
}

class _SatirKarti extends StatelessWidget {
  const _SatirKarti(this.s);
  final PanelSatiri s;

  @override
  Widget build(BuildContext context) {
    final kirmizi = s.tutarsiz;
    final baslik = [s.gosterge, if (s.kalem.isNotEmpty) s.kalem].join(' · ');
    final fark = s.enBuyuk - s.enKucuk;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kirmizi ? Renk.kirmiziAcik : Renk.kart,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kirmizi ? Renk.kirmizi : Renk.cizgi),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(baslik, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text('${s.ciftlik} · ${s.donem} · ${s.alan.ad}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            ]),
          ),
          if (s.karsilastirilir)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: s.bilgi ? Renk.maviAcik : (kirmizi ? Renk.kirmizi : Renk.yesilAcik),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                s.bilgi
                    ? 'Fark ${sayi(fark)}'
                    : kirmizi
                        ? 'Fark %${sayi(s.farkOrani * 100, ondalik: 1)}'
                        : 'Tutarlı',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: s.bilgi ? Renk.mavi : (kirmizi ? Colors.white : Renk.yesil)),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        for (final d in s.degerler)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d.kaynak, style: const TextStyle(fontSize: 13)),
                  if (d.not.isNotEmpty) Text(d.not, style: const TextStyle(fontSize: 11, color: Renk.soluk)),
                ]),
              ),
              const SizedBox(width: 8),
              Text('${sayi(d.deger, ondalik: d.ondalik)} ${d.birim}',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: kirmizi && (d.deger == s.enBuyuk || d.deger == s.enKucuk) ? Renk.kirmizi : Renk.yazi)),
            ]),
          ),
        if (kirmizi && s.olasiNeden.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Olası neden: ${s.olasiNeden}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk, fontStyle: FontStyle.italic)),
          ),
      ]),
    );
  }
}

class _Degisiklikler extends StatelessWidget {
  const _Degisiklikler();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: PanelDegisiklikServisi.ben,
        builder: (context, _) {
          final s = PanelDegisiklikServisi.ben;
          final l = s.liste;
          return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
            const Text(
              'Kaynak dosyalarda kapanmış bir dönemin değeri sonradan değişirse burada görünür (ör. 10 yazılan hücrenin 15 yapılması). '
              'Karşılaştırma bu cihazda saklanan son görüntüyle yapılır; değişikliği kimin yaptığı bilinmez ve kaydedilmez.',
              style: TextStyle(fontSize: 12.5, color: Renk.soluk),
            ),
            const SizedBox(height: 10),
            if (s.gorulmemis > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(onPressed: s.hepsiGoruldu, icon: const Icon(Icons.done_all), label: const Text('Tümünü görüldü say')),
              ),
            if (l.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Text('Henüz değişiklik yok. İlk açılışta kaynakların görüntüsü alınır; sonraki açılışlarda farklar burada listelenir.',
                    textAlign: TextAlign.center),
              ),
            for (final d in l)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: d.gorulmedi ? Renk.amberAcik : Renk.kart,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: d.gorulmedi ? Renk.amber : Renk.cizgi),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text([d.gosterge, if (d.kalem.isNotEmpty) d.kalem].join(' · '), style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${d.ciftlik} · ${d.donem} · ${d.alan}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                  const SizedBox(height: 6),
                  Text(
                    d.yeni == null
                        ? 'Değer kaynaktan silinmiş (önceki: ${sayi(d.eski)} ${d.birim})'
                        : '${sayi(d.eski, ondalik: 2)} → ${sayi(d.yeni, ondalik: 2)} ${d.birim}'
                            '  (${(d.yeni! - (d.eski ?? 0)) >= 0 ? '+' : '−'}${sayi(((d.yeni! - (d.eski ?? 0))).abs(), ondalik: 2)})',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text('Kaynak: ${d.kaynak} · fark edildiği gün ${tarihKisa(d.zaman)}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
                ]),
              ),
          ]);
        },
      );
}
