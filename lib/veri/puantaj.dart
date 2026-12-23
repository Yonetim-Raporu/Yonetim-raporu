// Puantajım: sahibin Drive'daki puantaj dosyasının bir günü (sunucuda Kisisel.gs).

const puantajDurumlari = ['Çalıştı', 'H.T', 'İzin', 'Rapor', 'Resmî tatil', 'Nöbet'];
const puantajIzinTurleri = [
  'Yıllık izin (0100)',
  'Saatlik izin (0110)',
  'Saatlik hamilelik izni (0222)',
  'Nöbetçi amirlik izni (0260)',
  'Ücretsiz saatlik izin (0290)',
];
const puantajEbaDurumlari = ['Açıldı', 'Bekliyor', 'İK düzeltecek'];

/// 08:00–19:00 arası 15 dakikalık saatler (dosyadaki liste ile aynı).
final List<String> puantajSaatleri = [
  for (var dk = 8 * 60; dk <= 19 * 60; dk += 15)
    '${(dk ~/ 60).toString().padLeft(2, '0')}:${(dk % 60).toString().padLeft(2, '0')}',
];

/// "a, b" biçimindeki çoklu seçimi listeye ayırır.
List<String> coklu(String s) => s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

/// Bir gündeki tek izin: tür ve saat aralığı.
class IzinParcasi {
  const IzinParcasi(this.tur, this.bas, this.bit);
  final String tur, bas, bit;
}

class PuantajGunu {
  const PuantajGunu({
    required this.satir,
    required this.tarih,
    this.durum = '',
    this.giris = '',
    this.cikis = '',
    this.tur = '',
    this.bas = '',
    this.bit = '',
    this.izinSure = '',
    this.calisilan = '',
    this.eba = '',
    this.aciklama = '',
    this.not = '',
  });
  final int satir;
  final DateTime tarih;
  final String durum, giris, cikis, tur, bas, bit, izinSure, calisilan, eba, aciklama, not;

  static PuantajGunu? json(Object? j) {
    if (j is! Map) return null;
    final t = DateTime.tryParse('${j['tarih']}');
    final s = j['satir'];
    if (t == null || s is! num) return null;
    String a(String k) => (j[k] ?? '').toString();
    return PuantajGunu(
      satir: s.toInt(),
      tarih: t,
      durum: a('durum'),
      giris: a('giris'),
      cikis: a('cikis'),
      tur: a('tur'),
      bas: a('bas'),
      bit: a('bit'),
      izinSure: a('izinSure'),
      calisilan: a('calisilan'),
      eba: a('eba'),
      aciklama: a('aciklama'),
      not: a('not'),
    );
  }

  /// Türler sırasıyla saatlerle eşleştirilir (dosyadaki kural).
  List<IzinParcasi> get izinler {
    final t = coklu(tur), b = coklu(bas), e = coklu(bit);
    return [for (var i = 0; i < t.length; i++) IzinParcasi(t[i], i < b.length ? b[i] : '', i < e.length ? e[i] : '')];
  }

  bool get izinVar => durum == 'İzin' || tur.isNotEmpty;

  /// EBA'da henüz açılmamış (dosyada kırmızı görünen) izin.
  bool get ebaBekliyor => izinVar && eba != 'Açıldı';
}

/// Kaydedilecek alanlar: izinler sırayla birleştirilir; izin yoksa saatler boş gider.
Map<String, String> puantajAlanlari(PuantajGunu g,
    {required String durum, required List<IzinParcasi> izinler, required String eba, required String not}) {
  final l = izinler.where((i) => i.tur.isNotEmpty).toList();
  return {
    'satir': '${g.satir}',
    'tarih': '${g.tarih.year}-${g.tarih.month.toString().padLeft(2, '0')}-${g.tarih.day.toString().padLeft(2, '0')}',
    'durum': l.isNotEmpty && durum.isEmpty ? 'Çalıştı' : durum,
    'izinTuru': l.map((i) => i.tur).join(', '),
    'bas': l.isEmpty ? '' : l.map((i) => i.bas).join(', '),
    'bit': l.isEmpty ? '' : l.map((i) => i.bit).join(', '),
    'eba': l.isEmpty && durum != 'İzin' ? '' : eba,
    'not': not,
  };
}
