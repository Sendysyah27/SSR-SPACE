import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Sinkron cloud entitas lokal (sisa P1-6): target nabung, utang-piutang,
/// tagihan rutin + riwayat, patungan. File ini MURNI (tanpa Flutter/
/// Supabase/prefs) supaya aturan gabung bisa dites langsung.
///
/// Aturan konflik (dicatat juga di AUDIT): last-write-wins per entitas
/// berdasarkan `updated_at` (ms epoch dari client yang mengubah).
/// Hapus = tombstone ber-`updated_at`; tombstone yang lebih baru menang
/// atas salinan hidup yang lebih tua, jadi data terhapus tidak bangkit.
/// Seri (updated_at sama): salinan lokal yang masih kotor (belum
/// terkirim) dipertahankan lalu didorong; selain itu server menang.
/// Entitas warisan/restore yang belum pernah sinkron diberi cap dasar
/// (epoch) sehingga salinan cloud yang lebih baru selalu menang atas
/// salinan lama, tapi tetap naik bila cloud masih kosong.

/// Jenis entitas tersinkron. [table] = tabel Supabase (migration_38),
/// [prefsKey] = kunci prefs lama (sebelum per-workspace).
enum EntityKind {
  goals('savings_goals', 'savings_goals'),
  debts('debt_records', 'debts'),
  bills('recurring_bills', 'recurring_bills'),
  splits('bill_splits', 'bill_splits');

  final String table;
  final String prefsKey;
  const EntityKind(this.table, this.prefsKey);
}

/// Metadata sinkron satu entitas di HP ini.
class EntityMeta {
  /// Cap perubahan terakhir (ms epoch). 0 = cap dasar warisan/restore.
  final int updatedAtMs;

  /// Belum terkirim ke server (antre offline).
  final bool dirty;

  /// Entitas dihapus lokal; baris tombstone menunggu/ sudah terkirim.
  final bool deleted;

  const EntityMeta({
    required this.updatedAtMs,
    this.dirty = false,
    this.deleted = false,
  });

  EntityMeta copyWith({int? updatedAtMs, bool? dirty, bool? deleted}) =>
      EntityMeta(
        updatedAtMs: updatedAtMs ?? this.updatedAtMs,
        dirty: dirty ?? this.dirty,
        deleted: deleted ?? this.deleted,
      );

  Map<String, dynamic> toJson() => {
    'u': updatedAtMs,
    'd': dirty,
    'del': deleted,
  };

  static EntityMeta? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final u = (raw['u'] as num?)?.toInt();
    if (u == null) return null;
    return EntityMeta(
      updatedAtMs: u,
      dirty: raw['d'] == true,
      deleted: raw['del'] == true,
    );
  }
}

/// Satu baris server hasil pull.
class RemoteEntity {
  final String id;
  final Map<String, dynamic> payload;
  final int updatedAtMs;
  final bool deleted;

  const RemoteEntity({
    required this.id,
    required this.payload,
    required this.updatedAtMs,
    required this.deleted,
  });

  static RemoteEntity? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] ?? '').toString();
    final payload = raw['payload'];
    final updated = DateTime.tryParse((raw['updated_at'] ?? '').toString());
    if (id.isEmpty || payload is! Map || updated == null) return null;
    return RemoteEntity(
      id: id,
      payload: Map<String, dynamic>.from(payload),
      updatedAtMs: updated.millisecondsSinceEpoch,
      deleted: raw['deleted_at'] != null,
    );
  }
}

final _uuidRe = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool isUuid(String id) => _uuidRe.hasMatch(id);

/// Namespace tetap SSR-SPACE untuk uuid v5 id warisan.
const _namespaceHex = '6ba7b8109dad11d180b400c04fd430c8'; // DNS namespace

/// Id stabil uuid: id yang sudah uuid dipertahankan (huruf kecil);
/// id warisan (timestamp/'g...') diubah jadi uuid v5 deterministik
/// dari jenis+id lama. Perangkat mana pun yang memegang salinan yang
/// sama (mis. dari restore backup yang sama) menghasilkan id yang
/// sama persis, jadi migrasi/restore tidak pernah menggandakan.
String normalizeEntityId(EntityKind kind, String id) {
  final raw = id.trim();
  if (isUuid(raw)) return raw.toLowerCase();
  return uuidV5('ssr-space:${kind.name}:$raw');
}

/// UUID v5 (RFC 4122, SHA-1) dengan namespace DNS. Murni + teruji
/// vektor baku (python.org -> 886313e1-3b8a-5372-9b90-0c9aee199e5d).
String uuidV5(String name) {
  final ns = <int>[];
  for (var i = 0; i < _namespaceHex.length; i += 2) {
    ns.add(int.parse(_namespaceHex.substring(i, i + 2), radix: 16));
  }
  final digest = sha1.convert([...ns, ...utf8.encode(name)]).bytes;
  final b = digest.sublist(0, 16);
  b[6] = (b[6] & 0x0f) | 0x50; // versi 5
  b[8] = (b[8] & 0x3f) | 0x80; // varian RFC 4122
  String hex(int start, int end) => b
      .sublist(start, end)
      .map((v) => v.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Normalisasi id di dalam payload (salinan baru; payload asli utuh).
Map<String, dynamic> normalizePayload(EntityKind kind, Map<String, dynamic> p) {
  final id = (p['id'] ?? '').toString();
  if (id.isEmpty) return p;
  final nid = normalizeEntityId(kind, id);
  if (nid == id) return p;
  return {...p, 'id': nid};
}

/// Sidik payload untuk deteksi berubah (urutan kunci diseragamkan).
String payloadFingerprint(Map<String, dynamic> p) => jsonEncode(_sorted(p));

dynamic _sorted(dynamic v) {
  if (v is Map) {
    final keys = v.keys.map((k) => k.toString()).toList()..sort();
    return {for (final k in keys) k: _sorted(v[k])};
  }
  if (v is List) return [for (final e in v) _sorted(e)];
  return v;
}

/// Hasil gabung pull satu jenis entitas.
class EntityMergeResult {
  /// Daftar payload lokal sesudah gabung (tombstone tidak termasuk).
  final List<Map<String, dynamic>> payloads;

  /// Metadata sesudah gabung (termasuk tombstone).
  final Map<String, EntityMeta> meta;

  /// True bila daftar lokal berubah karena server (UI perlu muat ulang).
  final bool changedFromRemote;

  const EntityMergeResult({
    required this.payloads,
    required this.meta,
    required this.changedFromRemote,
  });
}

/// Gabung salinan server ke lokal, last-write-wins per id.
/// [local] payload hidup lokal; [meta] metadata lokal per id;
/// [remote] baris server (hidup + tombstone). Tidak mengubah input.
EntityMergeResult mergeRemote({
  required List<Map<String, dynamic>> local,
  required Map<String, EntityMeta> meta,
  required List<RemoteEntity> remote,
}) {
  final payloads = <String, Map<String, dynamic>>{
    for (final p in local) (p['id'] ?? '').toString(): p,
  }..remove('');
  final outMeta = Map<String, EntityMeta>.from(meta);
  var changed = false;

  for (final r in remote) {
    final lm = outMeta[r.id];
    final localMs = lm?.updatedAtMs ?? -1;
    if (r.updatedAtMs > localMs ||
        (r.updatedAtMs == localMs && !(lm?.dirty ?? false))) {
      // Server menang (lebih baru, atau seri dan lokal bersih).
      if (r.deleted) {
        if (payloads.remove(r.id) != null) changed = true;
      } else {
        final before = payloads[r.id];
        if (before == null ||
            payloadFingerprint(before) != payloadFingerprint(r.payload)) {
          changed = true;
        }
        payloads[r.id] = r.payload;
      }
      outMeta[r.id] = EntityMeta(
        updatedAtMs: r.updatedAtMs,
        dirty: false,
        deleted: r.deleted,
      );
    }
    // Lokal lebih baru / seri-kotor: pertahankan, akan didorong.
  }

  // Entitas lokal hidup tanpa metadata = warisan belum sinkron:
  // cap dasar + kotor, supaya naik sekali tapi kalah dari cloud baru.
  for (final id in payloads.keys) {
    outMeta.putIfAbsent(
      id,
      () => const EntityMeta(updatedAtMs: 0, dirty: true),
    );
  }

  // Urutan lokal dipertahankan; entitas baru dari server di belakang.
  final ordered = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (final p in local) {
    final id = (p['id'] ?? '').toString();
    final cur = payloads[id];
    if (cur != null && seen.add(id)) ordered.add(cur);
  }
  for (final entry in payloads.entries) {
    if (seen.add(entry.key)) ordered.add(entry.value);
  }

  return EntityMergeResult(
    payloads: ordered,
    meta: outMeta,
    changedFromRemote: changed,
  );
}

/// Hitung metadata sesudah daftar lokal ditulis ulang oleh UI/restore.
/// [before]/[after] daftar payload (id sudah ternormalisasi).
/// Baru/berubah -> cap [nowMs] + kotor, kecuali id di [baselineIds]
/// (restore backup: cap dasar supaya cloud yang lebih baru menang).
/// Hilang dari daftar -> tombstone kotor ber-cap [nowMs].
/// Tetap + tanpa metadata -> cap dasar kotor (warisan naik sekali).
Map<String, EntityMeta> metaAfterLocalWrite({
  required List<Map<String, dynamic>> before,
  required List<Map<String, dynamic>> after,
  required Map<String, EntityMeta> meta,
  required int nowMs,
  Set<String> baselineIds = const {},
}) {
  final out = Map<String, EntityMeta>.from(meta);
  final beforeById = <String, Map<String, dynamic>>{
    for (final p in before) (p['id'] ?? '').toString(): p,
  }..remove('');
  final afterIds = <String>{};

  for (final p in after) {
    final id = (p['id'] ?? '').toString();
    if (id.isEmpty || !afterIds.add(id)) continue;
    final old = beforeById[id];
    final isNew = old == null;
    final changed = !isNew && payloadFingerprint(old) != payloadFingerprint(p);
    if (isNew || changed) {
      out[id] = EntityMeta(
        updatedAtMs: baselineIds.contains(id) ? 0 : nowMs,
        dirty: true,
      );
    } else {
      out.putIfAbsent(id, () => const EntityMeta(updatedAtMs: 0, dirty: true));
      // Hidup lagi sesudah tombstone lokal (restore id yang sama):
      // perlakukan sebagai perubahan baru supaya tidak kalah tombstone.
      if (out[id]!.deleted) {
        out[id] = EntityMeta(
          updatedAtMs: baselineIds.contains(id) ? 0 : nowMs,
          dirty: true,
        );
      }
    }
  }

  for (final id in beforeById.keys) {
    if (!afterIds.contains(id)) {
      out[id] = EntityMeta(updatedAtMs: nowMs, dirty: true, deleted: true);
    }
  }
  return out;
}
