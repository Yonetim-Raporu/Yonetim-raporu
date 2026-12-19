import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/servis/veri_servisi.dart';

void main() {
  test('Taşınma cevabı yeni adresi verir; başka cevaplar ve geçersiz adres yok sayılır', () {
    const yeni = 'https://script.google.com/macros/s/YENI/exec';
    expect(tasinmaAdresi('{"ok":false,"tasindi":"$yeni"}')?.path, '/macros/s/YENI/exec');
    expect(tasinmaAdresi('{"ok":true,"veri":[]}'), isNull);
    expect(tasinmaAdresi('{"ok":false,"tasindi":"https://ornek.com/exec"}'), isNull);
    final eski = Uri.parse('https://script.google.com/macros/s/ESKI/exec?anahtar=abc&bolum=ozel');
    expect(eski.replace(path: tasinmaAdresi('{"tasindi":"$yeni"}')!.path).toString(),
        'https://script.google.com/macros/s/YENI/exec?anahtar=abc&bolum=ozel');
  });
}
