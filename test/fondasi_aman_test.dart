import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/fondasi_aman.dart';

void main() {
  group('resolveAiRoute (tanpa kunci bawaan)', () {
    test('default tanpa kunci sendiri -> server', () {
      expect(
        resolveAiRoute(storedProvider: 'nine', hasOwnNineKey: false),
        'server',
      );
      expect(
        resolveAiRoute(storedProvider: '', hasOwnNineKey: false),
        'server',
      );
    });
    test('nine hanya dengan kunci sendiri', () {
      expect(
        resolveAiRoute(storedProvider: 'nine', hasOwnNineKey: true),
        'nine',
      );
    });
    test('zen tetap pilihan pengguna', () {
      expect(
        resolveAiRoute(storedProvider: 'zen', hasOwnNineKey: false),
        'zen',
      );
    });
  });

  group('min-version', () {
    test('parse kode build', () {
      expect(parseVersionCode('2.88.6+326'), 326);
      expect(parseVersionCode('2.88.6'), isNull);
    });
    test('di bawah minimum diblokir, sama/di atas lolos', () {
      expect(minVersionBlocked(currentCode: 325, minCode: 326), isTrue);
      expect(minVersionBlocked(currentCode: 326, minCode: 326), isFalse);
      expect(minVersionBlocked(currentCode: 330, minCode: 326), isFalse);
    });
    test('offline/tak dikenal fail-open', () {
      expect(minVersionBlocked(currentCode: 325, minCode: null), isFalse);
      expect(minVersionBlocked(currentCode: null, minCode: 326), isFalse);
    });
  });

  group('konfirmasi hapus akun', () {
    test('harus ketik HAPUS persis', () {
      expect(deleteConfirmValid('HAPUS'), isTrue);
      expect(deleteConfirmValid(' HAPUS '), isTrue);
      expect(deleteConfirmValid('hapus'), isFalse);
      expect(deleteConfirmValid(''), isFalse);
      expect(deleteConfirmValid('HAPUS AKUN'), isFalse);
    });
  });

  test('privacy URL publik https', () {
    expect(privacyPolicyUrl, startsWith('https://pos-ssr.site/'));
  });
}
