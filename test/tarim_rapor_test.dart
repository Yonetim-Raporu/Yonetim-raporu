import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/pdf/rapor_pdf.dart';
import 'package:yonetim_raporu/servis/veri_servisi.dart';
import 'package:yonetim_raporu/veri/model.dart';

import 'ornek_veri.dart';

void main() {
  test('Yeni sezon dosyası kaydı ve ÖZET ekilen/ekilecek okunur', () {
    final k = TarimKaydi.oku(['2026-12-10', 'Aslım', 'Buğday ekimi', 'Dosya 2027'])!;
    expect(k.dosyaYili, 2027);
    expect(TarimKaydi.oku(['2026-12-10', 'Aslım', 'Buğday ekimi'])!.dosyaYili, isNull);
    expect(TarimKaydi.oku(['2026-12-10', 'Aslım', 'Buğday ekimi', 'Form'])!.dosyaYili, isNull);
    final p = EkimPlanSatir.oku(['2027', 'Aslım', 'BUĞDAY', 975, 530, 445])!;
    expect((p.plan, p.ekilen, p.ekilecek), (975.0, 530.0, 445.0));
    expect(EkimPlanSatir.oku(['2026', 'Aslım', 'Buğday', 100])!.ekilen, isNull);
  });

  test('Aralık tarım raporu iki sezonu birlikte oluşturur', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final j = Map<String, dynamic>.from(ornekJson);
    j['tarim'] = [...(j['tarim'] as List? ?? []), ['2026-12-10', 'Aslım', 'Buğday ekimi – 4. pivot', 'Dosya 2027']];
    j['ekimPlani'] = [...(j['ekimPlani'] as List? ?? []), ['2027', 'Aslım', 'BUĞDAY', 975, 530, 445]];
    final v = RaporVerisi.json(j);
    expect(v.tarimDonem(DateTime(2026, 12, 7), DateTime(2026, 12, 13)).any((k) => k.dosyaYili == 2027), isTrue);
    final b = await tarimRaporPdf(v, RaporTuru.haftalik, DateTime(2026, 12, 7), const RaporAyari());
    expect(String.fromCharCodes(b.sublist(0, 5)), '%PDF-');
  });
}
