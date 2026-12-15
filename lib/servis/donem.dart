import 'package:flutter/foundation.dart';

/// Çalışma yılı: uygulama açılışında seçilir; bütün ekranlar bu yıla göre çalışır.
/// Tarım sezonu, yılın hasadını kapsayan sezondur (2026 → 2025-2026 sezonu).
abstract final class Donem {
  static final secili = ValueNotifier<int?>(null);

  /// Seçili yıl (seçim yapılmadıysa içinde bulunulan yıl).
  static int get yil => secili.value ?? DateTime.now().year;

  /// Seçili yılın tarım sezonu ("2025-2026").
  static String get sezon => '${yil - 1}-$yil';

  /// Uygulamada seçilebilen yıllar: 2026'dan gelecek yıla kadar. 2025 verisi eksik ve parçalı olduğundan çalışma yılı
  /// değildir (07.12.2026 kararı); maliyet ve mali verisi gösterilmez.
  static List<int> get yillar => [for (var y = 2026; y <= DateTime.now().year + 1; y++) y];

  /// Arşiv yılları (15.12.2026 kararı): çalışma yılı değildir; "<yıl> – Tarım ve Hayvancılık Arşivi" tablosundan salt okunur
  /// gösterilir (günlük kayıt ve güncelleme yapılmaz).
  static const arsivYillari = [2025];

  /// Yıllar ekranında seçilebilen yıllar: arşiv yılları ve çalışma yılları.
  static List<int> get secilebilirYillar => [...arsivYillari, ...yillar];

  /// Seçili yıl bir arşiv yılı mı.
  static bool get arsivYili => arsivYillari.contains(secili.value);

  /// Yıllar ekranındaki teknik karşılaştırmada (doğum, ölüm, kesim, hastalık, tarla ekimi) kullanılan yıllar: 2025 dahil.
  static List<int> get karsilastirmaYillari => [2025, ...yillar];
}
