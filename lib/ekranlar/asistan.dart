import 'package:flutter/material.dart';

import '../bicim.dart';
import 'bilesenler.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/model.dart';
import 'arac_masraf.dart';
import 'bakim_onarim.dart';
import 'ciftlik_rapor.dart';
import 'esk.dart';
import 'gecmis.dart';
import 'genel_soru.dart';
import 'veri_kalitesi.dart';
import 'yonetim_ozeti.dart';
import 'bildirimler.dart';
import 'birlesik_panel.dart';
import '../servis/birlesik_panel_servisi.dart';
import '../servis/bildirim_servisi.dart';
import 'stok_suru.dart';
import 'hastalik.dart';
import 'kritik.dart';
import 'gelisim.dart';
import 'gunce.dart';
import 'kaynak_merkezi.dart';
import 'kilit.dart';
import 'koordinasyon.dart';
import 'mali.dart';
import 'ortak_kaynaklar.dart';
import 'paylasim.dart';
import 'piyasa_hava.dart';
import 'sistem.dart';
import 'rasyon.dart';
import 'sureme.dart';
import 'suru_envanteri.dart';
import 'tarla.dart';
import 'toplanti.dart';
import 'uretim_karlilik.dart';
import 'veteriner.dart';

/// Asistan sekmesi: bütün bölümlere açılan ana menü. Bölümler gruplara ayrılmış renkli kartlarda,
/// telefon ana ekranı gibi sıralı ikonlar hâlinde durur.
class AsistanEkran extends StatelessWidget {
  const AsistanEkran({super.key, required this.veri});

  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    final sahip = VeriDeposu.ben.paylasim == null;
    void ac(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    final eskiKaynak = veri.kaynakTarihleri.where((k) => k.eski).length;
    final maliUyari = veri.mali.kontrol.where((k) => k.bolum == 'Tutarsızlık' || k.bolum == 'Uyarı').length;
    if (sahip) BirlesikPanelServisi.arkaPlanKontrol();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        GrupKarti(baslik: 'Yönetim', ikon: Icons.work_outline, palet: GrupPaleti.yesil, ogeler: [
          if (sahip)
            MenuIkonu('Birleşik Panel', Icons.dashboard_outlined, const Color(0xFF0C447C), () => ac(BirlesikPanelEkran(veri: veri)),
                rozet: () => PanelDegisiklikServisi.ben.gorulmemis > 0 ? '${PanelDegisiklikServisi.ben.gorulmemis}' : null),
          MenuIkonu('Yönetim Özeti', Icons.bar_chart_rounded, const Color(0xFF0F6E56), () => ac(YonetimOzetiEkran(veri: veri))),
          if (sahip) MenuIkonu('Kritik Göstergeler', Icons.track_changes, const Color(0xFFA32D2D), () => ac(KritikEkran(veri: veri))),
          if (sahip)
            MenuIkonu('Yönetici Gelişimi', Icons.explore_outlined, const Color(0xFF534AB7),
                () => ac(KilitKapisi(baslik: 'Yönetici Gelişimi', child: GelisimEkran(veri: veri)))),
          if (sahip)
            MenuIkonu('Bildirimler', Icons.notifications_none, const Color(0xFF185FA5), () => ac(BildirimlerEkran(veri: veri)),
                rozet: () => BildirimServisi.ben.okunmamis > 0 ? '${BildirimServisi.ben.okunmamis}' : null),
          if (sahip)
            MenuIkonu('Veri Denetimi', Icons.hub_outlined, const Color(0xFF2C7469), () => ac(_VeriDenetimi(veri: veri)),
                rozet: () => eskiKaynak > 0 ? '$eskiKaynak' : null),
          MenuIkonu('Soru Sor', Icons.question_answer_outlined, const Color(0xFF3C4C6E), () => ac(GenelSoruEkran(veri: veri))),
          if (sahip) MenuIkonu('Paylaşım', Icons.share_outlined, const Color(0xFF2C7469), () => ac(const PaylasimEkrani())),
          if (sahip) MenuIkonu('Sistem Yönetimi', Icons.tune_outlined, const Color(0xFF185FA5), () => ac(const _SistemYonetimi())),
        ]),
        GrupKarti(baslik: 'Mali', ikon: Icons.account_balance_outlined, palet: GrupPaleti.amber, ogeler: [
          MenuIkonu('Mali Raporlar', Icons.account_balance_wallet_outlined, const Color(0xFF854F0B), () => ac(MaliEkran(veri: veri)),
              rozet: () => maliUyari > 0 ? '$maliUyari' : null),
          MenuIkonu('Satışlar', Icons.sell_outlined, const Color(0xFF854F0B), () => ac(const SatislarEkran())),
          if (sahip) MenuIkonu('Bütçe ve Hedef', Icons.flag_outlined, const Color(0xFF854F0B), () => ac(const ButceEkran())),
          MenuIkonu('Girdi Fiyatları', Icons.local_gas_station_outlined, const Color(0xFF854F0B), () => ac(const GirdiFiyatlariEkran())),
        ]),
        GrupKarti(baslik: 'Ziraat', ikon: Icons.grass_outlined, palet: GrupPaleti.cimen, ogeler: [
          MenuIkonu('Ürün Takibi', Icons.insights_outlined, const Color(0xFF3B6D11), () => ac(UretimKarlilikEkran(veri: veri))),
          MenuIkonu('Tarla Haritası', Icons.map_outlined, const Color(0xFF0F6E56), () => ac(TarlaEkran(veri: veri))),
          MenuIkonu('Ürün Piyasası', Icons.trending_up, const Color(0xFF3B6D11), () => ac(const UrunPiyasasiEkran())),
        ]),
        GrupKarti(baslik: 'Hayvancılık', ikon: Icons.pets_outlined, palet: GrupPaleti.mavi, ogeler: [
          MenuIkonu('Çiftlik Sonuçları', Icons.query_stats_outlined, const Color(0xFF185FA5), () => ac(const CiftlikRaporEkran())),
          MenuIkonu('Sürü Envanteri', Icons.fact_check_outlined, const Color(0xFF0F6E56), () => ac(_SuruEnvanteriGrubu(veri: veri))),
          MenuIkonu('Sürü Sağlığı', Icons.health_and_safety_outlined, const Color(0xFF7A2E8C), () => ac(_SuruSagligi(veri: veri)),
              rozet: () {
                final n = veri.vetBildirimleri.where((b) => b.yeni).length;
                return veri.vetPanelAcik && n > 0 ? '$n' : null;
              }),
          MenuIkonu('Yem ve Rasyon', Icons.grass_outlined, const Color(0xFF3B6D11), () => ac(_YemRasyon(veri: veri))),
          MenuIkonu('Besi ve Kesim', Icons.scale_outlined, const Color(0xFF993C1D), () => ac(const BesiKesimEkran())),
          MenuIkonu('ESK', Icons.agriculture_outlined, const Color(0xFF993556), () => ac(EskEkran(veri: veri))),
          MenuIkonu('Hayvancılık Piyasası', Icons.price_change_outlined, const Color(0xFF185FA5), () => ac(const HayvancilikPiyasasiEkran())),
        ]),
        GrupKarti(baslik: 'Ortak', ikon: Icons.handyman_outlined, palet: GrupPaleti.gri, ogeler: [
          MenuIkonu('Makine ve Bakım', Icons.agriculture, const Color(0xFF5F5E5A), () => ac(_MakineBakim(veri: veri))),
          MenuIkonu('Toprak ve Su Analizleri', Icons.science_outlined, const Color(0xFF0C447C), () => ac(const AnalizlerEkran()),
              rozet: () => suAnalizUyarilari().isEmpty ? null : '${suAnalizUyarilari().length}'),
          MenuIkonu('Hava Durumu', Icons.cloud_outlined, const Color(0xFF185FA5), () => ac(const HavaDurumuEkran()),
              rozet: () => havaRiskSayisi() > 0 ? '${havaRiskSayisi()}' : null),
          MenuIkonu('Mevzuat ve Duyurular', Icons.campaign_outlined, const Color(0xFF5F5E5A), () => ac(const DuyurularEkran())),
        ]),
        GrupKarti(baslik: 'Arşiv ve notlar', ikon: Icons.folder_open_outlined, palet: GrupPaleti.mor, ogeler: [
          MenuIkonu('Geçmiş Yıllar', Icons.history_edu_outlined, const Color(0xFF2C7469), () => ac(GecmisEkran(veri: veri))),
          MenuIkonu('Toplantı Notları', Icons.groups_outlined, const Color(0xFF534AB7), () => ac(const ToplantiEkran())),
          MenuIkonu('Günlük', Icons.menu_book_outlined, const Color(0xFF854F0B),
              () => ac(const KilitKapisi(baslik: 'Günlük', child: GunceEkran()))),
        ]),
      ],
    );
  }
}

/// Yıllar (açılış) ekranının en üstünde: kaynak tablolardaki yeni günleri rapora çeker
/// (Eşitle), ardından rapor ve özel bölümleri (danışmanlık, toplantı…)
/// yeniden okur. Son güncelleme saatini gösterir.
class AnlikGuncelle extends StatefulWidget {
  const AnlikGuncelle({super.key});

  @override
  State<AnlikGuncelle> createState() => _AnlikGuncelleState();
}

class _AnlikGuncelleState extends State<AnlikGuncelle> {
  bool _calisiyor = false;

  Future<void> _guncelle() async {
    final d = VeriDeposu.ben;
    setState(() => _calisiyor = true);
    String mesaj;
    try {
      mesaj = await d.esitle();
      try {
        await d.ozelGetir();
      } catch (_) {/* özel bölümler okunamazsa rapor yine güncel */}
    } catch (e) {
      // Eşitleme yapılamazsa en azından tablodaki son hali al.
      await d.yenile(canli: true);
      mesaj = d.hata ?? 'Tablodaki son veri alındı (eşitleme yapılamadı: $e).';
    }
    if (!mounted) return;
    setState(() => _calisiyor = false);
    bildir(context, mesaj);
  }

  @override
  Widget build(BuildContext context) {
    final d = VeriDeposu.ben;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final mesgul = _calisiyor || d.yukleniyor || d.esitleniyor;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: mesgul ? null : _guncelle,
          child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(
            color: Renk.anaAcik,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(children: [
            const Icon(Icons.cloud_sync_outlined, color: Renk.anaKoyu),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Anlık güncelleme',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
                Text(
                    mesgul
                        ? 'Yeni veriler çekiliyor…'
                        : d.hata != null
                            ? 'Güncellenemedi: ${d.hata} · tekrar denemek için dokun'
                            : d.veriSaati == null
                                ? 'Henüz güncellenmedi'
                                : 'Veri: ${zamanBicim(d.veriSaati!)} · yenilemek için dokun',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: !mesgul && d.hata != null ? Renk.kirmizi : Renk.soluk)),
              ]),
            ),
            mesgul
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  )
                : IconButton.filled(
                    tooltip: 'Şimdi güncelle',
                    onPressed: _guncelle,
                    icon: const Icon(Icons.sync),
                  ),
          ]),
        ),
        );
      },
    );
  }
}










/// Hayvancılık alt menüsü: başlık ve menü simgeleri (16.12.2026 menü birleştirmesi).
class _AltMenu extends StatelessWidget {
  const _AltMenu({required this.baslik, required this.ikon, required this.aciklama, required this.ogeler});
  final String baslik, aciklama;
  final IconData ikon;
  final List<MenuIkonu> ogeler;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(baslik)),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          GrupKarti(baslik: baslik, ikon: ikon, palet: GrupPaleti.mavi, ogeler: ogeler),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Text(aciklama, style: const TextStyle(fontSize: 12, color: Renk.soluk, height: 1.4)),
          ),
        ]),
      );
}

void _git(BuildContext context, Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

/// Veri Denetimi: bölümler arası çapraz analiz ve mutabakat (Koordinasyon Merkezi) ile kaynak güncelliği (Veri Kalitesi).
class _VeriDenetimi extends StatelessWidget {
  const _VeriDenetimi({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    final eski = veri.kaynakTarihleri.where((k) => k.eski).length;
    return _AltMenu(
      baslik: 'Veri Denetimi',
      ikon: Icons.hub_outlined,
      aciklama: 'Koordinasyon Merkezi göstergeleri resmi kaynaklarla karşılaştırır; Veri Kalitesi kaynak dosyaların güncelliğini, '
          'eksik ayları ve açık konuları gösterir. Bölümler arası çelişkiler her iki ekranda aynı listedir.',
      ogeler: [
        MenuIkonu('Koordinasyon Merkezi', Icons.hub_outlined, const Color(0xFF2C7469), () => _git(context, const KoordinasyonEkran())),
        MenuIkonu('Veri Kalitesi', Icons.fact_check_outlined, const Color(0xFFA8622B), () => _git(context, VeriKalitesiEkran(veri: veri)),
            rozet: () => eski > 0 ? '$eski' : null),
      ],
    );
  }
}

/// Sistem Yönetimi: Drive kaynakları ve sunucu işleri (yalnızca uygulama sahibine özel).
class _SistemYonetimi extends StatelessWidget {
  const _SistemYonetimi();

  @override
  Widget build(BuildContext context) => _AltMenu(
        baslik: 'Sistem Yönetimi',
        ikon: Icons.tune_outlined,
        aciklama: 'Kaynak dosyaların uygulamadaki durumu, sabit kaynak bağlantıları ve sunucudaki zamanlanmış işler.',
        ogeler: [
          MenuIkonu('Kaynak Merkezi', Icons.folder_special_outlined, const Color(0xFF0C447C), () => _git(context, const KaynakMerkeziEkran())),
          MenuIkonu('Kaynak Ayarları', Icons.tune_outlined, const Color(0xFF5F5E5A), () => _git(context, const KaynakAyarlariEkran())),
          MenuIkonu('Zamanlanmış İşler', Icons.schedule_outlined, const Color(0xFF185FA5), () => _git(context, const ZamanliIslerEkran())),
        ],
      );
}

/// Sürü Envanteri: resmi hayvan varlığı (SAP) ve kontrol kaynakları.
class _SuruEnvanteriGrubu extends StatelessWidget {
  const _SuruEnvanteriGrubu({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) => _AltMenu(
        baslik: 'Sürü Envanteri',
        ikon: Icons.fact_check_outlined,
        aciklama: 'Hayvan varlığı, ölüm ve zorunlu kesimin resmi kaynağı SAP sürü envanteridir. '
            'Sürü hareketleri ile süt ve sürü kontrol dosyaları kontrol değeridir.',
        ogeler: [
          MenuIkonu('SAP Sürü Envanteri', Icons.fact_check_outlined, const Color(0xFF0F6E56), () => _git(context, const SuruEnvanteriEkran())),
          MenuIkonu('Sürü Hareketleri', Icons.swap_vert, const Color(0xFF5F5E5A),
              () => _git(context, StokSuruEkran(veri: veri, bolum: StokSuruBolum.suru))),
          MenuIkonu('Süt ve Sürü Kontrol', Icons.water_drop_outlined, const Color(0xFF185FA5), () => _git(context, const SutSuruKontrolEkran())),
        ],
      );
}

/// Sürü Sağlığı: beslenme ile sağlık, üreme kayıtları, hastalık dağılımı ve veteriner paneli.
class _SuruSagligi extends StatelessWidget {
  const _SuruSagligi({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) => _AltMenu(
        baslik: 'Sürü Sağlığı',
        ikon: Icons.health_and_safety_outlined,
        aciklama: 'Hastalık vakalarının resmi kaynağı hastalık arşividir; diğer bölümlerdeki sayılar kontrol değeridir.',
        ogeler: [
          MenuIkonu('Sağlık ve Beslenme', Icons.health_and_safety_outlined, const Color(0xFF7A2E8C), () => _git(context, const SaglikBeslenmeEkran())),
          MenuIkonu('Üreme ve Uygulamalar', Icons.monitor_heart_outlined, const Color(0xFF3B6D11), () => _git(context, const SuremeEkran())),
          MenuIkonu('Hastalık Dağılımı', Icons.coronavirus_outlined, const Color(0xFFA32D2D), () => _git(context, HastalikEkran(veri: veri))),
          MenuIkonu('Veteriner Kontrol Paneli', Icons.medical_services_outlined, const Color(0xFF185FA5),
              () => _git(context, VeterinerEkran(veri: veri)),
              rozet: () {
                final n = veri.vetBildirimleri.where((b) => b.yeni).length;
                return veri.vetPanelAcik && n > 0 ? '$n' : null;
              }),
        ],
      );
}

/// Yem ve Rasyon: rasyon ve yem tüketimi, kaba yem dengesi ve kaba yem stok sayımı.
class _YemRasyon extends StatelessWidget {
  const _YemRasyon({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) => _AltMenu(
        baslik: 'Yem ve Rasyon',
        ikon: Icons.grass_outlined,
        aciklama: 'Yem giderinin resmi kaynağı muhasebe, yem miktarının resmi kaynağı YEM TÜKETİMİ dosyalarıdır.',
        ogeler: [
          MenuIkonu('Rasyon ve Yem Tüketimi', Icons.grass_outlined, const Color(0xFF3B6D11), () => _git(context, const RasyonEkran())),
          MenuIkonu('Kaba Yem Dengesi', Icons.agriculture_outlined, const Color(0xFF3B6D11), () => _git(context, const KabaYemEkran())),
          MenuIkonu('Stok Sayımı', Icons.inventory_2_outlined, const Color(0xFF5F5E5A),
              () => _git(context, StokSuruEkran(veri: veri, bolum: StokSuruBolum.stok))),
        ],
      );
}

/// Makine ve Bakım: Bakım Onarım ve Araç Masrafları.
class _MakineBakim extends StatelessWidget {
  const _MakineBakim({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Makine ve Bakım')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GrupKarti(baslik: 'Makine ve Bakım', ikon: Icons.handyman_outlined, palet: GrupPaleti.gri, ogeler: [
          MenuIkonu('Bakım Onarım', Icons.build_outlined, const Color(0xFFA8622B),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BakimOnarimEkran(veri: veri))),
              rozet: () => veri.bakimOnarim.onayBekleyen.isEmpty ? null : '${veri.bakimOnarim.onayBekleyen.length}'),
          MenuIkonu('Makine Parkı ve Yakıt', Icons.local_gas_station_outlined, const Color(0xFF5F5E5A),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MakineParkiEkran()))),
          MenuIkonu('Araç Masrafları', Icons.local_gas_station_outlined, const Color(0xFF5F5E5A),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AracMasrafEkran(veri: veri)))),
        ]),
      ]),
    );
  }
}


