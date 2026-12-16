import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../servis/guncelleme.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/model.dart';
import 'arac_masraf.dart';
import 'stok_suru.dart';
import 'bakim_onarim.dart';
import 'bilesenler.dart';
import 'ciftlik_rapor.dart';
import 'esk.dart';
import 'gecmis.dart';
import 'gunluk.dart';
import 'haftalik.dart';
import 'hastalik.dart';
import 'sureme.dart';
import 'mali.dart';
import 'tarim.dart';
import 'tarla.dart';
import 'uretim_karlilik.dart';

/// Tarla Haritası paylaşımları (uygulama sahibi için): görüntüleme / düzenleme yetkisi, aç-kapat, sil.
/// Her paylaşımın kendi linki vardır; ana bağlantı linki paylaşılmaz.
class PaylasimEkrani extends StatefulWidget {
  const PaylasimEkrani({super.key});
  @override
  State<PaylasimEkrani> createState() => _PaylasimEkraniState();
}

class _PaylasimEkraniState extends State<PaylasimEkrani> {
  bool _mesgul = false;

  Future<void> _yap(String tur,
      {String id = '', String etiket = '', String yetki = 'gor', List<String>? menuler, bool? maliDetay, int? sure}) async {
    setState(() => _mesgul = true);
    try {
      final m = await VeriDeposu.ben
          .paylasimYonet(tur, id: id, etiket: etiket, yetki: yetki, menuler: menuler, maliDetay: maliDetay, sure: sure);
      if (mounted) bildir(context, m);
    } catch (e) {
      if (mounted) bildir(context, '$e');
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }

  Future<void> _ekle() async {
    final r = await showDialog<(String, String, List<String>, int)>(context: context, builder: (_) => const _PaylasimEkle());
    if (r != null) await _yap('paylasimEkle', etiket: r.$1, yetki: r.$2, menuler: r.$3, sure: r.$4);
  }

  Future<void> _adDegistir(PaylasimKaydi p) async {
    final t = TextEditingController(text: p.etiket);
    final ad = await showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
              title: const Text('Paylaşım adı'),
              content: TextField(
                  controller: t,
                  maxLength: 40,
                  decoration: const InputDecoration(helperText: 'KVKK: kişi adı değil görev / birim yazın')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d), child: const Text('Vazgeç')),
                FilledButton(onPressed: () => Navigator.pop(d, t.text.trim()), child: const Text('Kaydet')),
              ],
            ));
    t.dispose();
    if (ad != null && ad.isNotEmpty && ad != p.etiket) await _yap('paylasimAd', id: p.id, etiket: ad);
  }

  Future<void> _sureDegistir(PaylasimKaydi p) async {
    final g = await showDialog<int>(
        context: context,
        builder: (d) => SimpleDialog(title: Text('${p.etiket} – paylaşım süresi'), children: [
              for (final x in paylasimSureleri.entries)
                SimpleDialogOption(onPressed: () => Navigator.pop(d, x.key), child: Text('${x.value} (bugünden itibaren)')),
            ]));
    if (g != null) await _yap('paylasimSure', id: p.id, sure: g);
  }

  Future<void> _yenile(PaylasimKaydi p) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: Text('${p.etiket} için link yenilensin mi?'),
              content: const Text('Eski link hemen çalışmaz olur; menüler, yetki ve süre aynı kalır. '
                  'Yeni linki kişiye tekrar göndermeniz gerekir. Link başkasına iletildiyse bu yolu kullanın.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Yenile')),
              ],
            ));
    if (ok == true) await _yap('paylasimYenile', id: p.id);
  }

  Future<void> _sil(PaylasimKaydi p) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: Text('${p.etiket} paylaşımı silinsin mi?'),
              content: const Text('Link kalıcı olarak geçersiz olur. Tekrar paylaşmak için yeni paylaşım açmanız gerekir.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Vazgeç')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Sil')),
              ],
            ));
    if (ok == true) await _yap('paylasimSil', id: p.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: VeriDeposu.ben,
        builder: (context, _) {
          final l = VeriDeposu.ben.veri?.paylasimlar ?? const <PaylasimKaydi>[];
          return Scaffold(
            appBar: AppBar(title: const Text('Tarım ve Hayvancılık paylaşımı')),
            floatingActionButton: FloatingActionButton.extended(
                onPressed: _mesgul ? null : _ekle, icon: const Icon(Icons.person_add_alt), label: const Text('Yeni paylaşım')),
            body: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 90), children: [
              const _Kurallar(),
              if (_mesgul) const LinearProgressIndicator(),
              if (l.isNotEmpty) _GorunumOzeti(l: l),
              if (l.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('Henüz paylaşım yok.', style: TextStyle(color: Renk.soluk))),
              for (final p in l) _kart(p),
            ]),
          );
        },
      );

  /// Paylaşım kartı: kapalıyken tek satır özet (ad, durum, yetki, menü sayısı, süre); açılınca ayrıntılar ve ayarlar.
  Widget _kart(PaylasimKaydi p) {
    final sure = p.suresiDoldu
        ? 'süresi doldu'
        : p.bitis.isEmpty
            ? 'süresiz'
            : '${_gun(p.bitis)} tarihine kadar';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        key: PageStorageKey('paylasim-${p.id}'),
        tilePadding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        title: Text(p.etiket, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        subtitle: Text(
            '${p.duzenler ? 'Düzenleme' : 'Görüntüleme'} · ${p.menuler.length} menü · $sure',
            style: TextStyle(fontSize: 12.5, color: p.suresiDoldu ? Renk.amber : Renk.soluk)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(p.acik ? 'Açık' : 'Kapalı',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.acik ? Renk.yesil : Renk.amber)),
          Switch(value: p.acik, onChanged: _mesgul ? null : (x) => _yap(x ? 'paylasimAc' : 'paylasimKapat', id: p.id)),
        ]),
        children: [
          Text(p.menuler.isEmpty ? 'Açık menü yok' : p.menuler.map((m) => paylasimMenuAdlari[m] ?? m).join(' · '),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Renk.ana)),
          const SizedBox(height: 4),
          Text(
              'Açılış: ${p.olusturma}${p.degisiklik.isEmpty ? '' : ' · son değişiklik: ${p.degisiklik}'}\n'
              '${p.sonErisim.isEmpty ? 'Erişim: henüz açılmadı' : 'Son erişim: ${p.sonErisim} · toplam ${p.erisimSayisi} kez'}',
              style: const TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'gor', label: Text('Görüntüleme'), icon: Icon(Icons.visibility_outlined)),
              ButtonSegment(value: 'duzenle', label: Text('Düzenleme'), icon: Icon(Icons.edit_outlined)),
            ],
            selected: {p.yetki},
            onSelectionChanged: _mesgul ? null : (x) => _yap('paylasimYetki', id: p.id, yetki: x.first),
          ),
          _MenuSecimi(
            secili: p.menuler.toSet(),
            degis: _mesgul
                ? null
                : (k, x) => _yap('paylasimMenu', id: p.id, menuler: [
                      for (final m in paylasimMenuAdlari.keys)
                        if (m == k ? x : p.menuler.contains(m)) m
                    ]),
          ),
          if (p.menuler.contains('mali')) ...[
            const SizedBox(height: 6),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Mali: özet')),
                ButtonSegment(value: true, label: Text('Mali: fatura bazında')),
              ],
              selected: {p.maliDetay},
              onSelectionChanged: _mesgul ? null : (x) => _yap('paylasimMali', id: p.id, maliDetay: x.first),
            ),
          ],
          const SizedBox(height: 4),
          Row(children: [
            Expanded(
              child: TextButton.icon(
                  onPressed: !p.calisiyor || p.link.isEmpty
                      ? null
                      : () => Share.share(
                          'Tarım ve Hayvancılık (${p.menuler.map((m) => paylasimMenuAdlari[m] ?? m).join(', ')}). '
                          'Linki telefonda ya da bilgisayarda tarayıcıda, şirket Google hesabınızla (@panagro.com.tr) açın:\n${p.link}',
                          subject: 'Tarım ve Hayvancılık paylaşımı'),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Linki gönder')),
            ),
            IconButton(
                tooltip: 'Linki kopyala',
                onPressed: !p.calisiyor || p.link.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: p.link));
                        bildir(context, 'Link kopyalandı.');
                      },
                icon: const Icon(Icons.copy)),
            PopupMenuButton<String>(
              tooltip: 'Diğer işlemler',
              enabled: !_mesgul,
              onSelected: (x) => switch (x) {
                'sure' => _sureDegistir(p),
                'yenile' => _yenile(p),
                'ad' => _adDegistir(p),
                _ => _sil(p),
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'sure', child: ListTile(leading: Icon(Icons.timer_outlined), title: Text('Süreyi değiştir'))),
                PopupMenuItem(value: 'yenile', child: ListTile(leading: Icon(Icons.autorenew), title: Text('Linki yenile'))),
                PopupMenuItem(value: 'ad', child: ListTile(leading: Icon(Icons.drive_file_rename_outline), title: Text('Adını değiştir'))),
                PopupMenuItem(value: 'sil', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Sil'))),
              ],
            ),
          ]),
        ],
      ),
    );
  }
}

/// Paylaşım kuralları: varsayılan kapalı, dokununca açılır.
class _Kurallar extends StatelessWidget {
  const _Kurallar();

  @override
  Widget build(BuildContext context) => const Card(
        margin: EdgeInsets.only(bottom: 8),
        child: ExpansionTile(
          shape: Border(),
          leading: Icon(Icons.info_outline, color: Renk.mavi),
          title: Text('Paylaşım kuralları ve KVKK', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('Yalnızca @panagro.com.tr hesabıyla açılır; düzenleme yalnızca Tarla Haritası\'nda',
              style: TextStyle(fontSize: 12, color: Renk.soluk)),
          childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            Text(
                '• Link tarayıcıda "Tarım ve Hayvancılık" panelini açar; veri tarayıcıda saklanmaz.\n'
                '• İşareti kaldırılan menü ve verisi hemen kapanır. Süre dolunca link kapanır; "Linki yenile" eski linki geçersiz kılar.\n'
                '• Düzenleme yalnızca Tarla Haritası\'nda geçerlidir; girişler paylaşım adıyla işaretlenir.\n'
                '• Paylaşılmaz: Yönetim Özeti, Kritik Göstergeler, Yönetici Gelişimi, Bildirimler, Veri Denetimi, Soru Sor, Veteriner Kontrol Paneli, '
                'Toplantı Notları ve Günlük.\n'
                '• Mali Raporlar ve Ürün Takibi çiftlik bazında muhasebe ve maliyet toplamlarını içerir (ticari gizli bilgi).\n'
                '• KVKK: personel sayıları, kişi adları, plaka, sürücü ve tedarikçi bilgisi gönderilmez. Paylaşım adına kişi adı değil '
                'görev / birim yazın.',
                style: TextStyle(fontSize: 13, height: 1.45)),
          ],
        ),
      );
}

/// Kimin hangi bölümü gördüğünün özeti: yalnızca açık ve süresi dolmamış paylaşımlar, paylaşım başına tek satır.
class _GorunumOzeti extends StatelessWidget {
  const _GorunumOzeti({required this.l});
  final List<PaylasimKaydi> l;

  @override
  Widget build(BuildContext context) {
    final acik = [for (final p in l) if (p.calisiyor) p];
    final kapali = [for (final p in l) if (!p.calisiyor) p.etiket];
    String menu(PaylasimKaydi p, String m) =>
        '${paylasimMenuAdlari[m] ?? m}${m == 'tarla' && p.duzenler ? ' (düzenleme)' : m == 'mali' ? (p.maliDetay ? ' (fatura bazında)' : ' (özet)') : ''}';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Kim neyi görüyor (${acik.length} açık paylaşım)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          if (acik.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 4), child: Text('Şu anda açık paylaşım yok.', style: TextStyle(color: Renk.soluk))),
          for (final p in acik)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${p.etiket}: ', style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.ana)),
                TextSpan(text: p.menuler.map((m) => menu(p, m)).join(' · ')),
              ]), style: const TextStyle(fontSize: 13.5)),
            ),
          if (kapali.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Kapalı / süresi dolmuş: ${kapali.join(' · ')}', style: const TextStyle(fontSize: 12.5, color: Renk.amber)),
            ),
        ]),
      ),
    );
  }
}

/// Paylaşım süreleri (gün → etiket); 0 = süresiz.
const paylasimSureleri = {30: '30 gün', 90: '90 gün', 180: '180 gün', 0: 'Süresiz'};

/// yyyy-MM-dd → dd.MM.yyyy
String _gun(String s) {
  final p = s.split('-');
  return p.length == 3 ? '${p[2]}.${p[1]}.${p[0]}' : s;
}

/// Paylaşımda seçilebilen menüler, ana menüdeki gruplarla aynı sırada (web panelindeki adlarıyla).
const paylasimMenuGruplari = <(String, List<String>)>[
  ('Panolar', ['gunluk', 'haftalik']),
  ('Mali', ['mali']),
  ('Ziraat', ['ziraat', 'urun', 'tarla']),
  ('Hayvancılık', ['hayvan', 'ciftlikRapor', 'stokSuru', 'sureme', 'hastalik', 'esk']),
  ('Ortak – Makine ve Bakım', ['bakim', 'aracMasraf']),
  ('Arşiv', ['gecmis']),
];

const paylasimMenuAdlari = {
  'gunluk': 'Günlük Pano',
  'haftalik': 'Haftalık Pano',
  'mali': 'Mali Raporlar',
  'ziraat': 'Ziraat Faaliyetleri',
  'urun': 'Ürün Takibi',
  'tarla': 'Tarla Haritası',
  'hayvan': 'Hayvancılık Faaliyetleri',
  'ciftlikRapor': 'Çiftlik Sonuçları',
  'stokSuru': 'Sürü Hareketleri ve Stok Sayımı',
  'sureme': 'Üreme ve Uygulamalar',
  'hastalik': 'Hastalık Dağılımı',
  'esk': 'ESK – Et ve Süt Kurumu',
  'bakim': 'Bakım Onarım',
  'aracMasraf': 'Araç Masrafları',
  'gecmis': 'Geçmiş Yıllar',
};

/// Paylaşılan kişinin ana ekranındaki menü kartları: başlık, açıklama, simge.
const _menuBilgi = <String, (String, IconData)>{
  'gunluk': ('Günün canlı hayvan, süt ve faaliyet özeti', Icons.today_outlined),
  'haftalik': ('Haftalık canlı hayvan, süt ve faaliyet özeti', Icons.date_range_outlined),
  'mali': ('Net sonuç, gelir, gider, kâr/zarar ve açık bakiyeler', Icons.account_balance_outlined),
  'ziraat': ('Ekim alanları, hasat ve verim, ziraat faaliyetleri', Icons.grass),
  'urun': ('Teslimat, satış, maliyet ve ürün kârlılığı', Icons.auto_graph),
  'tarla': ('Sezonlar, parseller, karşılaştırma ve ÇKS', Icons.map_outlined),
  'hayvan': ('Hayvan sayıları, süt, doğum ve kayıplar, işletme raporları', Icons.pets),
  'ciftlikRapor': ('Kâr/zarar ile süt, et ve tarım birim maliyetleri', Icons.query_stats),
  'stokSuru': ('Aylık sürü hareketleri ve yem/malzeme stok sayımı', Icons.inventory_2_outlined),
  'sureme': ('Doğum, tohumlama, gebelik, aşı, satış ve süt analizi', Icons.child_friendly_outlined),
  'hastalik': ('Aylara göre hastalıklar ve önleme tedbirleri', Icons.vaccines_outlined),
  'esk': ('ESK–Taşağıl besi: hafta, ay ve yıl sonuçları, kaynak tablolar', Icons.agriculture_outlined),
  'bakim': ('Bakım onarım kayıtları', Icons.build_outlined),
  'aracMasraf': ('Araç bazında muhasebe giderleri (tamir, akaryakıt, kira)', Icons.local_gas_station_outlined),
  'gecmis': ('Geçmiş yılların kayıtları ve çıkarılan dersler', Icons.history_edu_outlined),
};

/// Menü seçim çipleri, gruplu.
class _MenuSecimi extends StatelessWidget {
  const _MenuSecimi({required this.secili, required this.degis});
  final Set<String> secili;
  final void Function(String, bool)? degis;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final g in paylasimMenuGruplari) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(g.$1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
          ),
          Wrap(spacing: 6, children: [
            for (final k in g.$2)
              FilterChip(
                label: Text(paylasimMenuAdlari[k]!),
                showCheckmark: true,
                checkmarkColor: Colors.white,
                selectedColor: Renk.ana,
                labelStyle: TextStyle(
                    color: secili.contains(k) ? Colors.white : Renk.soluk,
                    fontWeight: secili.contains(k) ? FontWeight.w700 : FontWeight.w500),
                selected: secili.contains(k),
                onSelected: degis == null ? null : (x) => degis!(k, x),
              ),
          ]),
        ],
      ]);
}

class _PaylasimEkle extends StatefulWidget {
  const _PaylasimEkle();
  @override
  State<_PaylasimEkle> createState() => _PaylasimEkleState();
}

class _PaylasimEkleState extends State<_PaylasimEkle> {
  final _ad = TextEditingController();
  String _yetki = 'gor';
  final _menuler = <String>{'tarla'};
  int _sure = 90;
  @override
  void dispose() {
    _ad.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Yeni paylaşım'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _ad,
            maxLength: 40,
            decoration: const InputDecoration(
                labelText: 'Paylaşım adı (görev / birim)', hintText: 'Ör. Ziraat mühendisi – Aslım',
                helperText: 'KVKK: kişi adı yazmayın'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'gor', label: Text('Görüntüleme')),
              ButtonSegment(value: 'duzenle', label: Text('Düzenleme')),
            ],
            selected: {_yetki},
            onSelectionChanged: (x) => setState(() => _yetki = x.first),
          ),
          const SizedBox(height: 10),
          const Text('Görebileceği menüler (yeşil ✓ = görüyor)', style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
          _MenuSecimi(
              secili: _menuler, degis: (k, x) => setState(() => x ? _menuler.add(k) : _menuler.remove(k))),
          const SizedBox(height: 10),
          const Text('Paylaşım süresi (dolunca link kendiliğinden kapanır)', style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
          Wrap(spacing: 6, children: [
            for (final x in paylasimSureleri.entries)
              ChoiceChip(label: Text(x.value), selected: _sure == x.key, onSelected: (_) => setState(() => _sure = x.key)),
          ]),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          FilledButton(
              onPressed: _ad.text.trim().isEmpty || _menuler.isEmpty
                  ? null
                  : () => Navigator.pop(context,
                      (_ad.text.trim(), _yetki, [for (final k in paylasimMenuAdlari.keys) if (_menuler.contains(k)) k], _sure)),
              child: const Text('Oluştur')),
        ],
      );
}

/// Paylaşım linkiyle açılan uygulama (telefonda ya da web sürümünde): yalnızca paylaşımda açık menüler.
class PaylasimKabugu extends StatefulWidget {
  const PaylasimKabugu({super.key, this.guncellemeKontrolu = true});
  final bool guncellemeKontrolu;
  @override
  State<PaylasimKabugu> createState() => _PaylasimKabuguState();
}

class _PaylasimKabuguState extends State<PaylasimKabugu> with WidgetsBindingObserver {
  final d = VeriDeposu.ben;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      d.yenile();
      if (widget.guncellemeKontrolu) Guncelleme.kontrolEt(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Öne gelince yenilenir: paylaşım kapatıldıysa veri hemen silinir.
    if (state == AppLifecycleState.resumed && !d.yukleniyor) d.yenile();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: d,
        builder: (context, _) {
          if (d.paylasimKapali) {
            return Scaffold(
              appBar: AppBar(title: const Text('Tarım ve Hayvancılık')),
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const BilgiKutusu(yazi: 'Bu paylaşım kapatıldı. Paylaşılan veriler bu cihazdan silindi.'),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => d.yenile(), child: const Text('Tekrar dene')),
                  TextButton(onPressed: d.linkSil, child: const Text('Bağlantıyı kaldır')),
                ]),
              ),
            );
          }
          final v = d.veri;
          if (v == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Tarım ve Hayvancılık')),
              body: Center(
                  child: d.hata == null
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(d.hata!, textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            FilledButton(onPressed: () => d.yenile(), child: const Text('Tekrar dene')),
                          ]))),
            );
          }
          return _PaylasimAna(v: v, p: v.paylasim);
        },
      );
}

/// Paylaşılan kişinin ana ekranı: yalnızca açık menüler.
class _PaylasimAna extends StatelessWidget {
  const _PaylasimAna({required this.v, required this.p});
  final RaporVerisi v;
  final Paylasim? p;

  Widget _ekran(String m) {
    final tarla = p?.acik('tarla') ?? false;
    Widget sarili(String baslik, Widget govde) => Scaffold(appBar: AppBar(title: Text(baslik)), body: govde);
    return switch (m) {
      'gunluk' => sarili('Günlük Pano', GunlukEkran(veri: v)),
      'haftalik' => sarili('Haftalık Pano', HaftalikEkran(veri: v)),
      'ziraat' => sarili('Ziraat Faaliyetleri', TarimEkran(veri: v, sabitTur: false, tarlaGoster: tarla)),
      'hayvan' => sarili('Hayvancılık Faaliyetleri', TarimEkran(veri: v, sabitTur: true, tarlaGoster: false)),
      'esk' => EskEkran(veri: v),
      'mali' => MaliEkran(veri: v),
      'ciftlikRapor' => const CiftlikRaporEkran(),
      'urun' => UretimKarlilikEkran(veri: v),
      'gecmis' => GecmisEkran(veri: v),
      'hastalik' => HastalikEkran(veri: v),
      'sureme' => const SuremeEkran(),
      'bakim' => BakimOnarimEkran(veri: v),
      'stokSuru' => StokSuruEkran(veri: v),
      'aracMasraf' => AracMasrafEkran(veri: v),
      _ => TarlaEkran(veri: v),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = [for (final k in paylasimMenuAdlari.keys) if (p?.acik(k) ?? k == 'tarla') k];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tarım ve Hayvancılık'),
        actions: [IconButton(onPressed: () => VeriDeposu.ben.yenile(), icon: const Icon(Icons.refresh))],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 24), children: [
        BilgiKutusu(
            yazi: '${p?.etiket ?? ''} · ${p?.duzenler == true && l.contains('tarla') ? 'Tarla Haritaları\'nda düzenleme yetkisi; diğer menüler yalnızca görüntülenir' : 'yalnızca görüntüleme'}'),
        if (l.isEmpty) const Text('Bu paylaşımda görüntülenebilecek bölüm bulunmuyor.', style: TextStyle(color: Renk.soluk)),
        for (final m in l)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: Icon(_menuBilgi[m]!.$2, color: Renk.ana),
              title: Text(paylasimMenuAdlari[m]!, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(_menuBilgi[m]!.$1),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _ekran(m))),
            ),
          ),
      ]),
    );
  }
}
