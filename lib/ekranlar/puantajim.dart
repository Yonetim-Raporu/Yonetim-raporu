import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/puantaj.dart';
import 'bilesenler.dart';

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// Puantajım: Drive'daki puantaj dosyası; günler telefondan girilir, hesaplar dosyada yapılır.
class PuantajimEkran extends StatefulWidget {
  const PuantajimEkran({super.key});

  @override
  State<PuantajimEkran> createState() => _PuantajimEkranState();
}

class _PuantajimEkranState extends State<PuantajimEkran> {
  DateTime ay = DateTime(DateTime.now().year, DateTime.now().month);
  List<PuantajGunu> gunler = [];
  Map<String, dynamic>? ozet;
  String? hata;
  bool yukleniyor = true;

  String get _ayKey => '${ay.year}-${ay.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      yukleniyor = true;
      hata = null;
    });
    try {
      final j = await VeriDeposu.ben.puantajOku(_ayKey);
      gunler = (j['satirlar'] as List? ?? const []).map(PuantajGunu.json).whereType<PuantajGunu>().toList();
      ozet = j['ozet'] is Map<String, dynamic> ? j['ozet'] as Map<String, dynamic> : null;
    } catch (e) {
      hata = '$e';
    }
    if (mounted) setState(() => yukleniyor = false);
  }

  void _ayDegistir(int f) {
    ay = DateTime(ay.year, ay.month + f);
    _yukle();
  }

  Future<void> _duzenle(PuantajGunu g) async {
    final alan = await showModalBottomSheet<Map<String, String>>(
        context: context, isScrollControlled: true, builder: (_) => _GunDuzenle(g: g));
    if (alan == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    try {
      final j = await VeriDeposu.ben.puantajYaz(alan);
      final y = PuantajGunu.json(j['satir']);
      if (y != null) setState(() => gunler = [for (final x in gunler) x.satir == y.satir ? y : x]);
      m.showSnackBar(const SnackBar(content: Text('Kaydedildi; Drive dosyası güncellendi.')));
      _ozetYenile();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
    }
  }

  Future<void> _ozetYenile() async {
    try {
      final j = await VeriDeposu.ben.puantajOku(_ayKey);
      if (mounted) setState(() => ozet = j['ozet'] is Map<String, dynamic> ? j['ozet'] as Map<String, dynamic> : ozet);
    } catch (_) {/* özet sonraki açılışta yenilenir */}
  }

  @override
  Widget build(BuildContext context) {
    final bugun = DateTime.now();
    String o(String k) => (ozet?[k] ?? '—').toString();
    return Scaffold(
      appBar: AppBar(title: const Text('Puantajım'), actions: [
        IconButton(tooltip: 'Yenile', onPressed: yukleniyor ? null : _yukle, icon: const Icon(Icons.refresh)),
      ]),
      body: Column(children: [
        Row(children: [
          IconButton(onPressed: () => _ayDegistir(-1), icon: const Icon(Icons.chevron_left)),
          Expanded(
              child: Text('${_aylar[ay.month - 1]} ${ay.year}',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          IconButton(onPressed: () => _ayDegistir(1), icon: const Icon(Icons.chevron_right)),
        ]),
        if (ozet != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Wrap(spacing: 14, runSpacing: 4, children: [
              _Ozet('Çalışılan gün', o('ÇALIŞILAN GÜN')),
              _Ozet('Çalışılan süre', o('ÇALIŞILAN SÜRE')),
              _Ozet('Saatlik izin', o('SAATLİK İZİN')),
              _Ozet('Tam gün izin', o('İZİN')),
              _Ozet("EBA'da bekleyen", o("EBA'DA BEKLEYEN İZİN"), uyari: o("EBA'DA BEKLEYEN İZİN") != '0'),
            ]),
          ),
        const Divider(height: 1),
        Expanded(
          child: yukleniyor
              ? const Center(child: CircularProgressIndicator())
              : hata != null
                  ? Padding(padding: const EdgeInsets.all(16), child: BilgiKutusu(yazi: 'Puantaj okunamadı: $hata', uyari: true))
                  : RefreshIndicator(
                      onRefresh: _yukle,
                      child: ListView.separated(
                        itemCount: gunler.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final g = gunler[i];
                          final buGun = g.tarih.year == bugun.year && g.tarih.month == bugun.month && g.tarih.day == bugun.day;
                          final tatil = g.durum == 'H.T' || g.durum == 'Resmî tatil';
                          final saat = g.giris.isEmpty ? '' : '${g.giris}–${g.cikis.isEmpty ? '…' : g.cikis}';
                          return ListTile(
                            dense: true,
                            tileColor: buGun
                                ? Renk.amberAcik
                                : g.ebaBekliyor
                                    ? Renk.kirmiziAcik
                                    : tatil
                                        ? Renk.zemin
                                        : null,
                            leading: SizedBox(
                              width: 44,
                              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Text(gunAy(g.tarih), style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(gunKisa(g.tarih), style: const TextStyle(fontSize: 11, color: Renk.soluk)),
                              ]),
                            ),
                            title: Text([g.durum.isEmpty ? '—' : g.durum, if (saat.isNotEmpty) saat, if (g.calisilan.isNotEmpty) '(${g.calisilan})']
                                .join('  ')),
                            subtitle: g.aciklama.isEmpty && g.not.isEmpty
                                ? null
                                : Text([if (g.aciklama.isNotEmpty) g.aciklama, if (g.not.isNotEmpty) 'Not: ${g.not}'].join('\n'),
                                    style: TextStyle(color: g.ebaBekliyor ? Renk.kirmizi : Renk.soluk)),
                            trailing: const Icon(Icons.edit_outlined, size: 18, color: Renk.soluk),
                            onTap: () => _duzenle(g),
                          );
                        },
                      ),
                    ),
        ),
      ]),
    );
  }
}

class _Ozet extends StatelessWidget {
  const _Ozet(this.ad, this.deger, {this.uyari = false});
  final String ad, deger;
  final bool uyari;

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(text: '$ad: ', style: const TextStyle(color: Renk.soluk, fontSize: 12.5)),
        TextSpan(
            text: deger,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: uyari ? Renk.kirmizi : Renk.yazi)),
      ]));
}

/// Bir günün düzenlenmesi: durum, en fazla iki izin (tür, başlangıç, bitiş), EBA kaydı ve not.
class _GunDuzenle extends StatefulWidget {
  const _GunDuzenle({required this.g});
  final PuantajGunu g;

  @override
  State<_GunDuzenle> createState() => _GunDuzenleState();
}

class _GunDuzenleState extends State<_GunDuzenle> {
  late String durum = widget.g.durum;
  late final List<List<String>> izin = [
    for (final p in widget.g.izinler.take(2)) [p.tur, p.bas, p.bit],
  ];
  late String eba = widget.g.eba;
  late final not = TextEditingController(text: widget.g.not);

  Widget _secim(String etiket, String deger, List<String> secenekler, ValueChanged<String> ata, {bool bosOlur = true}) =>
      DropdownButtonFormField<String>(
        initialValue: secenekler.contains(deger) ? deger : (bosOlur ? '' : null),
        isExpanded: true,
        decoration: InputDecoration(labelText: etiket, isDense: true),
        items: [
          if (bosOlur) const DropdownMenuItem(value: '', child: Text('—')),
          for (final s in secenekler) DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => ata(v ?? '')),
      );

  String? get _eksik {
    for (final i in izin) {
      if (i[0].isEmpty) return 'İzin türünü seçin.';
      if (durum != 'İzin' && (i[1].isEmpty || i[2].isEmpty)) return 'İzin saatlerini seçin.';
      if (i[1].isNotEmpty && i[2].isNotEmpty && i[2].compareTo(i[1]) <= 0) return 'Bitiş, başlangıçtan sonra olmalı.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g;
    final izinVar = izin.isNotEmpty || durum == 'İzin';
    final e = _eksik;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${tarihKisa(g.tarih)} ${gunKisa(g.tarih)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          _secim('Durum', durum, puantajDurumlari, (v) => durum = v),
          for (var k = 0; k < izin.length; k++)
            KeyedSubtree(
              key: ObjectKey(izin[k]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 12),
            Row(children: [
              Text('${k + 1}. izin', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                  tooltip: 'İzni kaldır',
                  onPressed: () => setState(() => izin.removeAt(k)),
                  icon: const Icon(Icons.close, size: 18)),
            ]),
            _secim('İzin türü', izin[k][0], puantajIzinTurleri, (v) => izin[k][0] = v, bosOlur: false),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _secim('Başlangıç', izin[k][1], puantajSaatleri, (v) => izin[k][1] = v)),
              const SizedBox(width: 10),
              Expanded(child: _secim('Bitiş', izin[k][2], puantajSaatleri, (v) => izin[k][2] = v)),
            ]),
              ]),
            ),
          if (izin.length < 2)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: () => setState(() => izin.add(['', '', ''])),
                  icon: const Icon(Icons.add),
                  label: Text(izin.isEmpty ? 'İzin ekle' : 'İkinci izni ekle')),
            ),
          if (izinVar) _secim('EBA kaydı', eba, puantajEbaDurumlari, (v) => eba = v),
          const SizedBox(height: 8),
          TextField(controller: not, decoration: const InputDecoration(labelText: 'Not', isDense: true), maxLines: 2, minLines: 1),
          if (e != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(e, style: const TextStyle(color: Renk.kirmizi))),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç'))),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: e != null
                    ? null
                    : () => Navigator.pop(
                        context,
                        puantajAlanlari(g,
                            durum: durum,
                            izinler: [for (final i in izin) IzinParcasi(i[0], i[1], i[2])],
                            eba: eba,
                            not: not.text.trim())),
                child: const Text('Kaydet'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
