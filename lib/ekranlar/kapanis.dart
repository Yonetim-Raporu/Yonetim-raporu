import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/ay_kapanis.dart';
import '../veri/kapanis.dart';
import '../veri/kaynak_merkezi.dart';
import '../veri/koordinasyon.dart';
import '../veri/mutabakat.dart';
import '../veri/sap_maliyet.dart';
import '../veri/urun_karlilik.dart';
import '../veri/kaynak_envanteri.dart' show adYili;
import '../veri/yil_ayikla.dart' show yilArsivleri, arsivKarsilastir;
import 'bilesenler.dart';
import 'urun_karlilik.dart' show maliyetTakipVerisi;

/// Koordinasyon Merkezi › Yıl Sonu Kapanış: yılın eksiksiz kapanması için beklenen kayıtlar.
/// Rakam tahmin edilmez; yalnızca kaynakların gelip gelmediği ve birbirini tutup tutmadığı gösterilir.
class KapanisSekmesi extends StatefulWidget {
  const KapanisSekmesi({super.key, required this.m});
  final OrtakVeriMerkezi m;

  @override
  State<KapanisSekmesi> createState() => _KapanisSekmesiState();
}

class _KapanisSekmesiState extends State<KapanisSekmesi> {
  late final Future<List<KapanisKalemi>> _f = _hesapla();

  Future<T?> _dene<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  Future<List<KapanisKalemi>> _hesapla() async {
    final y = Donem.yil, bugun = DateTime.now();
    final v = VeriDeposu.ben.tumVeri ?? VeriDeposu.ben.veri;
    final muhF = _dene(() => CiftlikRaporu.yukle(tum: true));
    final sapF = _dene(() async => SapMaliyet.json(await VeriDeposu.ben.sapMaliyet(tum: true)));
    final kmF = _dene(() async => KmListe.json(await VeriDeposu.ben.kmListe()));
    final muh = await muhF, sap = await sapF, km = await kmF;
    final l = <KapanisKalemi>[];

    // 1) Aylık kaynaklar
    l.add(aylikKapsam(
        baslik: 'Muhasebe gelir tabloları',
        kaynak: '${muh?.kaynak ?? 'Çiftlik Raporları'} (aylık sonuç)',
        sorumlu: kaynakSorumlusu[Bolum.muhasebe]!,
        yil: y,
        mevcut: {for (final a in muh?.aylik ?? const <AylikSonuc>[]) if (a.yil == y) a.ayNo},
        bugun: bugun));
    l.add(aylikKapsam(
        baslik: 'SAP Çiftlik Maliyet Raporu',
        kaynak: 'Mali Raporlar › Çiftlikler Maliyet Raporu SAP (aylık dosya)',
        sorumlu: 'Muhasebe (SAP raporu)',
        yil: y,
        mevcut: {for (final a in sap?.aylar ?? const <SmAy>[]) if (a.yil == y && a.hata == null) a.ay},
        bugun: bugun));
    if (v != null) {
      for (final c in const ['Şekersüt', 'Pan-Gev']) {
        final son = v.suruHareketleri.sonAy(c, y);
        l.add(aylikKapsam(
            baslik: 'Sürü Hareketleri – $c',
            kaynak: 'SÜRÜ HAREKETLERİ tablosu',
            sorumlu: kaynakSorumlusu[Bolum.suruHareketleri]!,
            yil: y,
            mevcut: {for (var a = 1; a <= son; a++) a},
            bugun: bugun));
      }
      l.add(aylikKapsam(
          baslik: 'Yem ve malzeme stok sayımı',
          kaynak: 'Çiftlikler : Stok Sayımları ve Tüketimleri (aylık dosya)',
          sorumlu: 'Stok sayım sorumlusu',
          yil: y,
          mevcut: {for (final s in v.stokSayimlari) if (s.yil == y) s.donemNo % 100},
          bugun: bugun));
    }

    // 2) Yeni yıl dosyası (2027 ve sonrası adından tanınır)
    if (y >= 2027) {
      final d = v?.yilDosyalari['maliyet_takip_$y'];
      final bulundu = d is Map && d['bulundu'] == true, hata = d is Map ? '${d['hata'] ?? ''}' : '';
      l.add(KapanisKalemi(
        baslik: 'Maliyet Takip $y dosyası',
        kaynak: '"ÇİFTLİKLER : MALİYET TAKİP $y" (Drive\'da bu adla aranır)',
        sorumlu: kaynakSorumlusu[Bolum.maliyetTakip]!,
        durum: bulundu ? KDurum.tamam : (hata.isNotEmpty ? KDurum.fark : KDurum.sureIcinde),
        aciklama: bulundu ? 'Dosya bulundu ve okundu.' : (hata.isNotEmpty ? hata : 'Dosya henüz açılmadı; açıldığında kendiliğinden bağlanır.'),
      ));
    }

    // 3) Dosya içi ve dosyalar arası kontroller
    final mt = maliyetTakipVerisi();
    if (mt != null) {
      final yazili = mt.ortakYazili;
      final fark = yazili == null ? 0.0 : mt.ortakToplam - yazili;
      l.add(KapanisKalemi(
        baslik: 'Maliyet Takip $y – tarım ortak giderleri',
        kaynak: 'ÇİFTLİKLER : MALİYET TAKİP $y › MALİYET ÖZET TARIM',
        sorumlu: kaynakSorumlusu[Bolum.maliyetTakip]!,
        durum: fark.abs() > 1 ? KDurum.fark : KDurum.tamam,
        aciklama: yazili == null
            ? 'TOPLAM hücresi okunamadı.'
            : fark.abs() > 1
                ? 'Aylar toplamı ${sayi(mt.ortakToplam)} ₺, TOPLAM hücresinde ${sayi(yazili)} ₺ yazıyor (fark ${sayi(fark)} ₺). '
                    'TOPLAM formülünün kapsadığı aylar kontrol edilmeli.'
                : 'Aylar toplamı TOPLAM hücresiyle aynı.',
      ));
    }
    if (v != null && !v.tarimsalUretim.bos) {
      final k = UrunKarlilik.hesapla(plan: v.tarimsalUretim, mt: mt, hasatYili: y);
      final f = k.alanFarklari;
      l.add(KapanisKalemi(
        baslik: 'Ekiliş alanları',
        kaynak: 'Tarımsal Faaliyet ve Maliyet Takip dosyaları',
        sorumlu: 'Ziraat birimi',
        durum: f.isEmpty ? KDurum.tamam : KDurum.fark,
        aciklama: f.isEmpty
            ? 'İki dosyada ekiliş alanları aynı.'
            : f.map((x) => '${x.$2} ${x.$1}: ${sayi(x.$3)} da / ${sayi(x.$4)} da').join(' · '),
      ));
    }
    if (km != null) {
      final ok = [for (final d in km.dosyalar) if (d.durum == 'okunamadi') d];
      l.add(KapanisKalemi(
        baslik: 'Okunamayan kaynak dosyalar',
        kaynak: 'Kaynak Merkezi',
        sorumlu: 'Uygulama yöneticisi',
        durum: ok.isEmpty ? KDurum.tamam : KDurum.fark,
        aciklama: ok.isEmpty ? 'Okunamayan dosya yok.' : '${ok.length} dosya okunamıyor; Kaynak Merkezi › "Okunamadı" filtresinden incelenebilir.',
      ));
    }

    // 4) Aylık mutabakat (Ekim 2026'dan itibaren)
    for (var ay = 1; ay <= 12; ay++) {
      if (y * 12 + ay < 2026 * 12 + 10 || DateTime(y, ay + 1, 1).isAfter(bugun)) continue;
      final s = mutabakatHesapla(widget.m, (yil: y, ay: ay), bugun: bugun);
      final fark = s.say(MDurum.fark), bek = s.say(MDurum.bekleniyor);
      final kap = ayinKapanisi(ayKapanislari(v?.ayKapanis ?? const []), y, ay);
      final deg = kap.isEmpty ? const <KapanisDegisimi>[] : kapanisDegisimleri(kap, s);
      l.add(KapanisKalemi(
        baslik: 'Mutabakat ve ay kapanışı – ${raporAylari[ay - 1]} $y',
        kaynak: 'Koordinasyon Merkezi › Mutabakat',
        sorumlu: 'Kaynakların sorumluları (Mutabakat sekmesinde kalem bazında)',
        durum: deg.isNotEmpty || fark > 0
            ? KDurum.fark
            : kap.isNotEmpty
                ? KDurum.tamam
                : (s.kayitSuresi ? KDurum.sureIcinde : KDurum.gecikti),
        aciklama: '${s.say(MDurum.mutabik)} mutabık, $fark fark, $bek bekleyen kalem. '
            '${kap.isEmpty ? 'Ay henüz kapatılmadı.' : 'Ay kapatıldı (${kap.first.tarih}).'}'
            '${deg.isEmpty ? '' : ' Kapanıştan sonra ${deg.length} kalemin kaynağı değişti.'}',
      ));
    }
    return l;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<KapanisKalemi>>(
        future: _f,
        builder: (context, s) {
          final l = s.data;
          if (l == null) return const Center(child: CircularProgressIndicator());
          int say(KDurum d) => l.where((k) => k.durum == d).length;
          return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
            BilgiKutusu(
                yazi: '${Donem.yil} yılının eksiksiz kapanması için beklenen kayıtlar. Bir ayın kayıt süresi izleyen ayın 10\'unda dolar. '
                    'Rakam tahmin edilmez; yalnızca kaynakların gelip gelmediği ve birbirini tutup tutmadığı gösterilir. '
                    'Farklar kaynağında düzeltilir.'),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final d in KDurum.values)
                Chip(
                  label: Text('${d.ad}: ${say(d)}', style: TextStyle(color: _renk(d), fontWeight: FontWeight.w600)),
                  backgroundColor: _zemin(d),
                  side: BorderSide.none,
                ),
            ]),
            const SizedBox(height: 8),
            const YilArsivKarti(),
            const SizedBox(height: 8),
            for (final k in [...l]..sort((a, b) => _sira(a.durum).compareTo(_sira(b.durum))))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(k.baslik, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: _zemin(k.durum), borderRadius: BorderRadius.circular(10)),
                        child: Text(k.durum.ad, style: TextStyle(fontSize: 12, color: _renk(k.durum), fontWeight: FontWeight.w700)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(k.aciklama, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 4),
                    Text('Kaynak: ${k.kaynak} · Sorumlu: ${k.sorumlu}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                  ]),
                ),
              ),
          ]);
        },
      );
}

int _sira(KDurum d) => switch (d) { KDurum.gecikti => 0, KDurum.fark => 1, KDurum.sureIcinde => 2, KDurum.tamam => 3 };

Color _renk(KDurum d) => switch (d) {
      KDurum.tamam => Renk.yesil,
      KDurum.fark => Renk.kirmizi,
      KDurum.gecikti => Renk.kirmizi,
      KDurum.sureIcinde => Renk.amber,
    };

Color _zemin(KDurum d) => switch (d) {
      KDurum.tamam => Renk.yesilAcik,
      KDurum.fark => Renk.kirmiziAcik,
      KDurum.gecikti => Renk.kirmiziAcik,
      KDurum.sureIcinde => Renk.amberAcik,
    };


/// Yıl arşivi (14.12.2026 kararı): 31.12 mutabakatı onaylanınca yılın verisi bir kez dondurulur ve o yılın kaynak
/// dosyaları artık okunmaz (dosyalar Drive'da kalır). Önce "Deneme arşivi" ile canlı veriyle karşılaştırılır.
/// KVKK: arşiv, uygulamanın zaten aldığı toplu ve maskelenmiş veridir.
class YilArsivKarti extends StatefulWidget {
  const YilArsivKarti({super.key});

  @override
  State<YilArsivKarti> createState() => _YilArsivKartiState();
}

class _YilArsivKartiState extends State<YilArsivKarti> {
  bool _calisiyor = false;
  String? _mesaj;
  List<(String, int, int)>? _karsilastirma;

  int get _yil => Donem.yil;

  Future<void> _deneme() async {
    setState(() {
      _calisiyor = true;
      _mesaj = 'Deneme arşivi hazırlanıyor (birkaç dakika sürebilir)…';
      _karsilastirma = null;
    });
    try {
      final r = await VeriDeposu.ben.yilArsivle(_yil, deneme: true);
      final arsiv = await VeriDeposu.ben.yilArsivi(_yil);
      final canli = VeriDeposu.ben.canliHam ?? const <String, dynamic>{};
      setState(() {
        _mesaj = '${r['mesaj']}';
        _karsilastirma = arsivKarsilastir(canli, arsiv, _yil);
      });
      await VeriDeposu.ben.yenile(canli: true);
    } catch (e) {
      setState(() => _mesaj = '$e');
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  Future<void> _arsivle() async {
    // Okunmayacak dosyalar: adında bu yıl geçen ve uygulamanın okuduğu dosyalar.
    List<String> dosyalar = const [];
    try {
      final km = KmListe.json(await VeriDeposu.ben.kmListe());
      dosyalar = [
        for (final d in km.dosyalar)
          if (adYili(d.ad, d.klasor) == _yil && const {'kullaniliyor', 'dahil', 'guncellenmis', 'envanterde'}.contains(d.durum)) d.ad
      ]..sort();
    } catch (_) {}
    if (!mounted) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$_yil yılını arşive al'),
        content: Text(
            '$_yil yılının bütün verisi bugünkü hâliyle dondurulur ve uygulamada bu arşivden gösterilir.\n\n'
            'Okunmayı bırakacak dosyalar: ${dosyalar.length}'
            '${dosyalar.isEmpty ? '' : '\n• ${dosyalar.take(6).join('\n• ')}${dosyalar.length > 6 ? '\n… ve ${dosyalar.length - 6} dosya daha' : ''}'}\n\n'
            'Dosyalar Drive\'da kalır, silinmez. Sonradan bir $_yil dosyasında düzeltme gerekirse "Arşivi yeniden aç" ile yıl tekrar canlı okunur.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Arşive al')),
        ],
      ),
    );
    if (onay != true) return;
    setState(() {
      _calisiyor = true;
      _mesaj = 'Arşivleniyor (birkaç dakika sürebilir)…';
    });
    try {
      final r = await VeriDeposu.ben.yilArsivle(_yil, deneme: false);
      setState(() => _mesaj = '${r['mesaj']}');
      await VeriDeposu.ben.yenile(canli: true);
    } catch (e) {
      setState(() => _mesaj = '$e');
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  Future<void> _ac() async {
    setState(() => _calisiyor = true);
    try {
      final r = await VeriDeposu.ben.yilArsivAc(_yil);
      setState(() => _mesaj = '${r['mesaj']}');
      await VeriDeposu.ben.yenile(canli: true);
    } catch (e) {
      setState(() => _mesaj = '$e');
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: VeriDeposu.ben, builder: (context, _) => _kart());

  Widget _kart() {
    final d = VeriDeposu.ben;
    final arsiv = yilArsivleri(d.canliHam)[_yil];
    final kapali = arsiv != null && !arsiv.deneme;
    final devirOnayli = (d.tumVeri ?? d.veri)?.acilisDevri.any((r) => r.isNotEmpty && '${r[0]}' == '${_yil + 1}') ?? false;
    final farkli = _karsilastirma?.where((x) => x.$2 != x.$3).toList();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('$_yil Yıl Arşivi', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
              kapali
                  ? '$_yil arşivde (${arsiv.tarih}). Bu yılın kaynak dosyaları okunmuyor; veriler arşivden gösteriliyor.'
                  : devirOnayli
                      ? '31.12.$_yil mutabakatı onaylandı. Yıl arşive alınabilir; önce deneme arşiviyle karşılaştırmanız önerilir.'
                      : 'Arşiv, 31.12.$_yil mutabakatı (${_yil + 1} açılış devri) onaylandıktan sonra açılır. '
                          'Şimdi deneme arşivi oluşturup canlı veriyle karşılaştırabilirsiniz; deneme okumayı durdurmaz.'
                          '${arsiv?.deneme == true ? '\nSon deneme arşivi: ${arsiv!.tarih}' : ''}',
              style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 6, children: [
            if (!kapali)
              OutlinedButton.icon(
                  onPressed: _calisiyor ? null : _deneme, icon: const Icon(Icons.science_outlined, size: 18), label: const Text('Deneme arşivi')),
            if (!kapali)
              FilledButton.icon(
                  onPressed: _calisiyor || !devirOnayli ? null : _arsivle,
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text('$_yil yılını arşive al')),
            if (kapali)
              OutlinedButton.icon(
                  onPressed: _calisiyor ? null : _ac, icon: const Icon(Icons.lock_open_outlined, size: 18), label: const Text('Arşivi yeniden aç')),
          ]),
          if (_calisiyor) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
          if (_mesaj != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_mesaj!, style: const TextStyle(fontSize: 12.5))),
          if (_karsilastirma != null) ...[
            const SizedBox(height: 6),
            Text(
                farkli!.isEmpty
                    ? 'Karşılaştırma: ${_karsilastirma!.length} bölümün tamamında $_yil kayıt sayıları canlı veriyle aynı.'
                    : 'Karşılaştırma: ${_karsilastirma!.length - farkli.length} bölüm aynı, ${farkli.length} bölümde fark var:',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: farkli.isEmpty ? Renk.yesil : Renk.amber)),
            for (final (k, c, a) in farkli.take(8))
              Text('• $k: canlı $c · arşiv $a', style: const TextStyle(fontSize: 12)),
            if (farkli.length > 8) Text('… ve ${farkli.length - 8} bölüm daha', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
          ],
        ]),
      ),
    );
  }
}
