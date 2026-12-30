// Default 9router publik (2.83.1+306): base, model, kunci efektif,
// ikatan kunci-ke-base, migrasi base lokal lama. Murni (tanpa I/O).
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ssr_space/services/ai_key_store.dart';
import 'package:ssr_space/services/ai_nine_client.dart';
import 'package:ssr_space/services/firebase_ai_parser.dart' show AiFailure;

void main() {
  group('defaultNineBaseUrl', () {
    test('publik router.pos-ssr.site tanpa /v1 (klien menambahkannya)', () {
      expect(defaultNineBaseUrl, 'https://router.pos-ssr.site');
    });
    test('model default = mimo-v2.6-flash-free (+373)', () {
      expect(defaultNineModel, 'ocz/mimo-v2.6-flash-free');
    });
  });

  group('resolveNineModel', () {
    test('kosong -> default baru', () {
      expect(resolveNineModel(''), 'ocz/mimo-v2.6-flash-free');
      expect(resolveNineModel('   '), 'ocz/mimo-v2.6-flash-free');
    });
    test('default lama + fastest -> default baru (migrasi 328)', () {
      expect(
        resolveNineModel('tokenharbor/deepseek-v4.1-flash:free'),
        'ocz/mimo-v2.6-flash-free',
      );
      expect(resolveNineModel('fastest'), 'ocz/mimo-v2.6-flash-free');
      expect(resolveNineModel('  fastest  '), 'ocz/mimo-v2.6-flash-free');
    });
    test('model sb/* lama -> default baru (migrasi +373)', () {
      expect(resolveNineModel('sb/google/gemini-3.5-flash-lite'),
          'ocz/mimo-v2.6-flash-free');
      expect(resolveNineModel('sb/openai/gpt-4o-mini'),
          'ocz/mimo-v2.6-flash-free');
    });
    test('model pilihan sendiri dipertahankan', () {
      expect(
        resolveNineModel('oc/mimo-v2.6-flash-free'),
        'oc/mimo-v2.6-flash-free',
      );
      expect(
        resolveNineModel('ocz/muse-spark-1.3-contributor-free'),
        'ocz/muse-spark-1.3-contributor-free',
      );
    });
  });

  group('normalizeNineBase (bug ganda /v1 2026-12-09)', () {
    test('buang /v1 ganda + slash', () {
      expect(normalizeNineBase('https://router.pos-ssr.site/v1'),
          'https://router.pos-ssr.site');
      expect(normalizeNineBase('https://router.pos-ssr.site/v1/v1/'),
          'https://router.pos-ssr.site');
      expect(
          normalizeNineBase('https://router.pos-ssr.site'),
          'https://router.pos-ssr.site');
      expect(normalizeNineBase('http://127.0.0.1:20128/v1'),
          'http://127.0.0.1:20128');
      expect(normalizeNineBase(''), '');
    });
    test('resolve: /v1 lama -> tanpa /v1', () {
      expect(
          resolveNineBaseUrl('https://router.pos-ssr.site/v1'),
          defaultNineBaseUrl);
      expect(
          resolveNineBaseUrl('https://router.example.com/v1/'),
          'https://router.example.com');
    });
    test('ikatan kunci lama (.../v1) tetap berlaku untuk base baru', () {
      expect(
        resolveNineKey(
          storedKey: 'k',
          boundBase: 'https://router.pos-ssr.site/v1',
          storedBasePref: 'https://router.pos-ssr.site/v1',
          effectiveBase: 'https://router.pos-ssr.site',
        ),
        'k',
      );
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
    test('custom https dipertahankan (slash + /v1 akhir dibuang)', () {
      expect(
        resolveNineBaseUrl('https://router.example.com/v1/'),
        'https://router.example.com',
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
    const pub = 'https://router.pos-ssr.site';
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
    const pub = 'https://router.pos-ssr.site';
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

group('fallback 401/403 per model (+374)', () {
  http.Client mock(List<int> statuses, List<String> seen) {
    var i = 0;
    return MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      seen.add(body['model'] as String);
      final status = statuses[i++];
      if (status == 200) {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'halo balik'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"error":{"message":"denied"}}', status);
    });
  }

  Future<({String text, String provider})> run(
    http.Client client, {
    String kind = 'chat',
  }) => aiChatViaNine(
    'halo',
    kind: kind,
    client: client,
    keyOverride: 'k',
    baseOverride: 'https://router.example.com',
    modelOverride: 'ocz/mimo-v2.6-flash-free',
  );

  test('model pertama 401 -> model kedua sukses', () async {
    final seen = <String>[];
    final r = await run(mock([401, 200], seen));
    expect(r.text, contains('halo balik'));
    expect(seen, ['ocz/mimo-v2.6-flash-free', 'ocz/mimo-v2.5-free']);
  });

  test('scan 403 -> fallback vision berikutnya dicoba', () async {
    final seen = <String>[];
    final r = await run(mock([403, 200], seen), kind: 'receipt');
    expect(r.text, isNotEmpty);
    expect(seen.length, 2);
  });

  test('semua model 401 -> error denied jujur', () async {
    final seen = <String>[];
    await expectLater(
      run(mock([401, 401, 401, 401], seen)),
      throwsA(
        isA<AiFailure>()
            .having((e) => e.code, 'code', 'denied')
            .having((e) => e.message, 'message', contains('API key ditolak')),
      ),
    );
    expect(seen.length, 4);
  });
});
}
