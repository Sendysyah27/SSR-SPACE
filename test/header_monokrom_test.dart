import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Header Beranda monokrom N2/O2 + ikon clay (2.88.21+341):
// keputusan Sendy 18 Des 2026 — dark tanpa aksen hijau, light
// pure hitam putih, ikon clay generate image AI. Pindai sumber
// (pola mang_ai_bersih_test): BerandaScreen butuh Supabase dkk.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('aset ikon clay ada dan terdaftar di header', () {
    for (final a in [
      'assets/illustrations/clay_chat.png',
      'assets/illustrations/clay_theme.png',
      'assets/illustrations/clay_eye.png',
    ]) {
      final f = File(a);
      expect(f.existsSync(), isTrue, reason: a);
      expect(f.lengthSync(), greaterThan(5000), reason: a);
    }
    final beranda = read('lib/screens/beranda/beranda_screen.dart');
    expect(beranda.contains('clay_chat.png'), isTrue);
    expect(beranda.contains('clay_theme.png'), isTrue);
    final mask = read('lib/widgets/mask_toggle.dart');
    expect(mask.contains('clay_eye.png'), isTrue);
    expect(mask.contains('setMaskAmounts'), isTrue);
  });

  test('header monokrom: avatar + kartu + segmented tanpa hijau', () {
    final beranda = read('lib/screens/beranda/beranda_screen.dart');
    // Avatar lama primaryContainer (emerald) sudah pergi.
    expect(beranda.contains('scheme.primaryContainer'), isFalse);
    // Kartu sapaan N2/O2 + eyebrow + pill workspace di dalam kartu.
    expect(beranda.contains("tr('nav_beranda').toUpperCase()"), isTrue);
    expect(beranda.contains('BorderRadius.circular(24)'), isTrue);
    // Segmented monokrom: pil putih/hitam eksplisit.
    expect(
      beranda.contains('final thumb = dark ? Colors.white : Colors.black'),
      isTrue,
    );
    expect(beranda.contains('thumbColor: thumb'), isTrue);
    // Judul besar lama diganti eyebrow kartu.
    expect(beranda.contains('SsrLargeTitleBar'), isFalse);
  });

  test('aksi header + periode tetap utuh', () {
    final beranda = read('lib/screens/beranda/beranda_screen.dart');
    expect(beranda.contains('widget.onMangAi'), isTrue);
    expect(beranda.contains('_openSettings'), isTrue);
    expect(beranda.contains('widget.onProfil'), isTrue);
    expect(beranda.contains('const MaskToggle()'), isTrue);
    expect(
      beranda.contains('_PeriodPills(onCalendarTap: _pickCustomRange)'),
      isTrue,
    );
    expect(beranda.contains("setHomePeriod(v)"), isTrue);
  });
}
