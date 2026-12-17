import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/entity_sync_logic.dart';

Map<String, dynamic> goal(String id, String name) => {
  'id': id,
  'name': name,
  'target': 100000,
  'savedManual': 0,
  'deadline': null,
  'icon': 'Tabungan',
  'auto': true,
  'linkCategory': 'Tabungan',
  'since': '2026-12-18',
};

RemoteEntity remote(String id, String name, int ms, {bool deleted = false}) =>
    RemoteEntity(
      id: id,
      payload: deleted ? {'id': id} : goal(id, name),
      updatedAtMs: ms,
      deleted: deleted,
    );

void main() {
  group('id stabil uuid', () {
    test('uuid v5 vektor baku RFC 4122', () {
      expect(uuidV5('python.org'), '886313e1-3b8a-5372-9b90-0c9aee199e5d');
    });

    test('id warisan deterministik: perangkat lain hasil sama', () {
      final a = normalizeEntityId(EntityKind.goals, 'g1730000000000000');
      final b = normalizeEntityId(EntityKind.goals, 'g1730000000000000');
      expect(a, b);
      expect(isUuid(a), isTrue);
      // Jenis beda -> id beda walau id lama sama.
      expect(
        normalizeEntityId(EntityKind.debts, '1730000000000'),
        isNot(normalizeEntityId(EntityKind.bills, '1730000000000')),
      );
    });

    test('id uuid dipertahankan', () {
      const id = '886313E1-3B8A-5372-9B90-0C9AEE199E5D';
      expect(normalizeEntityId(EntityKind.goals, id), id.toLowerCase());
    });
  });

  group('gabung pull last-write-wins', () {
    test('migrasi lokal ke cloud: lokal warisan cap dasar kotor', () {
      final r = mergeRemote(
        local: [goal('a', 'Lokal')],
        meta: const {},
        remote: const [],
      );
      expect(r.payloads.length, 1);
      expect(r.meta['a']!.updatedAtMs, 0);
      expect(r.meta['a']!.dirty, isTrue);
      expect(r.changedFromRemote, isFalse);
    });

    test('dedup: id sama lokal+server tidak mengganda', () {
      final r = mergeRemote(
        local: [goal('a', 'Sama')],
        meta: const {'a': EntityMeta(updatedAtMs: 0, dirty: true)},
        remote: [remote('a', 'Sama', 5000)],
      );
      expect(r.payloads.length, 1);
      expect(r.meta['a']!.dirty, isFalse);
      expect(r.meta['a']!.updatedAtMs, 5000);
    });

    test('server lebih baru menang atas lokal lama', () {
      final r = mergeRemote(
        local: [goal('a', 'Lama')],
        meta: const {'a': EntityMeta(updatedAtMs: 1000)},
        remote: [remote('a', 'Baru', 2000)],
      );
      expect(r.payloads.single['name'], 'Baru');
      expect(r.changedFromRemote, isTrue);
    });

    test('lokal lebih baru dipertahankan untuk didorong', () {
      final r = mergeRemote(
        local: [goal('a', 'Edit offline')],
        meta: const {'a': EntityMeta(updatedAtMs: 3000, dirty: true)},
        remote: [remote('a', 'Server', 2000)],
      );
      expect(r.payloads.single['name'], 'Edit offline');
      expect(r.meta['a']!.dirty, isTrue);
      expect(r.changedFromRemote, isFalse);
    });

    test('tombstone server menghapus lokal, tidak bangkit', () {
      final r = mergeRemote(
        local: [goal('a', 'Dihapus di HP lain')],
        meta: const {'a': EntityMeta(updatedAtMs: 1000)},
        remote: [remote('a', '', 2000, deleted: true)],
      );
      expect(r.payloads, isEmpty);
      expect(r.meta['a']!.deleted, isTrue);
      // Salinan warisan cap dasar yang muncul lagi tetap kalah.
      final r2 = mergeRemote(
        local: [goal('a', 'Bangkit?')],
        meta: r.meta,
        remote: [remote('a', '', 2000, deleted: true)],
      );
      expect(r2.payloads, isEmpty);
    });

    test('tombstone lokal lebih baru menang atas server hidup lama', () {
      final r = mergeRemote(
        local: const [],
        meta: const {
          'a': EntityMeta(updatedAtMs: 3000, dirty: true, deleted: true),
        },
        remote: [remote('a', 'Masih hidup di server', 2000)],
      );
      expect(r.payloads, isEmpty);
      expect(r.meta['a']!.deleted, isTrue);
      expect(r.meta['a']!.dirty, isTrue);
    });

    test('entitas baru dari server masuk daftar', () {
      final r = mergeRemote(
        local: [goal('a', 'A')],
        meta: const {'a': EntityMeta(updatedAtMs: 1000)},
        remote: [remote('b', 'B dari HP lain', 2000)],
      );
      expect(r.payloads.map((p) => p['id']), ['a', 'b']);
      expect(r.changedFromRemote, isTrue);
    });

    test('seri: lokal kotor dipertahankan, lokal bersih kalah', () {
      final dirty = mergeRemote(
        local: [goal('a', 'Lokal')],
        meta: const {'a': EntityMeta(updatedAtMs: 2000, dirty: true)},
        remote: [remote('a', 'Server', 2000)],
      );
      expect(dirty.payloads.single['name'], 'Lokal');
      final clean = mergeRemote(
        local: [goal('a', 'Lokal')],
        meta: const {'a': EntityMeta(updatedAtMs: 2000)},
        remote: [remote('a', 'Server', 2000)],
      );
      expect(clean.payloads.single['name'], 'Server');
    });
  });

  group('metadata sesudah tulis lokal', () {
    test('baru/berubah cap sekarang kotor; tetap tidak berubah', () {
      final meta = metaAfterLocalWrite(
        before: [goal('a', 'A'), goal('b', 'B')],
        after: [goal('a', 'A'), goal('b', 'B edit'), goal('c', 'C')],
        meta: const {
          'a': EntityMeta(updatedAtMs: 1000),
          'b': EntityMeta(updatedAtMs: 1000),
        },
        nowMs: 9000,
      );
      expect(meta['a']!.updatedAtMs, 1000);
      expect(meta['a']!.dirty, isFalse);
      expect(meta['b']!.updatedAtMs, 9000);
      expect(meta['b']!.dirty, isTrue);
      expect(meta['c']!.updatedAtMs, 9000);
      expect(meta['c']!.dirty, isTrue);
    });

    test('hapus jadi tombstone kotor', () {
      final meta = metaAfterLocalWrite(
        before: [goal('a', 'A')],
        after: const [],
        meta: const {'a': EntityMeta(updatedAtMs: 1000)},
        nowMs: 9000,
      );
      expect(meta['a']!.deleted, isTrue);
      expect(meta['a']!.dirty, isTrue);
      expect(meta['a']!.updatedAtMs, 9000);
    });

    test('restore baseline cap dasar: cloud baru menang, tak dobel', () {
      final meta = metaAfterLocalWrite(
        before: const [],
        after: [goal('a', 'Dari backup lama')],
        meta: const {},
        nowMs: 9000,
        baselineIds: const {'a'},
      );
      expect(meta['a']!.updatedAtMs, 0);
      expect(meta['a']!.dirty, isTrue);
      // Pull sesudah restore: salinan cloud lebih baru menang, satu baris.
      final merged = mergeRemote(
        local: [goal('a', 'Dari backup lama')],
        meta: meta,
        remote: [remote('a', 'Sudah diedit di cloud', 5000)],
      );
      expect(merged.payloads.length, 1);
      expect(merged.payloads.single['name'], 'Sudah diedit di cloud');
      expect(merged.meta['a']!.dirty, isFalse);
    });

    test('offline antre: perubahan kotor bertahan tanpa server', () {
      // Tanpa pull/push, metadata kotor adalah antreannya.
      final meta = metaAfterLocalWrite(
        before: const [],
        after: [goal('a', 'Offline')],
        meta: const {},
        nowMs: 1234,
      );
      expect(meta.values.where((m) => m.dirty).length, 1);
    });
  });
}
