/// Muhasebe doğrulaması (15.12.2026 kararı): uygulamadaki plan / operasyon rakamı, muhasebenin kesinleşmiş kaydıyla
/// (Çiftlik Raporları) aynı çiftlik (üretim yeri) ve ay için karşılaştırılır. Muhasebe rakamı esas kabul edilir.
/// Fark %5'in altındaysa "doğrulandı", %5–15 "fark var", %15 ve üstü "büyük fark"; muhasebe kaydı yoksa "kesinleşmedi".
library;

import 'ciftlik_rapor.dart';
import 'ciftlik_rapor_tam.dart';
import 'model.dart' show GunlukSatir;
import 'stok_suru.dart';
import 'suru_envanteri.dart';
import 'rasyon.dart';

const dogrulamaTolerans = 5.0;
const dogrulamaBuyukFark = 15.0;

enum DogrulamaDurumu { dogrulandi, fark, buyukFark, kesinlesmedi }

class Dogrulama {
  const Dogrulama({
    required this.olcu,
    required this.donem,
    required this.uygulama,
    required this.birim,
    this.muhasebe,
    this.kaynak = '',
    this.kalemler = const [],
    this.karsi = 'Muhasebe',
  });

  /// Esas kabul edilen kaynağın adı ("Muhasebe", "SAP").
  final String karsi;

  /// Karşılaştırılan ölçü ("Aylık yem tüketimi").
  final String olcu;
  final String donem;
  final double uygulama;
  final double? muhasebe;
  final String birim;

  /// Muhasebe dosyasının adı (hangi sürümle doğrulandığı görünsün diye).
  final String kaynak;

  /// Ayrıntı: (kalem, uygulama, muhasebe).
  final List<(String, double, double?)> kalemler;

  /// Uygulamanın muhasebeden farkı (%; artı = uygulama fazla).
  double? get oran => muhasebe == null || muhasebe == 0 ? null : (uygulama - muhasebe!) / muhasebe! * 100;

  DogrulamaDurumu get durum {
    final o = oran;
    if (o == null) return DogrulamaDurumu.kesinlesmedi;
    if (o.abs() < dogrulamaTolerans) return DogrulamaDurumu.dogrulandi;
    if (o.abs() < dogrulamaBuyukFark) return DogrulamaDurumu.fark;
    return DogrulamaDurumu.buyukFark;
  }
}

String _kaynak(CiftlikRaporTam? m) => m == null || m.dosya.isEmpty ? '' : m.dosya;

/// Rasyon planı (aylık kg) ↔ muhasebe yem tüketimi (besi-düve + duran varlık, kg).
Dogrulama rasyonDogrulama(RsAy a, CiftlikRaporTam? muh) {
  final g = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
  return Dogrulama(
    olcu: 'Aylık yem tüketimi (rasyon planı)',
    donem: '${a.ciftlik} · ${a.donem}',
    uygulama: a.aylikKg,
    muhasebe: g?.kg,
    birim: 'kg',
    kaynak: _kaynak(muh),
    kalemler: g == null || muh == null
        ? const []
        : [for (final x in hammaddeMutabakati(a, muhasebeYemi(muh, a.ciftlik, a.yil, a.ay))) (x.$1, x.$2, x.$3)],
  );
}

/// Yem tüketim dosyası (sistem tüketimi, yoksa rasyon bloğu; aylık kg) ↔ muhasebe yem tüketimi (kg).
Dogrulama? yemTuketimDogrulama(YtAy a, CiftlikRaporTam? muh) {
  final esas = a.esas;
  if (esas == null) return null;
  final g = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
  final m = muh == null ? const <String, (double, double)>{} : yemTuketimMaliyeti(a, muh).muhasebe;
  final h = esas.hammaddeler;
  final anahtarlar = {...h.keys, ...m.keys}.toList()..sort();
  return Dogrulama(
    olcu: 'Aylık yem tüketimi (${a.sistem != null ? 'sistem tüketimi' : 'rasyon'})',
    donem: '${a.ciftlik} · ${a.donem}',
    uygulama: esas.aylikKg,
    muhasebe: g?.kg,
    birim: 'kg',
    kaynak: _kaynak(muh),
    kalemler: g == null ? const [] : [for (final k in anahtarlar) (h[k]?.$1 ?? k, h[k]?.$2 ?? 0, m[k]?.$1)],
  );
}

const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// Günlük raporlardaki aylık satılan süt (Fethiye = Şekersüt, Erentepe = Pan-Gev) ↔ muhasebe süt satış miktarı (kg).
/// Ayın günlük kaydı eksikse (en çok bir gün eksik kabul edilir) muhasebeyle karşılaştırılmaz.
List<Dogrulama> sutDogrulama(List<GunlukSatir> gunluk, CiftlikRaporu? r, int yil, int ay) {
  final gunSayisi = DateTime(yil, ay + 1, 0).day;
  final gunler = [for (final x in gunluk) if (x.tarih.year == yil && x.tarih.month == ay) x];
  final tam = gunler.length >= gunSayisi - 1;
  Dogrulama d(String ciftlik, String urun, double Function(GunlukSatir) satilan) {
    final b = r?.birimAylar(urun).where((x) => x.yil == yil && x.ayNo == ay && x.satisMiktar > 0).firstOrNull;
    return Dogrulama(
      olcu: 'Satılan süt (günlük raporlar)',
      donem: '$ciftlik · ${_aylar[ay - 1]} $yil${tam ? '' : ' (${gunler.length}/$gunSayisi gün kayıtlı)'}',
      uygulama: gunler.fold(0.0, (t, x) => t + satilan(x)),
      muhasebe: tam ? b?.satisMiktar : null,
      birim: 'kg',
      kaynak: r?.kaynak ?? '',
    );
  }

  return [
    d('Şekersüt', kSekersut, (x) => x.fethiye.satilan),
    d('Pan-Gev', kPangev, (x) => x.erentepe.satilan),
  ];
}

/// Ürün teslimatı (bedele esas net kg) ↔ muhasebe tarım ürünü satışı (kg), hasat yılı bazında.
Dogrulama tarimDogrulama({required String urun, required int yil, required double teslimKg, required double? muhasebeKg, String kaynak = ''}) =>
    Dogrulama(
      olcu: 'Teslim edilen ürün (net)',
      donem: '$urun · $yil hasadı',
      uygulama: teslimKg,
      muhasebe: muhasebeKg == null || muhasebeKg <= 0 ? null : muhasebeKg,
      birim: 'kg',
      kaynak: kaynak,
    );

/// Sürü Hareketleri (aylık "TÜM SÜRÜ") ↔ SAP envanter dökümü (aynı ay, en son tarihli döküm). SAP kaydı esas alınır.
/// Sürü Hareketleri ayın ortalamasını, SAP dökümü döküm günündeki mevcudu gösterir; küçük farklar bundan doğabilir.
Dogrulama? suruDogrulama(SuruHareketleri s, SuruEnvanteri? sap, String ciftlik, int yil) {
  final ay = s.sonAy(ciftlik, yil);
  if (ay == 0) return null;
  final sapAylar = sap == null ? <SuruDokumu>[] : [for (final d in sap.ciftlik(ciftlik)) if (d.tarih != null && d.tarih!.year == yil && d.tarih!.month <= ay) d];
  // En son ortak ay: SAP dökümü olan, Sürü Hareketleri'nde değeri bulunan ay.
  for (final d in sapAylar) {
    final u = s.deger(ciftlik, yil, d.tarih!.month, 'TÜM SÜRÜ');
    if (u == null || u <= 0) continue;
    return Dogrulama(
      olcu: 'Toplam hayvan (Sürü Hareketleri)',
      donem: '$ciftlik · ${_aylar[d.tarih!.month - 1]} $yil (SAP ${d.tarih!.day}.${d.tarih!.month})',
      uygulama: u,
      muhasebe: d.toplam.toDouble(),
      birim: 'baş',
      kaynak: d.ad,
      karsi: 'SAP',
    );
  }
  final u = s.deger(ciftlik, yil, ay, 'TÜM SÜRÜ') ?? 0;
  return Dogrulama(olcu: 'Toplam hayvan (Sürü Hareketleri)', donem: '$ciftlik · ${_aylar[ay - 1]} $yil', uygulama: u, birim: 'baş', karsi: 'SAP');
}
