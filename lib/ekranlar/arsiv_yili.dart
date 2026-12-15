import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/arsiv_yili.dart';
import '../veri/model.dart' show GecmisVeri;
import 'bilesenler.dart';

/// Arşiv yılında bir sekmenin gövdesi: o sekmeye ait arşiv bölümleri (salt okunur).
class ArsivYiliSekme extends StatelessWidget {
  const ArsivYiliSekme({super.key, required this.yil, required this.sekme});

  final int yil;
  final int sekme;

  static const _aciklama = [
    'Günlük kayıt tutulmayan yıl: süt, sürü, sağlık, üreme ve stok göstergeleri aylık ve yıllık arşivden gösterilir.',
    'Haftalık pano yerine aylık faaliyet raporları, rasyon ve yem, alımlar ile makine ve yakıt göstergeleri gösterilir.',
    'Tarla haritası ve parsel kayıtları çalışma yıllarındadır; bu yılın ekim, hasat ve tarım maliyeti göstergeleri gösterilir.',
    'PDF raporu ve gönderim çalışma yılları içindir; bu yılın mali ve maliyet göstergeleri gösterilir.',
    '',
  ];

  @override
  Widget build(BuildContext context) {
    final d = VeriDeposu.ben;
    final a = d.arsivYillari[yil];
    final children = <Widget>[
      BilgiKutusu(
          yazi: '$yil arşiv yılıdır (çalışma yılı değildir). Veriler "$yil – Tarım ve Hayvancılık Arşivi" tablosundan salt okunur '
              'gösterilir; kayıt ve güncelleme yapılmaz.${_aciklama[sekme].isEmpty ? '' : ' ${_aciklama[sekme]}'}'),
    ];
    if (a == null) {
      final h = d.arsivYiliHata[yil];
      children.add(h != null
          ? Column(children: [
              BilgiKutusu(uyari: true, yazi: 'Arşiv okunamadı: ${hataMetni(h)}'),
              Buton(yazi: 'Tekrar dene', ikon: Icons.refresh, onTap: () => d.arsivYiliGetir(yil, yeniden: true)),
            ])
          : const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())));
    } else {
      final bolumler = a.sekme(sekme).where((b) => b.tanim.ad != arsivDigerBolum || b.kayitlar.isNotEmpty).toList();
      if (bolumler.isEmpty) {
        children.add(const _KaynakYok(baslik: 'Asistan',
            aciklama: 'Asistan çalışma yıllarının canlı verisiyle çalışır; arşiv yılı için soru-cevap yapılmaz.'));
      }
      for (final b in bolumler) {
        children.add(b.kayitlar.isEmpty ? _KaynakYok(baslik: b.tanim.ad, yil: yil) : _BolumKarti(b));
      }
      if (a.tarih.isNotEmpty) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Arşiv tablosu son güncelleme: ${a.tarih}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
        ));
      }
    }
    return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: children);
  }
}

class _KaynakYok extends StatelessWidget {
  const _KaynakYok({required this.baslik, this.yil, this.aciklama});
  final String baslik;
  final int? yil;
  final String? aciklama;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          leading: const Icon(Icons.inventory_2_outlined, color: Renk.soluk),
          title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(aciklama ?? '$yil kaynağı yok.'),
        ),
      );
}

/// Bir arşiv bölümü: dönem (ay / yıllık) ve çiftlik seçilerek göstergeler listelenir.
class _BolumKarti extends StatefulWidget {
  const _BolumKarti(this.bolum);
  final ArsivBolumu bolum;

  @override
  State<_BolumKarti> createState() => _BolumKartiState();
}

class _BolumKartiState extends State<_BolumKarti> {
  late String _donem = widget.bolum.varsayilanDonem;
  String? _alan;

  @override
  Widget build(BuildContext context) {
    final b = widget.bolum;
    final donemler = b.donemler;
    if (!donemler.contains(_donem)) _donem = b.varsayilanDonem;
    final donemdeki = b.suz(donem: _donem);
    final alanlar = {for (final k in donemdeki) k.alan}.toList()..sort();
    if (_alan != null && !alanlar.contains(_alan)) _alan = null;
    final liste = b.suz(donem: _donem, alan: _alan);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(b.tanim.ad, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
        subtitle: Text('${b.kayitlar.length} gösterge · ${donemler.length} dönem'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          // Dönem: soldan sağa aylar; tek satırlık seçici (yana kaydırma yok).
          Secici<String>(
            secenekler: donemler.reversed.toList(),
            secili: _donem,
            etiket: (s) => s,
            degisti: (s) => setState(() => _donem = s),
          ),
          if (alanlar.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                for (final a in [null, ...alanlar])
                  ChoiceChip(
                    label: Text(a ?? 'Tümü'),
                    selected: _alan == a,
                    onSelected: (_) => setState(() => _alan = a),
                  ),
              ]),
            ),
          for (final k in liste) _GostergeSatiri(k, alanGoster: _alan == null && alanlar.length > 1),
        ],
      ),
    );
  }
}

String _deger(GecmisVeri k) {
  final s = k.sayi;
  if (s == null) return k.deger;
  return sayi(s, ondalik: s == s.roundToDouble() ? 0 : 2);
}

class _GostergeSatiri extends StatelessWidget {
  const _GostergeSatiri(this.k, {required this.alanGoster});
  final GecmisVeri k;
  final bool alanGoster;

  @override
  Widget build(BuildContext context) {
    final deger = '${_deger(k)}${k.birim.isEmpty ? '' : ' ${k.birim}'}';
    return InkWell(
      onTap: () => _ayrinti(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k.gosterge, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                if (alanGoster) Text(k.alan, style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
              ]),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(deger,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
            ),
            if (k.not.isNotEmpty) const Padding(
              padding: EdgeInsets.only(left: 4, top: 2),
              child: Icon(Icons.notes, size: 16, color: Renk.soluk, semanticLabel: 'Açıklama var'),
            ),
          ]),
        ),
      ),
    );
  }

  void _ayrinti(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
            Text(k.gosterge, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('${k.alan} · ${arsivDonem(k)} · ${_deger(k)} ${k.birim}'.trim(), style: const TextStyle(fontSize: 14)),
            if (k.not.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Açıklama', style: TextStyle(fontWeight: FontWeight.w700, color: Renk.soluk)),
              Text(k.not, style: const TextStyle(fontSize: 14, height: 1.4)),
            ],
            if (k.kaynak.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Kaynak', style: TextStyle(fontWeight: FontWeight.w700, color: Renk.soluk)),
              Text(k.kaynak, style: const TextStyle(fontSize: 14)),
            ],
          ]),
        ),
      );
}
