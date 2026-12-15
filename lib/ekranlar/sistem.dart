/// Sistem Yönetimi: Zamanlanmış İşler ve Kaynak Ayarları. Uygulamanın sunucuda düzenli çalışan işleri ve okuduğu
/// kaynak dosyalar Claude'a gerek kalmadan buradan izlenir ve yönetilir. Yalnızca sahibine özeldir.
/// KVKK: bu ekranlar kişisel veri göstermez; yalnızca iş adı, zaman, durum ve dosya/klasör bilgisi gelir.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/sistem.dart';
import 'bilesenler.dart';

String _zaman(DateTime? d) => d == null ? '—' : zamanBicim(d);

// ---------------------------------------------------------------------------------------------------------------
// ZAMANLANMIŞ İŞLER

class ZamanliIslerEkran extends StatefulWidget {
  const ZamanliIslerEkran({super.key});
  @override
  State<ZamanliIslerEkran> createState() => _ZamanliIslerEkranState();
}

class _ZamanliIslerEkranState extends State<ZamanliIslerEkran> {
  late Future<ZamanliIsler> _f = _yukle();
  final Set<String> _isleniyor = {};

  Future<ZamanliIsler> _yukle() async => ZamanliIsler.json(await VeriDeposu.ben.ziListe());
  void _yenile() => setState(() => _f = _yukle());

  Future<void> _islem(String anahtar, Future<Map<String, dynamic>> Function() f) async {
    setState(() => _isleniyor.add(anahtar));
    try {
      final j = await f();
      if (mounted) bildir(context, '${j['mesaj'] ?? 'Tamam.'}');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, hataMetni('$e'));
    } finally {
      if (mounted) setState(() => _isleniyor.remove(anahtar));
    }
  }

  Future<void> _acKapa(ZamanliIs i, bool acik) async {
    if (!acik) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('İşi kapat'),
          content: Text('"${i.ad}" zamanlanmış olarak çalışmayacak. Bağlı bölümler bu iş yeniden açılana kadar güncellenmez.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kapat')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _islem(i.anahtar, () => VeriDeposu.ben.ziAcKapa(i.anahtar, acik));
  }

  void _ayrinti(ZamanliIs i) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (c, kaydir) => ListView(
          controller: kaydir,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(i.ad, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Renk.yazi)),
            const SizedBox(height: 4),
            Text(i.zaman, style: const TextStyle(color: Renk.soluk)),
            const SizedBox(height: 10),
            Text(i.aciklama, style: const TextStyle(fontSize: 14, color: Renk.yazi)),
            const SizedBox(height: 14),
            Buton(
              yazi: i.kuyrukta ? 'Sırada bekliyor' : 'Şimdi çalıştır',
              ikon: Icons.play_arrow_rounded,
              onTap: i.kuyrukta
                  ? null
                  : () {
                      Navigator.pop(c);
                      _islem(i.anahtar, () => VeriDeposu.ben.ziSimdi(i.anahtar));
                    },
            ),
            const SizedBox(height: 16),
            const Text('Son çalışmalar', style: TextStyle(fontWeight: FontWeight.w700, color: Renk.yazi)),
            const SizedBox(height: 6),
            if (i.kayitlar.isEmpty)
              const Text('Bu sürümle birlikte kayıt tutulmaya başlandı; henüz çalışma kaydı yok.',
                  style: TextStyle(color: Renk.soluk)),
            for (final k in i.kayitlar)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(k.hata ? Icons.error_outline : Icons.check_circle_outline,
                      size: 18, color: k.hata ? Renk.kirmizi : Renk.yesil),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_zaman(k.zaman)} · ${k.sure} sn${k.elle ? ' · elle başlatıldı' : ''}',
                          style: const TextStyle(fontSize: 13, color: Renk.soluk)),
                      if (k.mesaj.isNotEmpty) Text(k.mesaj, style: const TextStyle(fontSize: 13.5, color: Renk.yazi)),
                    ]),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  Widget _isSatiri(ZamanliIs i, DateTime simdi) {
    final s = i.son, mesgul = _isleniyor.contains(i.anahtar), uyari = i.uyari(simdi);
    final renk = !i.acik ? Renk.soluk : (uyari ? Renk.kirmizi : Renk.yesil);
    final alt = s == null
        ? (i.acik ? 'Henüz kayıt yok' : 'Kapalı')
        : '${s.hata ? 'Hata' : 'Son çalışma'}: ${_zaman(s.zaman)}${i.kuyrukta ? ' · sırada' : ''}';
    return InkWell(
      onTap: () => _ayrinti(i),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(Icons.circle, size: 11, color: renk),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.ad, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi, fontSize: 14.5)),
              Text('${i.zaman}\n$alt', style: TextStyle(fontSize: 12.5, color: uyari ? Renk.kirmizi : Renk.soluk)),
            ]),
          ),
          mesgul
              ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
              : Switch(value: i.acik, onChanged: (v) => _acKapa(i, v)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Zamanlanmış İşler'),
            actions: [IconButton(tooltip: 'Yenile', onPressed: _yenile, icon: const Icon(Icons.refresh))],
            bottom: const TabBar(tabs: [Tab(text: 'Uygulama sunucusu'), Tab(text: 'Claude görevleri')]),
          ),
          body: FutureBuilder<ZamanliIsler>(
            future: _f,
            builder: (c, s) {
              if (s.hasError) return HataGovde(mesaj: '${s.error}', yenile: _yenile);
              final v = s.data;
              if (v == null) return const Center(child: CircularProgressIndicator());
              final sorunlu = v.isler.where((i) => i.uyari(v.saat)).length;
              return TabBarView(children: [
                RefreshIndicator(
                  onRefresh: () async => _yenile(),
                  child: ListView(padding: const EdgeInsets.all(14), children: [
                    BilgiKutusu(
                      uyari: sorunlu > 0,
                      yazi: sorunlu > 0
                          ? '$sorunlu iş son çalışmasında hata verdi ya da gecikti. Ayrıntı için işe dokunun.'
                          : 'Bu işler uygulama sunucusunda kendi zamanlamasıyla çalışır; Claude gerekmez. '
                              'Ayrıntı ve "Şimdi çalıştır" için işe dokunun.',
                    ),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                      child: Column(children: [for (final i in v.isler) _isSatiri(i, v.saat)]),
                    ),
                  ]),
                ),
                ListView(padding: const EdgeInsets.all(14), children: [
                  const BilgiKutusu(
                      yazi: 'Bu görevler Claude hesabındaki zamanlanmış görevlerle yürür; uygulamadan kontrol edilmez. '
                          'Sunucuya taşınabilecek olanlar aşağıda belirtilmiştir.'),
                  for (final g in v.claude)
                    Panel(
                      baslik: g.ad,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(g.zaman, style: const TextStyle(fontSize: 13, color: Renk.soluk)),
                        const SizedBox(height: 6),
                        Text(g.ne, style: const TextStyle(fontSize: 13.5, color: Renk.yazi)),
                        const SizedBox(height: 6),
                        Text(g.durum, style: const TextStyle(fontSize: 13.5, color: Renk.amber, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                ]),
              ]);
            },
          ),
        ),
      );
}

// ---------------------------------------------------------------------------------------------------------------
// KAYNAK AYARLARI

class KaynakAyarlariEkran extends StatefulWidget {
  const KaynakAyarlariEkran({super.key});
  @override
  State<KaynakAyarlariEkran> createState() => _KaynakAyarlariEkranState();
}

class _KaynakAyarlariEkranState extends State<KaynakAyarlariEkran> {
  late Future<List<KaynakAyari>> _f = _yukle();
  String? _bolum;

  Future<List<KaynakAyari>> _yukle() async => kaynakAyarlari(await VeriDeposu.ben.kaListe());
  void _yenile() => setState(() => _f = _yukle());

  Future<void> _degistir(KaynakAyari k) async {
    final ctl = TextEditingController();
    final deger = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(k.ad),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Yeni ${k.klasor ? 'klasörün' : 'dosyanın'} Drive bağlantısını yapıştırın (${k.turAdi}).',
              style: const TextStyle(fontSize: 13.5)),
          const SizedBox(height: 10),
          TextField(controller: ctl, autofocus: true, decoration: const InputDecoration(hintText: 'https://drive.google.com/…')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Kontrol et ve kaydet')),
        ],
      ),
    );
    if (deger == null || deger.isEmpty || !mounted) return;
    try {
      var j = await VeriDeposu.ben.kaAyarla(k.anahtar, deger);
      if (j['onayGerekli'] == true && mounted) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Yapı farklı'),
            content: Text('${j['mesaj']}'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
            ],
          ),
        );
        if (ok != true) return;
        j = await VeriDeposu.ben.kaAyarla(k.anahtar, deger, onay: true);
      }
      if (mounted) bildir(context, '${j['mesaj']}');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, hataMetni('$e'));
    }
  }

  Future<void> _sifirla(KaynakAyari k) async {
    try {
      final j = await VeriDeposu.ben.kaSifirla(k.anahtar);
      if (mounted) bildir(context, '${j['mesaj']}');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, hataMetni('$e'));
    }
  }

  void _ayrinti(KaynakAyari k) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(k.ad, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Renk.yazi)),
            const SizedBox(height: 4),
            Text('${k.bolum} · ${k.turAdi}${k.degisti ? ' · uygulamadan değiştirildi' : ''}',
                style: const TextStyle(color: Renk.soluk, fontSize: 13)),
            const SizedBox(height: 10),
            Text(k.erisim ? 'Kaynak: ${k.dosyaAdi}\nSon değişiklik: ${k.tarih}' : 'Kaynak açılamıyor.',
                style: const TextStyle(fontSize: 14, color: Renk.yazi)),
            for (final s in k.sorunlar)
              Padding(padding: const EdgeInsets.only(top: 6), child: Text(s, style: const TextStyle(color: Renk.kirmizi, fontSize: 13.5))),
            if (k.not.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(k.not, style: const TextStyle(color: Renk.soluk, fontSize: 13))),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                  child: Buton(
                      yazi: 'Değiştir',
                      ikon: Icons.swap_horiz,
                      onTap: () {
                        Navigator.pop(c);
                        _degistir(k);
                      })),
              const SizedBox(width: 8),
              Expanded(
                  child: Buton(
                      yazi: "Drive'da aç",
                      renk: ButonRenk.ikincil,
                      ikon: Icons.open_in_new,
                      onTap: k.erisim ? () => launchUrl(Uri.parse(k.baglanti), mode: LaunchMode.externalApplication) : null)),
            ]),
            if (k.degisti) ...[
              const SizedBox(height: 8),
              Buton(
                  yazi: 'Varsayılana dön',
                  renk: ButonRenk.tehlike,
                  ikon: Icons.undo,
                  onTap: () {
                    Navigator.pop(c);
                    _sifirla(k);
                  }),
            ],
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Kaynak Ayarları'),
          actions: [IconButton(tooltip: 'Yenile', onPressed: _yenile, icon: const Icon(Icons.refresh))],
        ),
        body: FutureBuilder<List<KaynakAyari>>(
          future: _f,
          builder: (c, s) {
            if (s.hasError) return HataGovde(mesaj: '${s.error}', yenile: _yenile);
            final l = s.data;
            if (l == null) return const Center(child: CircularProgressIndicator());
            final bolumler = <String>{for (final k in l) k.bolum}.toList();
            final secili = _bolum != null && bolumler.contains(_bolum) ? _bolum! : (bolumler.isEmpty ? '' : bolumler.first);
            final sorunlu = l.where((k) => k.sorunlu).length;
            final gorunen = l.where((k) => k.bolum == secili).toList();
            return ListView(padding: const EdgeInsets.all(14), children: [
              BilgiKutusu(
                uyari: sorunlu > 0,
                yazi: sorunlu > 0
                    ? '$sorunlu kaynakta sorun var (kırmızı). Dosya taşındıysa ya da yeniden oluşturulduysa kaynağa dokunup yeni bağlantıyı girin.'
                    : 'Bütün kaynaklar açılabiliyor ve beklenen yapıda. Bir dosya taşınır ya da yenisi açılırsa buradan değiştirebilirsiniz.',
              ),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final b in bolumler)
                  ChoiceChip(
                    label: Text('$b${l.any((k) => k.bolum == b && k.sorunlu) ? ' •' : ''}'),
                    selected: b == secili,
                    onSelected: (_) => setState(() => _bolum = b),
                  ),
              ]),
              const SizedBox(height: 10),
              Panel(
                padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                child: Column(children: [
                  for (final k in gorunen)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      onTap: () => _ayrinti(k),
                      leading: Icon(k.klasor ? Icons.folder_outlined : Icons.table_chart_outlined,
                          color: k.sorunlu ? Renk.kirmizi : Renk.ana),
                      title: Text(k.ad, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text(
                        k.sorunlu ? (k.sorunlar.isEmpty ? 'Açılamıyor' : k.sorunlar.first) : '${k.dosyaAdi}${k.degisti ? ' · değiştirildi' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: k.sorunlu ? Renk.kirmizi : Renk.soluk),
                      ),
                      trailing: const Icon(Icons.chevron_right, color: Renk.soluk),
                    ),
                ]),
              ),
            ]);
          },
        ),
      );
}
