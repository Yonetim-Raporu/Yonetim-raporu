import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:workmanager/workmanager.dart';

import 'veri_servisi.dart';

/// Uygulama kapalıyken (yalnızca Android) yaklaşık saatte bir sunucunun hazırladığı veriyi
/// telefondaki önbelleğe alır; uygulama açıldığında veri beklemeden güncel görünür.
/// Zamanlamayı Android belirler (pil tasarrufu ve bağlantı durumuna göre ertelenebilir).
/// KVKK: yeni veri toplanmaz; yalnızca uygulamanın zaten tuttuğu önbellek yenilenir.
const _gorev = 'hazir-veri-yenile';

@pragma('vm:entry-point')
void arkaPlanGirisi() {
  Workmanager().executeTask((_, __) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await initializeDateFormatting('tr_TR');
      final d = VeriDeposu.ben;
      await d.baslat();
      if (d.link == null || d.paylasimLinki) return true;
      await d.yenile();
    } catch (_) {/* bir sonraki çalışmada yeniden denenir */}
    return true;
  });
}

Future<void> arkaPlanKur() async {
  try {
    await Workmanager().initialize(arkaPlanGirisi);
    await Workmanager().registerPeriodicTask(_gorev, _gorev,
        frequency: const Duration(hours: 1), constraints: Constraints(networkType: NetworkType.connected));
  } catch (_) {/* arka plan görevi kurulamazsa uygulama açılışta yeniler */}
}
