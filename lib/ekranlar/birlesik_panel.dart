import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/birlesik_panel_servisi.dart';
import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/birlesik_panel.dart';
import 'bilesenler.dart';
import '../veri/denge.dart';
import '../veri/guncelleme_izleme.dart';
import '../veri/model.dart';
import '../veri/sistem.dart';

/// Birleşik Panel: Hayvancılık, Tarım ve Mali göstergeleri tek ekranda; aynı verinin bütün kaynak dosyalardaki
/// değerleri yan yana, farklı olanlar kırmızı. Eski menüler yerinde durur; bu ekran yalnızca okur.
class BirlesikPanelEkran extends StatefulWidget {
  const BirlesikPanelEkran({super.key, required this.veri, this.gomulu = false});
  final RaporVerisi veri;
  final bool gomulu;

  @override
  State<BirlesikPanelEkran> createState() => _BirlesikPanelEkranState();
}

class _BirlesikPanelEkranState extends State<BirlesikPanelEkran> {
  late Future<BirlesikPanel> _f = BirlesikPanelServisi.hazirla();
  PanelAlani? _alan;
  String? _ciftlik;
  /// Uygulamada seçili yıl (Yıllar ekranı); panel yalnızca bu yılın verisini gösterir.
  final int _yil = Donem.yil;

  /// null: bütün aylar; 0: yalnızca yıllık satırlar.
  int? _ay;
  bool _yalnizTutarsiz = false;

  void _yenile() => setState(() => _f = BirlesikPanelServisi.hazirla(yenile: true));

  String? _dengeTur;

  /// Özet kutusu süzgeci: Denge sekmesinde 't' tutmayan, 'e' veri eksik; Veri tazeliği sekmesinde 'g' geride, 'b' boş ay.
  String _dengeSecim = '', _tazelikSecim = '';

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: widget.gomulu
              ? null
              : AppBar(
                  title: Text('Birleşik Panel · $_yil'),
                  actions: [IconButton(tooltip: 'Kaynakları yeniden oku', onPressed: _yenile, icon: const Icon(Icons.refresh))],
                  bottom: _sekmeler(),
                ),
          body: _sar(FutureBuilder<BirlesikPanel>(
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
              return Column(children: [
                _VeriZamani(veri: VeriDeposu.ben.veri ?? widget.veri),
                Expanded(child: TabBarView(children: [_gostergeler(p), _dengeler(p), _tazelik(p), const _Degisiklikler()])),
              ]);
            },
          )),
        ),
      );

  PreferredSizeWidget _sekmeler() => TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
        const Tab(text: 'Göstergeler'),
        const Tab(text: 'Denge'),
        const Tab(text: 'Veri tazeliği'),
        Tab(
          child: ListenableBuilder(
            listenable: PanelDegisiklikServisi.ben,
            builder: (_, __) {
              final n = PanelDegisiklikServisi.ben.gorulmemis;
              return Text(n > 0 ? 'Değişiklikler ($n)' : 'Değişiklikler');
            },
          ),
        ),
      ]);

  /// Gömülü görünümde sekme çubuğunun yanında yenileme düğmesi de yer alır.
  Widget _sar(Widget g) => widget.gomulu
      ? gomuluSekmeler(
          sekmeler: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Row(children: [
              Expanded(child: _sekmeler()),
              IconButton(tooltip: 'Kaynakları yeniden oku', onPressed: _yenile, icon: const Icon(Icons.refresh, color: Colors.white)),
            ]),
          ),
          govde: g)
      : g;

  Widget _gostergeler(BirlesikPanel p) {
    final l = p.suz(alan: _alan, ciftlik: _ciftlik, yil: _yil, ay: _ay, yalnizTutarsiz: _yalnizTutarsiz);
    final tum = p.suz(alan: _alan, ciftlik: _ciftlik, yil: _yil, ay: _ay);
    final tutarsiz = tum.where((x) => x.tutarsiz).length;
    final aylar = <int>{for (final x in p.satirlar) if (x.yil == _yil) x.ay}.toList()..sort();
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
                _ay = ay;
                _yalnizTutarsiz = yt;
              }),
            ),
            const SizedBox(height: 10),
            Row(children: [
              _Ozet('Karşılaştırılan', '${tum.where((x) => !x.bilgi).length}', Renk.mavi, Renk.maviAcik,
                  dokun: () => setState(() => _yalnizTutarsiz = false), secili: !_yalnizTutarsiz),
              const SizedBox(width: 8),
              _Ozet('Tutarsız', '$tutarsiz', tutarsiz > 0 ? Renk.kirmizi : Renk.yesil, tutarsiz > 0 ? Renk.kirmiziAcik : Renk.yesilAcik,
                  dokun: () => setState(() => _yalnizTutarsiz = !_yalnizTutarsiz), secili: _yalnizTutarsiz),
              const SizedBox(width: 8),
              ListenableBuilder(
                listenable: PanelDegisiklikServisi.ben,
                builder: (_, __) {
                  final n = PanelDegisiklikServisi.ben.gorulmemis;
                  return _Ozet('Yeni değişiklik', '$n', n > 0 ? Renk.amber : Renk.soluk, n > 0 ? Renk.amberAcik : Renk.zemin,
                      dokun: () => DefaultTabController.of(context).animateTo(3));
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

  Widget _dengeler(BirlesikPanel p) {
    final tum = p.dengeSuz(tur: _dengeTur, ciftlik: _ciftlik, yil: _yil, ay: _ay);
    final l = [
      for (final d in tum)
        if (_dengeSecim == 't'
            ? d.tutarsiz
            : _dengeSecim == 'e'
                ? d.eksik.isNotEmpty
                : (!_yalnizTutarsiz || d.tutarsiz || d.eksik.isNotEmpty))
          d
    ];
    final tutmayan = tum.where((d) => d.tutarsiz).length, eksik = tum.where((d) => d.eksik.isNotEmpty).length;
    final aylar = <int>{for (final d in p.denge) if (d.yil == _yil) d.ay}.toList()..sort();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 32),
      itemCount: l.length + 2,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in const [null, 'Sürü dengesi', 'Yem dengesi', 'Kâr/zarar dengesi'])
                ChoiceChip(label: Text(t ?? 'Tümü'), selected: _dengeTur == t, onSelected: (_) => setState(() => _dengeTur = t)),
            ]),
            const SizedBox(height: 10),
            _Suzgecler(
              alanGoster: false,
              alan: _alan,
              ciftlik: _ciftlik,
              yil: _yil,
              ay: _ay,
              yalnizTutarsiz: _yalnizTutarsiz,
              tutarsizYazi: 'Yalnızca tutmayan ve eksik olanlar',
              ciftlikler: {for (final d in p.denge) d.ciftlik}.toList(),
              yillar: {for (final d in p.denge) d.yil}.toList()..sort((a, b) => b.compareTo(a)),
              aylar: aylar,
              degisti: (alan, ciftlik, yil, ay, yt) => setState(() {
                _ciftlik = ciftlik;
                _ay = ay;
                _yalnizTutarsiz = yt;
              }),
            ),
            const SizedBox(height: 10),
            Row(children: [
              _Ozet('Kontrol', '${tum.where((d) => d.hesaplanir).length}', Renk.mavi, Renk.maviAcik,
                  dokun: () => setState(() => _dengeSecim = ''), secili: _dengeSecim.isEmpty),
              const SizedBox(width: 8),
              _Ozet('Tutmayan', '$tutmayan', tutmayan > 0 ? Renk.kirmizi : Renk.yesil, tutmayan > 0 ? Renk.kirmiziAcik : Renk.yesilAcik,
                  dokun: () => setState(() => _dengeSecim = _dengeSecim == 't' ? '' : 't'), secili: _dengeSecim == 't'),
              const SizedBox(width: 8),
              _Ozet('Veri eksik', '$eksik', eksik > 0 ? Renk.amber : Renk.soluk, eksik > 0 ? Renk.amberAcik : Renk.zemin,
                  dokun: () => setState(() => _dengeSecim = _dengeSecim == 'e' ? '' : 'e'), secili: _dengeSecim == 'e'),
            ]),
            const SizedBox(height: 8),
          ]);
        }
        if (i == l.length + 1) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Açılış + girenler − çıkanlar = kapanış olmalı. Fark; kaydı unutulan doğum, ölüm, nakil, giriş ya da tüketimi gösterir. '
              'Yem dengesinde %1 (kantar ve yuvarlama) tolerans uygulanır.',
              style: TextStyle(fontSize: 12, color: Renk.soluk),
            ),
          );
        }
        return _DengeKarti(l[i - 1]);
      },
    );
  }

  Widget _tazelik(BirlesikPanel p) {
    final l = [
      for (final t in veriTazeligi(p.degerler, DateTime.now(), yil: _yil))
        if (_ciftlik == null || t.ciftlik == _ciftlik) t
    ];
    final gorunen = [
      for (final t in l)
        if (_tazelikSecim == 'g' ? t.geride > 0 : _tazelikSecim == 'b' ? t.eksikAylar.isNotEmpty : true) t
    ];
    final kaynaklar = <String, List<TazelikSatiri>>{};
    for (final t in gorunen) {
      (kaynaklar[t.kaynak] ??= []).add(t);
    }
    final geride = l.where((t) => t.geride > 0).length, bosluk = l.where((t) => t.eksikAylar.isNotEmpty).length;
    return ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 32), children: [
      const _GuncellemeDuzeni(),
      Row(children: [
        _Ozet('Kaynak × çiftlik', '${l.length}', Renk.mavi, Renk.maviAcik,
            dokun: () => setState(() => _tazelikSecim = ''), secili: _tazelikSecim.isEmpty),
        const SizedBox(width: 8),
        _Ozet('Geride kalan', '$geride', geride > 0 ? Renk.amber : Renk.yesil, geride > 0 ? Renk.amberAcik : Renk.yesilAcik,
            dokun: () => setState(() => _tazelikSecim = _tazelikSecim == 'g' ? '' : 'g'), secili: _tazelikSecim == 'g'),
        const SizedBox(width: 8),
        _Ozet('Ara ayı boş', '$bosluk', bosluk > 0 ? Renk.kirmizi : Renk.yesil, bosluk > 0 ? Renk.kirmiziAcik : Renk.yesilAcik,
            dokun: () => setState(() => _tazelikSecim = _tazelikSecim == 'b' ? '' : 'b'), secili: _tazelikSecim == 'b'),
      ]),
      const SizedBox(height: 6),
      const Text('Son kapanmış aya göre her kaynağın hangi aya kadar dolu olduğu. "Geride" olan dosya o ayın kapanışını bekletir.',
          style: TextStyle(fontSize: 12, color: Renk.soluk)),
      const SizedBox(height: 8),
      for (final e in kaynaklar.entries)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(10), border: Border.all(color: Renk.cizgi)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final t in e.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.ciftlik, style: const TextStyle(fontSize: 13)),
                      if (t.eksikAylar.isNotEmpty)
                        Text('Boş aylar: ${t.eksikAylar.map((a) => _SuzgeclerAy.ad(a)).join(', ')}',
                            style: const TextStyle(fontSize: 11.5, color: Renk.kirmizi)),
                    ]),
                  ),
                  Text(
                    t.geride == 0 ? '${t.sonDonem} ✓' : '${t.sonDonem} · ${t.geride} ay geride',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: t.geride == 0 ? Renk.yesil : (t.geride == 1 ? Renk.amber : Renk.kirmizi)),
                  ),
                ]),
              ),
          ]),
        ),
    ]);
  }
}

class _SuzgeclerAy {
  static String ad(int a) => _Suzgecler._ayAd[(a - 1).clamp(0, 11)];
}

class _DengeKarti extends StatelessWidget {
  const _DengeKarti(this.d);
  final DengeSatiri d;

  @override
  Widget build(BuildContext context) {
    final kirmizi = d.tutarsiz, eksik = d.eksik.isNotEmpty;
    String s(double v) => sayi(v);
    Widget satir(String ad, String deger, {bool kalin = false, Color? renk}) => Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(children: [
            Expanded(child: Text(ad, style: TextStyle(fontSize: 13, fontWeight: kalin ? FontWeight.w600 : FontWeight.normal))),
            Text(deger, style: TextStyle(fontSize: 13, fontWeight: kalin ? FontWeight.w700 : FontWeight.w500, color: renk ?? Renk.yazi)),
          ]),
        );
    final baslik = [d.tur, if (d.kalem.isNotEmpty) d.kalem].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: kirmizi ? Renk.kirmiziAcik : (eksik ? Renk.amberAcik : Renk.kart),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kirmizi ? Renk.kirmizi : (eksik ? Renk.amber : Renk.cizgi)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(baslik, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              const SizedBox(height: 2),
              Text('${d.ciftlik} · ${d.donem} · ${d.kaynak}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: eksik ? Renk.amber : (kirmizi ? Renk.kirmizi : Renk.yesilAcik),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              eksik ? 'Veri eksik' : (kirmizi ? 'Fark ${d.fark! > 0 ? '+' : '−'}${s(d.fark!.abs())} ${d.birim}' : 'Tutuyor'),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: eksik || kirmizi ? Colors.white : Renk.yesil),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        if (d.acilis != null) satir(d.acilisAdi, '${s(d.acilis!)} ${d.birim}'),
        for (final h in d.hareketler) satir('${h.$2 >= 0 ? '+' : '−'} ${h.$1}', s(h.$2.abs())),
        if (d.beklenen != null && d.hareketler.isNotEmpty) satir('= Olması gereken', '${s(d.beklenen!)} ${d.birim}', kalin: true),
        if (d.kapanis != null) satir(d.kapanisAdi, '${s(d.kapanis!)} ${d.birim}', kalin: true, renk: kirmizi ? Renk.kirmizi : null),
        if (eksik) Padding(padding: const EdgeInsets.only(top: 4), child: Text(d.eksik, style: const TextStyle(fontSize: 12, color: Renk.amber))),
        if (d.not.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(d.not, style: const TextStyle(fontSize: 11.5, color: Renk.soluk))),
        if (d.acikAy && d.hesaplanir)
          const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Ay kapanmadı: veriler tamamlanmadı; fark tutarsızlık sayılmaz.',
                  style: TextStyle(fontSize: 11.5, color: Renk.soluk, fontStyle: FontStyle.italic))),
      ]),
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
    this.alanGoster = true,
    this.tutarsizYazi = 'Yalnızca tutarsız olanlar',
  });

  final bool alanGoster;
  final String tutarsizYazi;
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
      if (alanGoster) ...[
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final a in [null, ...PanelAlani.values])
            ChoiceChip(
              label: Text(a?.ad ?? 'Tümü'),
              selected: alan == a,
              onSelected: (_) => degisti(a, ciftlik, yil, ay, yalnizTutarsiz),
            ),
        ]),
        const SizedBox(height: 10),
      ],
      Row(children: [
        acilir<String>('Çiftlik', ciftlik, [(null, 'Tümü'), for (final c in ciftlikler) (c, c)],
            (v) => degisti(alan, v, yil, ay, yalnizTutarsiz)),
        const SizedBox(width: 8),
        acilir<int>('Dönem', ay, [
          (null, 'Tümü'),
          for (final a in aylar.reversed) (a, a == 0 ? 'Yıllık' : _ayAd[a - 1]),
        ], (v) => degisti(alan, ciftlik, yil, v, yalnizTutarsiz)),
      ]),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(tutarsizYazi),
        value: yalnizTutarsiz,
        onChanged: (v) => degisti(alan, ciftlik, yil, ay, v),
      ),
    ]);
  }
}

class _Ozet extends StatelessWidget {
  const _Ozet(this.baslik, this.deger, this.renk, this.zemin, {this.dokun, this.secili = false});
  final String baslik, deger;
  final Color renk, zemin;

  /// Dokunulunca listeyi bu kutunun gösterdiği kayıtlara süzer.
  final VoidCallback? dokun;
  final bool secili;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: zemin,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: dokun,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: secili ? renk : Colors.transparent, width: 2),
              ),
              child: Column(children: [
                Text(deger, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: renk)),
                const SizedBox(height: 2),
                Text(baslik, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                if (dokun != null)
                  Text(secili ? 'süzgeç açık' : 'göster', style: TextStyle(fontSize: 10.5, color: secili ? renk : Renk.soluk)),
              ]),
            ),
          ),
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
        if (s.acikAy && s.karsilastirilir && !s.bilgi)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Ay kapanmadı: veriler tamamlanmadı; fark tutarsızlık sayılmaz.',
                style: TextStyle(fontSize: 11.5, color: Renk.soluk, fontStyle: FontStyle.italic)),
          ),
        if (kirmizi && s.olasiNeden.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Olası neden: ${s.olasiNeden}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk, fontStyle: FontStyle.italic)),
          ),
        if (kirmizi && s.neYapilmali.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Ne yapılmalı: ${s.neYapilmali}', style: const TextStyle(fontSize: 11.5, color: Renk.yazi, fontWeight: FontWeight.w600)),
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

/// Panelin dayandığı hazır veri paketinin saati; ondan sonra güncellenen ve uygulamaya henüz ulaşmayan kaynaklar uyarılır.
class _VeriZamani extends StatefulWidget {
  const _VeriZamani({required this.veri});
  final RaporVerisi veri;

  @override
  State<_VeriZamani> createState() => _VeriZamaniState();
}

class _VeriZamaniState extends State<_VeriZamani> {
  ({List<String> bekleyen, bool sirada})? _d;

  @override
  void initState() {
    super.initState();
    final vd = VeriDeposu.ben;
    if (vd.link == null || vd.paylasimLinki || vd.sahteGonder != null) return;
    vd.ziListe().then((j) {
      if (mounted) setState(() => _d = veriBekleyenler(ZamanliIsler.json(j), widget.veri.olusturma));
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.veri.olusturma;
    final saat = t == null ? '—' : '${tarihKisa(t)} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final d = _d;
    if (d != null && d.bekleyen.isNotEmpty) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Renk.amberAcik, borderRadius: BorderRadius.circular(8)),
        child: Text(
          'Panel $saat tarihli veriyle hesaplandı. Sonradan güncellenen kaynaklar henüz yansımadı: ${d.bekleyen.join(', ')}. '
          'Hazır veri otomatik yenileniyor; birkaç dakika sonra uygulamayı yeniden açıp ⟳ ile yenileyin.',
          style: const TextStyle(fontSize: 12.5, color: Renk.amber),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Row(children: [
        Icon(d == null ? Icons.schedule : Icons.check_circle_outline, size: 14, color: d == null ? Renk.soluk : Renk.yesil),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            'Veri zamanı: $saat${d == null ? '' : ' · kaynaklar güncel${d.sirada ? ' · sırada iş var' : ''}'}',
            style: const TextStyle(fontSize: 12, color: Renk.soluk),
          ),
        ),
      ]),
    );
  }
}

/// Kaynak dosyaların güncellenme düzeni (sunucunun saatlik izlemesi): gecikmiş ve uzun süredir güncellenmeyen dosyalar üstte.
class _GuncellemeDuzeni extends StatefulWidget {
  const _GuncellemeDuzeni();

  @override
  State<_GuncellemeDuzeni> createState() => _GuncellemeDuzeniState();
}

class _GuncellemeDuzeniState extends State<_GuncellemeDuzeni> {
  bool _tumu = false;

  static String _saat(DateTime t) =>
      '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final iz = GuncellemeIzleme.yukle();
    if (iz == null || iz.kaynaklar.isEmpty) return const SizedBox.shrink();
    final simdi = DateTime.now(), izlenen = iz.izlenenGun(simdi);
    const sira = [GuncellemeDurumu.gecikmis, GuncellemeDurumu.uzunSuredir, GuncellemeDurumu.izleniyor, GuncellemeDurumu.guncel];
    final l = [...iz.kaynaklar]..sort((a, b) {
        final c = sira.indexOf(a.durum(simdi, izlenen: izlenen)).compareTo(sira.indexOf(b.durum(simdi, izlenen: izlenen)));
        return c != 0 ? c : a.ad.compareTo(b.ad);
      });
    final sorunlu = l.where((k) {
      final d = k.durum(simdi, izlenen: izlenen);
      return d == GuncellemeDurumu.gecikmis || d == GuncellemeDurumu.uzunSuredir;
    }).length;
    final gorunen = _tumu ? l : l.take(sorunlu > 0 ? sorunlu : 5).toList();
    (String, Color, Color) etiket(GuncellemeDurumu d) => switch (d) {
          GuncellemeDurumu.gecikmis => ('Gecikmiş', Renk.kirmizi, Renk.kirmiziAcik),
          GuncellemeDurumu.uzunSuredir => ('30 günden uzun', Renk.kirmizi, Renk.kirmiziAcik),
          GuncellemeDurumu.izleniyor => ('İzleniyor', Renk.soluk, Renk.zemin),
          GuncellemeDurumu.guncel => ('Güncel', Renk.yesil, Renk.yesilAcik),
        };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(10), border: Border.all(color: Renk.cizgi)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Kaynak dosyaların güncellenme düzeni${sorunlu > 0 ? ' · $sorunlu dosya gecikmiş' : ''}',
            style: const TextStyle(fontWeight: FontWeight.w700)),
        if (izlenen < 7)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
                'İzleme ${iz.baslangic == null ? 'yeni' : '${_saat(iz.baslangic!)} tarihinde'} başladı; güncelleme düzeni 7 gün sonra değerlendirilir. '
                '30 günden uzun süredir güncellenmeyen dosyalar şimdiden gösterilir.',
                style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
          ),
        const SizedBox(height: 6),
        for (final k in gorunen)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(k.ad, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  Text(
                    [
                      if (k.son != null) 'Son: ${_saat(k.son!)}',
                      if (izlenen >= 7) k.siklik(simdi),
                      if (k.olaganSaat(simdi) case final s?) 'olağan saat $s',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 11.5, color: Renk.soluk),
                  ),
                ]),
              ),
              Builder(builder: (_) {
                final (y, r, z) = etiket(k.durum(simdi, izlenen: izlenen));
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: z, borderRadius: BorderRadius.circular(10)),
                  child: Text(y, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: r)),
                );
              }),
            ]),
          ),
        if (l.length > gorunen.length || _tumu)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _tumu = !_tumu),
              child: Text(_tumu ? 'Daralt' : 'Tüm dosyalar (${l.length})'),
            ),
          ),
      ]),
    );
  }
}
