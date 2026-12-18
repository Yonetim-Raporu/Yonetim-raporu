import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/birlesik_panel_servisi.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/gelisim.dart';
import '../veri/model.dart';
import '../veri/strateji.dart';

/// Strateji ve Sunum: güncel durum, asistan önerileri, olumlu / olumsuz yönler, hedefler, kararlar ve istekler.
/// Sayfalar tek ekranlık; üstteki seçiciyle geçilir. Kayıtlar yalnızca sahibine açık Özel Notlar dosyasında tutulur.
class StratejiEkran extends StatefulWidget {
  const StratejiEkran({super.key, required this.veri, this.gomulu = false});
  final RaporVerisi veri;
  final bool gomulu;

  @override
  State<StratejiEkran> createState() => _StratejiEkranState();
}

class _Durum {
  _Durum(this.olcumler, this.kayitlar);
  final List<Olcum> olcumler;
  final List<GelisimKaydi> kayitlar;
}

const _sayfalar = ['Durum', 'Öneriler', 'Olumlu / Olumsuz', 'Hedefler', 'Kararlar ve İstekler'];

class _StratejiEkranState extends State<StratejiEkran> {
  late Future<_Durum> _f = _yukle();
  int _sayfa = 0;

  Future<_Durum> _yukle() async {
    final v = VeriDeposu.ben.veri ?? widget.veri;
    final ozel = await VeriDeposu.ben.ozelGetir();
    CiftlikRaporu? r;
    int? tutarsiz;
    try {
      r = await CiftlikRaporu.yukle();
    } catch (_) {}
    try {
      final p = await BirlesikPanelServisi.hazirla();
      tutarsiz = p.satirlar.where((s) => s.tutarsiz).length + p.denge.where((d) => d.tutarsiz).length;
    } catch (_) {}
    return _Durum(durumOlcumleri(v, senaryo: r?.senaryo, tutarsiz: tutarsiz), ozel.gelisim);
  }

  void _yenile() => setState(() => _f = _yukle());

  Future<void> _ekle(String tur) async {
    final tamam = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _KayitFormu(tur: tur, olcumler: _olcumler),
    );
    if (tamam == true && mounted) {
      bildir(context, 'Kaydedildi.');
      _yenile();
    }
  }

  List<Olcum> _olcumler = const [];

  Future<void> _durumDegistir(GelisimKaydi k, String durum, {String sonuc = ''}) async {
    try {
      await VeriDeposu.ben.gelisimGuncelle(k.satir, k.konu, durum: durum, sonuc: sonuc.isEmpty ? k.sonuc : sonuc);
      if (mounted) _yenile();
    } catch (e) {
      if (mounted) bildir(context, 'Güncellenemedi: $e');
    }
  }

  Future<void> _oneriKabul(AsistanOnerisi o) async {
    try {
      await VeriDeposu.ben.gelisimEkle(
        tur: o.hedef != null ? stratejiHedef : stratejiOneri,
        konu: o.baslik,
        aciklama: '${o.oneri}\nGerekçe: ${o.gerekce}${o.etki.isEmpty ? '' : '\nBeklenen etki: ${o.etki}'}',
        takip: o.hedef != null ? tarihKisa(DateTime.now().add(const Duration(days: 90))) : '',
        etiket: [
          'Alan=${o.alan}',
          'Öneri=${o.kod}',
          'Kaynak=Asistan',
          if (o.gosterge != null && o.hedef != null) 'Gösterge=${o.gosterge}',
          if (o.hedef != null) 'Hedef=${sayi(o.hedef, ondalik: 1)}',
        ].join('; '),
      );
      if (mounted) {
        bildir(context, o.hedef != null ? 'Hedeflere eklendi.' : 'Önerilere eklendi.');
        _yenile();
      }
    } catch (e) {
      if (mounted) bildir(context, 'Kaydedilemedi: $e');
    }
  }

  Future<void> _oneriRed(AsistanOnerisi o) async {
    final c = TextEditingController();
    final gerekce = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Uygun değil'),
        content: TextField(
          controller: c,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Kısa gerekçe (kişi adı yazmayın)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Kaydet')),
        ],
      ),
    );
    if (gerekce == null) return;
    try {
      await VeriDeposu.ben.gelisimEkle(
          tur: stratejiOneri, konu: o.baslik, durum: 'Reddedildi', sonuc: gerekce, etiket: 'Alan=${o.alan}; Öneri=${o.kod}; Kaynak=Asistan');
      if (mounted) _yenile();
    } catch (e) {
      if (mounted) bildir(context, 'Kaydedilemedi: $e');
    }
  }

  Future<void> _taslakEkle() async {
    final bugun = DateTime.now();
    try {
      for (final (tur, alan, yon, konu, aciklama, gosterge, hedef, gun) in stratejiTaslagi) {
        await VeriDeposu.ben.gelisimEkle(
          tur: tur,
          konu: konu,
          aciklama: aciklama,
          takip: gun > 0 ? tarihKisa(bugun.add(Duration(days: gun))) : '',
          etiket: [
            'Alan=$alan',
            if (yon.isNotEmpty) 'Yön=$yon',
            if (gosterge.isNotEmpty) 'Gösterge=$gosterge',
            if (hedef.isNotEmpty) 'Hedef=$hedef',
            'Kaynak=Taslak',
          ].join('; '),
        );
      }
      if (mounted) {
        bildir(context, 'Taslak eklendi; düzeltebilir ya da kaldırabilirsiniz.');
        _yenile();
      }
    } catch (e) {
      if (mounted) bildir(context, 'Taslak eklenemedi: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: widget.gomulu
            ? null
            : AppBar(
                title: const Text('Strateji ve Sunum'),
                actions: [IconButton(tooltip: 'Yenile', onPressed: _yenile, icon: const Icon(Icons.refresh))],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _ekle(_sayfa == 3 ? stratejiHedef : _sayfa == 4 ? stratejiKarar : stratejiGozlem),
          icon: const Icon(Icons.add),
          label: const Text('Ekle'),
        ),
        body: FutureBuilder<_Durum>(
          future: _f,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (s.hasError || s.data == null) {
              return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Yüklenemedi: ${s.error}')));
            }
            final d = s.data!;
            _olcumler = d.olcumler;
            final kayitlar = [for (final k in d.kayitlar) if (stratejiTurleri.contains(k.tur) && k.durum != 'İptal') k];
            final oneriler = asistanOnerileri(d.olcumler, d.kayitlar, DateTime.now());
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final (i, ad) in _sayfalar.indexed)
                    ChoiceChip(
                      label: Text(i == 1 && oneriler.isNotEmpty ? '$ad (${oneriler.length})' : ad),
                      selected: _sayfa == i,
                      onSelected: (_) => setState(() => _sayfa = i),
                    ),
                ]),
              ),
              Expanded(
                child: switch (_sayfa) {
                  0 => _DurumSayfasi(d.olcumler, kayitlar, taslak: kayitlar.isEmpty ? _taslakEkle : null),
                  1 => _OnerilerSayfasi(oneriler, kabul: _oneriKabul, red: _oneriRed),
                  2 => _KayitListesi(
                      bolumler: [
                        ('Olumlu', [for (final k in kayitlar) if (k.tur == stratejiGozlem && k.alan('Yön') == 'Olumlu') k], Renk.yesil),
                        ('Olumsuz', [for (final k in kayitlar) if (k.tur == stratejiGozlem && k.alan('Yön') != 'Olumlu') k], Renk.kirmizi),
                      ],
                      olcumler: d.olcumler,
                      degistir: _durumDegistir,
                    ),
                  3 => _KayitListesi(
                      bolumler: [
                        ('Hedefler', [for (final k in kayitlar) if (k.tur == stratejiHedef && k.durum != 'Reddedildi') k], Renk.mavi),
                        ('Öneriler (kabul edilen)', [for (final k in kayitlar) if (k.tur == stratejiOneri && k.durum != 'Reddedildi') k], Renk.amber),
                      ],
                      olcumler: d.olcumler,
                      degistir: _durumDegistir,
                    ),
                  _ => _KayitListesi(
                      bolumler: [
                        ('Kararlar', [for (final k in kayitlar) if (k.tur == stratejiKarar) k], Renk.anaKoyu),
                        ('Yönetimden istekler', [for (final k in kayitlar) if (k.tur == stratejiIstek) k], Renk.amber),
                      ],
                      olcumler: d.olcumler,
                      degistir: _durumDegistir,
                    ),
                },
              ),
            ]);
          },
        ),
      );
}

String _deger(Olcum o) => switch (o.birim) {
      '₺' => '${sayi(o.deger / 1e6, ondalik: 1)} mn ₺',
      '%' => '%${sayi(o.deger, ondalik: 1)}',
      _ => '${sayi(o.deger)} ${o.birim}',
    };

class _DurumSayfasi extends StatelessWidget {
  const _DurumSayfasi(this.olcumler, this.kayitlar, {this.taslak});
  final List<Olcum> olcumler;
  final List<GelisimKaydi> kayitlar;
  final Future<void> Function()? taslak;

  @override
  Widget build(BuildContext context) {
    final hedefler = [for (final k in kayitlar) if (k.tur == stratejiHedef && k.acik) k];
    final tutan = hedefler.where((h) => hedefDurumu(h, olcumler)?.tuttu ?? false).length;
    final olumsuz = kayitlar.where((k) => k.tur == stratejiGozlem && k.alan('Yön') != 'Olumlu').length;
    final olumlu = kayitlar.where((k) => k.tur == stratejiGozlem && k.alan('Yön') == 'Olumlu').length;
    return ListView(padding: const EdgeInsets.fromLTRB(12, 6, 12, 90), children: [
      if (taslak != null)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Renk.maviAcik, borderRadius: BorderRadius.circular(10)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Henüz kayıt yok. 18.12.2026 değerlendirmesindeki gözlem, hedef ve istekleri taslak olarak ekleyebilirsiniz; '
                'sonra düzeltir ya da kaldırırsınız.', style: TextStyle(fontSize: 12.5)),
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerLeft, child: FilledButton.tonal(onPressed: taslak, child: const Text('Taslağı ekle'))),
          ]),
        ),
      Text('Özet: $olumlu olumlu, $olumsuz olumsuz gözlem · ${hedefler.length} açık hedef (${hedefler.isEmpty ? 0 : tutan} hedefte)',
          style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
      const SizedBox(height: 8),
      for (final alan in stratejiAlanlari)
        if (olcumler.any((o) => o.alan == alan)) ...[
          Text(alan, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
          const SizedBox(height: 4),
          for (final o in olcumler.where((o) => o.alan == alan))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.ad, style: const TextStyle(fontSize: 13)),
                    Text(o.not, style: const TextStyle(fontSize: 11, color: Renk.soluk)),
                  ]),
                ),
                Text(_deger(o),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: (o.birim == '₺' && o.deger < 0) || (o.anahtar.startsWith('antibiyotik') && o.deger > 5) ||
                                (o.anahtar.startsWith('atil|')) || (o.anahtar == 'tutarsizlik' && o.deger > 0)
                            ? Renk.kirmizi
                            : Renk.yazi)),
              ]),
            ),
          const SizedBox(height: 6),
        ],
      const Text('Rakamlar uygulamadaki güncel verilerden hesaplanır; kaynak her satırın altında yazılıdır.',
          style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
    ]);
  }
}

class _OnerilerSayfasi extends StatelessWidget {
  const _OnerilerSayfasi(this.oneriler, {required this.kabul, required this.red});
  final List<AsistanOnerisi> oneriler;
  final Future<void> Function(AsistanOnerisi) kabul, red;

  @override
  Widget build(BuildContext context) {
    if (oneriler.isEmpty) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Şu anda veriye dayalı yeni öneri yok.', textAlign: TextAlign.center, style: TextStyle(color: Renk.soluk))));
    }
    return ListView(padding: const EdgeInsets.fromLTRB(12, 6, 12, 90), children: [
      for (final o in oneriler)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(10), border: Border.all(color: Renk.cizgi)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${o.alan} · ${o.baslik}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Gerekçe: ${o.gerekce}', style: const TextStyle(fontSize: 12.5)),
            Text('Öneri: ${o.oneri}', style: const TextStyle(fontSize: 12.5)),
            if (o.etki.isNotEmpty) Text('Beklenen etki: ${o.etki}', style: const TextStyle(fontSize: 12.5, color: Renk.yesil)),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => red(o), child: const Text('Uygun değil')),
              FilledButton.tonal(onPressed: () => kabul(o), child: Text(o.hedef != null ? 'Hedef olarak kabul et' : 'Kabul et')),
            ]),
          ]),
        ),
    ]);
  }
}

class _KayitListesi extends StatelessWidget {
  const _KayitListesi({required this.bolumler, required this.olcumler, required this.degistir});
  final List<(String, List<GelisimKaydi>, Color)> bolumler;
  final List<Olcum> olcumler;
  final Future<void> Function(GelisimKaydi, String, {String sonuc}) degistir;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(12, 6, 12, 90), children: [
        for (final (ad, l, renk) in bolumler) ...[
          Text('$ad (${l.length})', style: TextStyle(fontWeight: FontWeight.w700, color: renk)),
          const SizedBox(height: 4),
          if (l.isEmpty) const Text('Kayıt yok. "Ekle" ile ekleyebilirsiniz.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
          for (final k in l) _KayitKarti(k, olcumler, degistir),
          const SizedBox(height: 8),
        ],
      ]);
}

class _KayitKarti extends StatelessWidget {
  const _KayitKarti(this.k, this.olcumler, this.degistir);
  final GelisimKaydi k;
  final List<Olcum> olcumler;
  final Future<void> Function(GelisimKaydi, String, {String sonuc}) degistir;

  @override
  Widget build(BuildContext context) {
    final h = k.tur == stratejiHedef ? hedefDurumu(k, olcumler) : null;
    final bilgi = [
      if (k.alan('Alan').isNotEmpty) k.alan('Alan'),
      if (k.takip != null) 'Takip: ${tarihKisa(k.takip!)}',
      if (k.durum != 'Açık') k.durum,
      if (k.alan('Kaynak') == 'Taslak') 'taslak',
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(8), border: Border.all(color: Renk.cizgi)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k.konu, style: TextStyle(fontWeight: FontWeight.w600, decoration: k.acik ? null : TextDecoration.lineThrough)),
            if (k.aciklama.isNotEmpty) Text(k.aciklama, style: const TextStyle(fontSize: 12)),
            if (h != null)
              Text(
                'Şu an ${_deger(h.olcum)} · hedef ${h.olcum.birim == '%' ? '%${sayi(h.hedef, ondalik: 1)}' : sayi(h.hedef)}'
                ' · ${h.tuttu ? 'hedefte' : 'hedefin gerisinde'}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: h.tuttu ? Renk.yesil : Renk.kirmizi),
              ),
            if (k.sonuc.isNotEmpty) Text('Sonuç: ${k.sonuc}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            if (bilgi.isNotEmpty) Text(bilgi, style: const TextStyle(fontSize: 11, color: Renk.soluk)),
          ]),
        ),
        PopupMenuButton<String>(
          tooltip: 'Durum',
          onSelected: (d) => degistir(k, d),
          itemBuilder: (_) => [
            for (final d in ['Açık', 'Uygulanıyor', 'Tamamlandı', 'İptal'])
              if (d != k.durum) PopupMenuItem(value: d, child: Text(d == 'İptal' ? 'Kaldır' : d)),
          ],
        ),
      ]),
    );
  }
}

class _KayitFormu extends StatefulWidget {
  const _KayitFormu({required this.tur, required this.olcumler});
  final String tur;
  final List<Olcum> olcumler;

  @override
  State<_KayitFormu> createState() => _KayitFormuState();
}

class _KayitFormuState extends State<_KayitFormu> {
  late String _tur = widget.tur;
  String _alan = stratejiAlanlari.first, _yon = 'Olumsuz', _gosterge = '';
  final _konu = TextEditingController(), _aciklama = TextEditingController(), _hedef = TextEditingController();
  DateTime? _takip;
  bool _kaydediliyor = false;

  Future<void> _kaydet() async {
    if (_konu.text.trim().isEmpty) {
      bildir(context, 'Konu boş olamaz.');
      return;
    }
    setState(() => _kaydediliyor = true);
    try {
      await VeriDeposu.ben.gelisimEkle(
        tur: _tur,
        konu: _konu.text.trim(),
        aciklama: _aciklama.text.trim(),
        takip: _takip == null ? '' : tarihKisa(_takip!),
        etiket: [
          'Alan=$_alan',
          if (_tur == stratejiGozlem) 'Yön=$_yon',
          if (_tur == stratejiHedef && _gosterge.isNotEmpty) 'Gösterge=$_gosterge',
          if (_tur == stratejiHedef && _hedef.text.trim().isNotEmpty) 'Hedef=${_hedef.text.trim()}',
        ].join('; '),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _kaydediliyor = false);
        bildir(context, 'Kaydedilemedi: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Yeni kayıt', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _tur,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tür', border: OutlineInputBorder()),
                  items: [
                    for (final t in stratejiTurleri)
                      DropdownMenuItem(value: t, child: Text(t == stratejiGozlem ? 'Gözlem' : t == stratejiOneri ? 'Öneri / çözüm' : t == stratejiHedef ? 'Hedef' : t == stratejiIstek ? 'İstek' : 'Karar')),
                  ],
                  onChanged: (v) => setState(() => _tur = v ?? _tur),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _alan,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Alan', border: OutlineInputBorder()),
                  items: [for (final a in stratejiAlanlari) DropdownMenuItem(value: a, child: Text(a))],
                  onChanged: (v) => setState(() => _alan = v ?? _alan),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            if (_tur == stratejiGozlem) ...[
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'Olumlu', label: Text('Olumlu')), ButtonSegment(value: 'Olumsuz', label: Text('Olumsuz'))],
                selected: {_yon},
                onSelectionChanged: (v) => setState(() => _yon = v.first),
              ),
              const SizedBox(height: 10),
            ],
            TextField(controller: _konu, decoration: const InputDecoration(labelText: 'Konu', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(
                controller: _aciklama,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Açıklama / düşünceleriniz', border: OutlineInputBorder())),
            if (_tur == stratejiHedef) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _gosterge,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Bağlı gösterge (isteğe bağlı)', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Yok')),
                  for (final o in widget.olcumler) DropdownMenuItem(value: o.anahtar, child: Text(o.ad)),
                ],
                onChanged: (v) => setState(() => _gosterge = v ?? ''),
              ),
              if (_gosterge.isNotEmpty) ...[
                const SizedBox(height: 10),
                TextField(
                    controller: _hedef,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Hedef değer', border: OutlineInputBorder())),
              ],
            ],
            if (_tur == stratejiHedef || _tur == stratejiKarar || _tur == stratejiIstek) ...[
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () async {
                  final t = await showDatePicker(
                      context: context,
                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                      initialDate: _takip ?? DateTime.now().add(const Duration(days: 30)));
                  if (t != null) setState(() => _takip = t);
                },
                icon: const Icon(Icons.event_outlined),
                label: Text(_takip == null ? 'Takip tarihi seç' : 'Takip: ${tarihKisa(_takip!)}'),
              ),
            ],
            const SizedBox(height: 4),
            const Text('KVKK: kişi adı yazmayın; konuyu süreç ve birim düzeyinde yazın.', style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
            const SizedBox(height: 10),
            FilledButton(onPressed: _kaydediliyor ? null : _kaydet, child: Text(_kaydediliyor ? 'Kaydediliyor…' : 'Kaydet')),
          ]),
        ),
      );
}
