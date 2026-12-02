// Default 9router publik (2.83.1+306): base, model, kunci efektif,
// ikatan kunci-ke-base, migrasi base lokal lama. Murni (tanpa I/O).
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/ai_key_store.dart';

void main() {
  group('defaultNineBaseUrl', () {
    test('publik router.pos-ssr.site/v1', () {
      expect(defaultNineBaseUrl, 'https://router.pos-ssr.site/v1');
    });
    test('model default = fastest (alias router)', () {
      expect(defaultNineModel, 'fastest');
    });
  });

  group('resolveNineModel', () {
    test('kosong -> fastest', () {
      expect(resolveNineModel(''), 'fastest');
      expect(resolveNineModel('   '), 'fastest');
    });
    test('default lama -> fastest (migrasi)', () {
      expect(
        resolveNineModel('tokenharbor/deepseek-v4.1-flash:free'),
        'fastest',
      );
    });
    test('model pilihan sendiri dipertahankan', () {
      expect(
        resolveNineModel('oc/mimo-v2.6-flash-free'),
        'oc/mimo-v2.6-flash-free',
      );
      expect(resolveNineModel('  fastest  '), 'fastest');
    });
  });

  group('resolveNineBaseUrl', () {
    test('kosong -> default publik', () {
      expect(resolveNineBaseUrl(''), defaultNineBaseUrl);
      expect(resolveNineBaseUrl('   '), defaultNineBaseUrl);
    });
    test('default lokal lama -> default publik (migrasi)', () {
      expect(
        resolveNineBaseUrl('http://127.0.0.1:20128'),
        defaultNineBaseUrl,
      );
      expect(
        resolveNineBaseUrl('http://127.0.0.1:20128/'),
        defaultNineBaseUrl,
      );
    });
    test('custom https dipertahankan (slash akhir dibuang)', () {
      expect(
        resolveNineBaseUrl('https://router.example.com/v1/'),
        'https://router.example.com/v1',
      );
    });
    test('http non-loopback -> default (audit P3-9)', () {
      expect(
        resolveNineBaseUrl('http://192.168.1.5:20128'),
        defaultNineBaseUrl,
      );
    });
    test('http loopback lain dipertahankan', () {
      expect(
        resolveNineBaseUrl('http://127.0.0.1:3000'),
        'http://127.0.0.1:3000',
      );
    });
    test('bukan URL -> default', () {
      expect(resolveNineBaseUrl('notaurl'), defaultNineBaseUrl);
    });
  });

  group('resolveNineKey', () {
    const pub = 'https://router.pos-ssr.site/v1';
    const local = 'http://127.0.0.1:20128';
    test('terikat + base cocok -> kunci', () {
      expect(
        resolveNineKey(
          storedKey: 'k-lokal',
          boundBase: local,
          storedBasePref: local,
          effectiveBase: local,
        ),
        'k-lokal',
      );
    });
    test('terikat + base beda -> null (kunci milik host lain)', () {
      expect(
        resolveNineKey(
          storedKey: 'k-lokal',
          boundBase: local,
          storedBasePref: local,
          effectiveBase: pub,
        ),
        isNull,
      );
    });
    test('legacy tanpa ikatan + base lokal lama -> kunci', () {
      expect(
        resolveNineKey(
          storedKey: 'k-lokal',
          boundBase: null,
          storedBasePref: local,
          effectiveBase: local,
        ),
        'k-lokal',
      );
    });
    test('legacy tanpa ikatan + base sudah publik -> null', () {
      expect(
        resolveNineKey(
          storedKey: 'k-lokal',
          boundBase: null,
          storedBasePref: '',
          effectiveBase: pub,
        ),
        isNull,
      );
    });
    test('legacy + base custom tersimpan -> kunci bila base cocok', () {
      expect(
        resolveNineKey(
          storedKey: 'k-custom',
          boundBase: null,
          storedBasePref: 'https://router.example.com/v1',
          effectiveBase: 'https://router.example.com/v1',
        ),
        'k-custom',
      );
    });
    test('kunci kosong -> null', () {
      expect(
        resolveNineKey(
          storedKey: '   ',
          boundBase: pub,
          storedBasePref: pub,
          effectiveBase: pub,
        ),
        isNull,
      );
    });
  });

  group('resolveEffectiveNineKey', () {
    const pub = 'https://router.pos-ssr.site/v1';
    test('tanpa kunci tersimpan + default ada -> default', () {
      expect(
        resolveEffectiveNineKey(
          storedKey: null,
          boundBase: null,
          storedBasePref: '',
          effectiveBase: pub,
          defaultKey: 'k-publik',
        ),
        'k-publik',
      );
    });
    test('tanpa kunci tersimpan + default kosong -> null', () {
      expect(
        resolveEffectiveNineKey(
          storedKey: null,
          boundBase: null,
          storedBasePref: '',
          effectiveBase: pub,
          defaultKey: '',
        ),
        isNull,
      );
    });
    test('kunci tersimpan menang atas default', () {
      expect(
        resolveEffectiveNineKey(
          storedKey: 'k-sendiri',
          boundBase: pub,
          storedBasePref: pub,
          effectiveBase: pub,
          defaultKey: 'k-publik',
        ),
        'k-sendiri',
      );
    });
    test('kunci tersimpan tak berlaku -> jatuh ke default', () {
      expect(
        resolveEffectiveNineKey(
          storedKey: 'k-lokal',
          boundBase: 'http://127.0.0.1:20128',
          storedBasePref: 'http://127.0.0.1:20128',
          effectiveBase: pub,
          defaultKey: 'k-publik',
        ),
        'k-publik',
      );
    });
  });
}
