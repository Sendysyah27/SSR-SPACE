import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/ai_memory_sync.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/ai_persona.dart';
import 'package:ssr_space/services/ai_sync_trigger.dart';

// Tes merge murni sinkron memori Mang AI (+369): union/dedupe,
// tombstone, antrean hapus offline, hidup lagi sesudah tombstone,
// eviksi cap, alias, persona. Tanpa jaringan/prefs.

DateTime t(int day) => DateTime.utc(2026, 12, day);

AiPendingOp op(String kind, String key, bool del, int day) =>
    AiPendingOp(kind: kind, key: key, isDelete: del, at: t(day));

AiRemoteMemoryRow row(String key, {int updated = 1, int? deleted}) =>
    AiRemoteMemoryRow(
      key: key,
      text: deleted == null ? key : '',
      updatedAt: t(updated),
      deletedAt: deleted == null ? null : t(deleted),
    );

MerchantAlias alias(
  String key, {
  String? category,
  String? wallet,
  int count = 1,
  int usedDay = 1,
}) => MerchantAlias(
  key: key,
  category: category,
  wallet: wallet,
  count: count,
  lastUsed: t(usedDay).toIso8601String(),
);

void main() {
  group('mergeMemoryItems', () {
    test('union lokal + server, dedupe, urut tertua ke terbaru', () {
      final r = mergeMemoryItems(
        local: ['lokal saja', 'bersama'],
        remote: [row('server saja', updated: 3), row('bersama', updated: 2)],
        pending: const [],
        cap: 20,
      );
      expect(r.items, ['lokal saja', 'bersama', 'server saja']);
      expect(r.evictedKeys, isEmpty);
    });

    test('tombstone server membuang salinan lokal basi', () {
      final r = mergeMemoryItems(
        local: ['sudah dihapus', 'tetap'],
        remote: [row('sudah dihapus', updated: 5, deleted: 5)],
        pending: const [],
        cap: 20,
      );
      expect(r.items, ['tetap']);
    });

    test('antrean hapus offline menang atas baris server hidup', () {
      final r = mergeMemoryItems(
        local: ['tetap'],
        remote: [row('dihapus offline', updated: 3)],
        pending: [op(aiSyncKindFact, 'dihapus offline', true, 4)],
        cap: 20,
      );
      expect(r.items, ['tetap']);
    });

    test('ditambah lagi sesudah tombstone hidup lagi', () {
      final r = mergeMemoryItems(
        local: ['hidup lagi'],
        remote: [row('hidup lagi', updated: 2, deleted: 3)],
        pending: [op(aiSyncKindFact, 'hidup lagi', false, 4)],
        cap: 20,
      );
      expect(r.items, ['hidup lagi']);
    });

    test('antrean naik lebih tua dari tombstone tetap mati', () {
      final r = mergeMemoryItems(
        local: ['basi'],
        remote: [row('basi', updated: 2, deleted: 5)],
        pending: [op(aiSyncKindFact, 'basi', false, 4)],
        cap: 20,
      );
      expect(r.items, isEmpty);
    });

    test('cap eviksi tertua tapi lindungi antrean-naik baru', () {
      final r = mergeMemoryItems(
        local: ['baru antrean'],
        remote: [
          row('lama 1', updated: 1),
          row('lama 2', updated: 2),
          row('lama 3', updated: 3),
        ],
        pending: [op(aiSyncKindFact, 'baru antrean', false, 10)],
        cap: 3,
      );
      expect(r.items, ['lama 2', 'lama 3', 'baru antrean']);
      expect(r.evictedKeys, ['lama 1']);
    });

    test('cap: legacy lokal pra-sinkron mengalah dari item server', () {
      final r = mergeMemoryItems(
        local: ['legacy 1', 'legacy 2'],
        remote: [row('server 1', updated: 1), row('server 2', updated: 2)],
        pending: const [],
        cap: 3,
      );
      expect(r.items, ['legacy 2', 'server 1', 'server 2']);
      expect(r.evictedKeys, ['legacy 1']);
    });
  });

  group('mergeAliases', () {
    test('dedupe: count maks, kategori/dompet dari lastUsed terbaru', () {
      final r = mergeAliases(
        local: [
          alias(
            'indomaret',
            category: 'Belanja',
            wallet: 'DANA',
            count: 7,
            usedDay: 2,
          ),
        ],
        remote: [
          AiRemoteAliasRow(
            alias: alias(
              'indomaret',
              category: 'Jajan',
              wallet: 'Kas',
              count: 3,
              usedDay: 5,
            ),
          ),
        ],
        pending: const [],
      );
      expect(r.items.length, 1);
      expect(r.items.single.count, 7);
      expect(r.items.single.category, 'Jajan');
      expect(r.items.single.wallet, 'Kas');
    });

    test('union alias lokal + server', () {
      final r = mergeAliases(
        local: [alias('kopken', category: 'Minuman')],
        remote: [
          AiRemoteAliasRow(alias: alias('grab', category: 'Transportasi')),
        ],
        pending: const [],
      );
      expect(r.items.map((a) => a.key), containsAll(['kopken', 'grab']));
    });

    test('tombstone membuang alias basi, antrean hapus menang', () {
      final r = mergeAliases(
        local: [alias('basi', usedDay: 2), alias('tetap', usedDay: 2)],
        remote: [
          AiRemoteAliasRow(alias: alias('basi', usedDay: 2), deletedAt: t(5)),
          AiRemoteAliasRow(alias: alias('tetap', usedDay: 2)),
          AiRemoteAliasRow(alias: alias('hapus offline', usedDay: 3)),
        ],
        pending: [op(aiSyncKindAlias, 'hapus offline', true, 6)],
      );
      expect(r.items.map((a) => a.key), ['tetap']);
    });

    test('alias hidup lagi: lastUsed lokal sesudah tombstone', () {
      final r = mergeAliases(
        local: [alias('indomaret', category: 'Belanja', usedDay: 9)],
        remote: [
          AiRemoteAliasRow(
            alias: alias('indomaret', usedDay: 2),
            deletedAt: t(5),
          ),
        ],
        pending: const [],
      );
      expect(r.items.single.key, 'indomaret');
      expect(r.items.single.category, 'Belanja');
    });

    test('alias hidup lagi: antrean-naik sesudah tombstone', () {
      final r = mergeAliases(
        local: [alias('indomaret', category: 'Belanja', usedDay: 2)],
        remote: [
          AiRemoteAliasRow(
            alias: alias('indomaret', usedDay: 2),
            deletedAt: t(5),
          ),
        ],
        pending: [op(aiSyncKindAlias, 'indomaret', false, 8)],
      );
      expect(r.items.single.key, 'indomaret');
    });

    test('cap 100: eviksi count terkecil, lindungi antrean-naik', () {
      final local = [
        for (var i = 0; i < 100; i++)
          alias('merchant $i', count: 5, usedDay: 2),
        alias('baru', count: 1, usedDay: 9),
      ];
      final r = mergeAliases(
        local: local,
        remote: const [],
        pending: [op(aiSyncKindAlias, 'baru', false, 9)],
      );
      expect(r.items.length, 100);
      expect(r.items.map((a) => a.key), contains('baru'));
      expect(r.evictedKeys.length, 1);
      expect(r.evictedKeys.single, isNot('baru'));
    });
  });

  group('persona', () {
    test('terakhir diubah menang', () {
      expect(personaRemoteWins(t(2), t(3)), isTrue);
      expect(personaRemoteWins(t(3), t(2)), isFalse);
      expect(personaRemoteWins(t(3), t(3)), isFalse);
    });

    test('lokal legacy tanpa cap waktu kalah dari server', () {
      expect(personaRemoteWins(null, t(1)), isTrue);
    });

    test('server kosong: lokal yang naik', () {
      expect(personaRemoteWins(t(1), null), isFalse);
      expect(personaRemoteWins(null, null), isFalse);
    });

    test('serialisasi persona bolak-balik', () {
      const v = AiPersonaPrefs(
        persona: 'formal',
        customInstruction: 'Sebut nominal lengkap.',
        nickname: 'Sendy',
      );
      final back = aiPersonaFromSyncText(aiPersonaToSyncText(v));
      expect(back, isNotNull);
      expect(back!.persona, 'formal');
      expect(back.customInstruction, 'Sebut nominal lengkap.');
      expect(back.nickname, 'Sendy');
    });

    test('serialisasi rusak -> null, persona tak dikenal -> bawaan', () {
      expect(aiPersonaFromSyncText('bukan json'), isNull);
      expect(aiPersonaFromSyncText('[1,2]'), isNull);
      expect(aiPersonaFromSyncText(''), isNull);
      final back = aiPersonaFromSyncText('{"persona":"aneh"}');
      expect(back!.persona, kAiPersonaDefault);
    });
  });
}
