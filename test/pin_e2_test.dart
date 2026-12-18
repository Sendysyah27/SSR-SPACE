import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Layar PIN E2 Neon Ring (2.88.22+342): keputusan Sendy 18 Des 2026 —
// mockup FigCraft E2 dark+light cermin, monokrom murni nol hijau,
// ikon gembok clay generate image AI. Pindai sumber (pola
// header_monokrom_test): LockScreen butuh SessionService dkk.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('aset gembok clay ada dan terdaftar di layar PIN', () {
    final f = File('assets/illustrations/clay_lock.png');
    expect(f.existsSync(), isTrue);
    expect(f.lengthSync(), greaterThan(5000));
    final lock = read('lib/screens/auth/lock_screen.dart');
    expect(lock.contains('assets/illustrations/clay_lock.png'), isTrue);
    // Offset koreksi center visual ikon (bayangan clay asimetris).
    expect(lock.contains('Offset(-6, 1.5)'), isTrue);
  });

  test('E2: eyebrow KEAMANAN, kapsul pill, ring ganda', () {
    final lock = read('lib/screens/auth/lock_screen.dart');
    expect(lock.contains("tr('lk_eyebrow')"), isTrue);
    final strings = read('lib/utils/strings.dart');
    expect(strings.contains("'KEAMANAN'"), isTrue);
    // Kapsul pill PIN 208x16 radius penuh isian per digit.
    expect(lock.contains('width: 208'), isTrue);
    expect(lock.contains('208 * filled / 6'), isTrue);
    // Ring luar 176 + ring dalam 144 + tile 112.
    expect(lock.contains('width: 176'), isTrue);
    expect(lock.contains('width: 144'), isTrue);
    expect(lock.contains('width: 112'), isTrue);
    // Keypad radius 24.
    expect(lock.contains('BorderRadius.circular(24)'), isTrue);
  });

  test('monokrom: tidak ada hijau/primary di layar PIN', () {
    final lock = read('lib/screens/auth/lock_screen.dart');
    expect(lock.contains('scheme.primary'), isFalse);
    expect(lock.contains('DribTokens'), isFalse);
    // Hijau emerald/mint lama tidak boleh balik (hex hijau apa pun
    // dengan kanal G dominan khas brand).
    for (final green in ['0xFF10B981', '0xFF059669', '0xFF34D399', 'Colors.green', 'Colors.teal']) {
      expect(lock.contains(green), isFalse, reason: green);
    }
    expect(lock.contains('Colors.black'), isTrue);
    expect(lock.contains('Colors.white'), isTrue);
  });

  test('perilaku PIN + biometrik tetap utuh', () {
    final lock = read('lib/screens/auth/lock_screen.dart');
    expect(lock.contains('widget.session.verifyPin(pinC.text)'), isTrue);
    expect(lock.contains('widget.session.isLockedOut'), isTrue);
    expect(lock.contains('_startTicker()'), isTrue);
    expect(lock.contains('BiometricAuth.unlock'), isTrue);
    expect(lock.contains('_bioManual'), isTrue);
    expect(lock.contains('pinKeyInput(pinC.text, key, maxLen: 6)'), isTrue);
    expect(lock.contains('numpadBackspace(pinC.text)'), isTrue);
    expect(lock.contains('widget.session.markUnlocked()'), isTrue);
  });
}
