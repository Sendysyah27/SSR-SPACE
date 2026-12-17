import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ssr_space/services/entity_sync_logic.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/supabase_config.dart';

/// Sinkron cloud target/utang/tagihan/patungan (sisa P1-6).
///
/// Data lokal tetap sumber tampilan (prefs, per-workspace); server
/// adalah salinan bersama antarperangkat. Setiap perubahan lokal
/// ditandai kotor (dirty + updated_at) di metadata prefs — antrean
/// offline-nya. Siklus sinkron: pull semua baris workspace, gabung
/// last-write-wins (entity_sync_logic), lalu push yang kotor.
/// Gagal sinkron tidak mengubah data lokal; antrean tetap kotor dan
/// dicoba lagi saat online/app dibuka/workspace diganti.
///
/// Scope prefs: `<kunci>@<org_id>` untuk workspace, `<kunci>@guest-local`
/// mode tamu (tidak pernah sinkron), kunci lama tanpa scope hanya
/// warisan sebelum fitur ini — diadopsi workspace pertama yang aktif.
class EntitySync {
  EntitySync._();

  /// Naik tiap status antrean berubah (UI bar sinkron).
  static final revision = ValueNotifier<int>(0);

  /// Naik bila pull mengubah data lokal (shell muat ulang tab).
  static final remoteRevision = ValueNotifier<int>(0);

  static int _pending = 0;
  static bool _failed = false;
  static bool _syncing = false;
  static bool _rerun = false;
  static bool _listening = false;

  /// Entitas menunggu terkirim (antre offline).
  static int get pendingCount => _pending;

  /// Siklus terakhir gagal (data lokal utuh, antrean dipertahankan).
  static bool get lastFailed => _failed;

  static const _paymentsKey = 'recurring_payments';
  static const _metaPrefix = 'entity_sync_meta_v1';

  /// Scope aktif: org_id workspace, [guestOrgId], atau '' (warisan).
  static Future<String> scope() async {
    final prefs = await SharedPreferences.getInstance();
    final orgId = prefs.getString('active_org_id') ?? '';
    final guest = prefs.getBool('guest_mode') ?? false;
    if (guest && _sessionUserId() == null) return guestOrgId;
    if (orgId.isNotEmpty) return orgId;
    if (guest) return guestOrgId;
    return '';
  }

  static String? _sessionUserId() {
    try {
      if (!SupabaseConfig.isConfigured) return null;
      return SupabaseConfig.client.auth.currentUser?.id;
    } catch (e) {
      // best-effort: Supabase belum init (isolate latar) = tanpa sesi.
      debugPrint('[entity_sync] sesi tak terbaca: $e');
      return null;
    }
  }

  static String _key(String base, String scope) =>
      scope.isEmpty ? base : '$base@$scope';

  // ---------- baca/tulis lokal mentah (dipakai store per entitas) ----

  /// Daftar payload lokal satu jenis (id sudah ternormalisasi uuid).
  static Future<List<Map<String, dynamic>>> readRaw(EntityKind kind) async {
    final s = await scope();
    return _readRawScope(kind, s);
  }

  static Future<List<Map<String, dynamic>>> _readRawScope(
    EntityKind kind,
    String scope,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await _adoptLegacy(prefs, kind.prefsKey, scope);
    if (kind == EntityKind.bills) {
      await _adoptLegacy(prefs, _paymentsKey, scope);
    }
    final raw = _decodeList(prefs.getString(_key(kind.prefsKey, scope)));
    final normalized = [for (final p in raw) normalizePayload(kind, p)];
    if (jsonEncode(normalized) != jsonEncode(raw)) {
      await prefs.setString(_key(kind.prefsKey, scope), jsonEncode(normalized));
    }
    return normalized;
  }

  /// Tulis daftar lokal + tandai perubahan untuk sinkron.
  /// [baselineIds]: id baru dari restore backup (cap dasar, kalah
  /// dari salinan cloud yang lebih baru, tetap naik bila cloud kosong).
  static Future<void> writeRaw(
    EntityKind kind,
    List<Map<String, dynamic>> payloads, {
    Set<String> baselineIds = const {},
  }) async {
    final s = await scope();
    await _writeRawScope(kind, s, payloads, baselineIds: baselineIds);
    unawaited(syncNow());
  }

  static Future<void> _writeRawScope(
    EntityKind kind,
    String scope,
    List<Map<String, dynamic>> payloads, {
    Set<String> baselineIds = const {},
    bool markDirty = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = [for (final p in payloads) normalizePayload(kind, p)];
    final before = await _syncForm(kind, scope);
    await prefs.setString(_key(kind.prefsKey, scope), jsonEncode(normalized));
    if (markDirty) {
      final after = await _syncForm(kind, scope);
      final meta = await _readMeta(prefs, scope, kind);
      final next = metaAfterLocalWrite(
        before: before,
        after: after,
        meta: meta,
        nowMs: DateTime.now().millisecondsSinceEpoch,
        baselineIds: {
          for (final id in baselineIds) normalizeEntityId(kind, id),
        },
      );
      await _writeMeta(prefs, scope, kind, next);
      await _refreshPending(prefs, scope);
    }
  }

  /// Bentuk sinkron: payload lokal; tagihan menyertakan riwayat bayar.
  static Future<List<Map<String, dynamic>>> _syncForm(
    EntityKind kind,
    String scope,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final list = _decodeList(prefs.getString(_key(kind.prefsKey, scope)));
    final normalized = [for (final p in list) normalizePayload(kind, p)];
    if (kind != EntityKind.bills) return normalized;
    final payments = await _readPaymentsScope(scope);
    return [
      for (final b in normalized)
        {
          ...b,
          'payments': [
            for (final p in payments)
              if (p['billId'] == b['id']) p,
          ],
        },
    ];
  }

  // ---------- riwayat bayar tagihan -----------------------------------

  static Future<List<Map<String, dynamic>>> readPaymentsRaw() async {
    final s = await scope();
    return _readPaymentsScope(s);
  }

  static Future<List<Map<String, dynamic>>> _readPaymentsScope(
    String scope,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await _adoptLegacy(prefs, _paymentsKey, scope);
    final raw = _decodeList(prefs.getString(_key(_paymentsKey, scope)));
    return [
      for (final p in raw)
        {
          ...p,
          'billId': normalizeEntityId(
            EntityKind.bills,
            (p['billId'] ?? '').toString(),
          ),
        },
    ];
  }

  /// Tulis riwayat bayar; tagihan terdampak ditandai kotor.
  /// [baseline] untuk restore: cap tagihan tidak dinaikkan.
  static Future<void> writePaymentsRaw(
    List<Map<String, dynamic>> payments, {
    bool baseline = false,
  }) async {
    final s = await scope();
    final prefs = await SharedPreferences.getInstance();
    final before = await _readPaymentsScope(s);
    final normalized = [
      for (final p in payments)
        {
          ...p,
          'billId': normalizeEntityId(
            EntityKind.bills,
            (p['billId'] ?? '').toString(),
          ),
        },
    ];
    await prefs.setString(_key(_paymentsKey, s), jsonEncode(normalized));
    final affected = <String>{
      for (final p in [...before, ...normalized])
        (p['billId'] ?? '').toString(),
    }..remove('');
    if (affected.isNotEmpty) {
      final meta = await _readMeta(prefs, s, EntityKind.bills);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      for (final id in affected) {
        final old = meta[id];
        if (old != null && old.deleted) continue;
        meta[id] = EntityMeta(
          updatedAtMs: baseline ? (old?.updatedAtMs ?? 0) : nowMs,
          dirty: true,
        );
      }
      await _writeMeta(prefs, s, EntityKind.bills, meta);
      await _refreshPending(prefs, s);
    }
    unawaited(syncNow());
  }

  // ---------- adopsi warisan + metadata --------------------------------

  /// Kunci lama tanpa scope diadopsi workspace aktif pertama.
  /// Mode tamu tidak mengadopsi (data akun lama bukan milik tamu).
  static Future<void> _adoptLegacy(
    SharedPreferences prefs,
    String baseKey,
    String scope,
  ) async {
    if (scope.isEmpty || scope == guestOrgId) return;
    final scopedKey = _key(baseKey, scope);
    if (prefs.containsKey(scopedKey)) return;
    final legacy = prefs.getString(baseKey);
    if (legacy == null) return;
    await prefs.setString(scopedKey, legacy);
    await prefs.remove(baseKey);
  }

  static Future<Map<String, EntityMeta>> _readMeta(
    SharedPreferences prefs,
    String scope,
    EntityKind kind,
  ) async {
    final raw = prefs.getString('${_metaPrefix}@$scope@${kind.name}');
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final e in decoded.entries)
          if (EntityMeta.tryParse(e.value) != null)
            e.key.toString(): EntityMeta.tryParse(e.value)!,
      };
    } catch (e) {
      // best-effort: metadata rusak = anggap belum sinkron (cap dasar).
      debugPrint('[entity_sync] metadata ${kind.name} rusak: $e');
      return {};
    }
  }

  static Future<void> _writeMeta(
    SharedPreferences prefs,
    String scope,
    EntityKind kind,
    Map<String, EntityMeta> meta,
  ) => prefs.setString(
    '${_metaPrefix}@$scope@${kind.name}',
    jsonEncode({for (final e in meta.entries) e.key: e.value.toJson()}),
  );

  static Future<void> _refreshPending(
    SharedPreferences prefs,
    String scope,
  ) async {
    var count = 0;
    if (scope.isNotEmpty && scope != guestOrgId) {
      for (final kind in EntityKind.values) {
        final meta = await _readMeta(prefs, scope, kind);
        count += meta.values.where((m) => m.dirty).length;
      }
    }
    if (count != _pending) {
      _pending = count;
      revision.value++;
    }
  }

  static List<Map<String, dynamic>> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final e in decoded)
          if (e is Map) Map<String, dynamic>.from(e),
      ];
    } catch (e) {
      // best-effort: prefs rusak = daftar kosong, pola store lama.
      debugPrint('[entity_sync] daftar lokal rusak: $e');
      return [];
    }
  }

  // ---------- mode tamu -> akun ----------------------------------------

  /// Jumlah entitas mode tamu yang menunggu pindah ke akun.
  static Future<int> guestEntityCount() async {
    var count = 0;
    for (final kind in EntityKind.values) {
      count += (await _readRawScope(kind, guestOrgId)).length;
    }
    return count;
  }

  /// Pindah entitas tamu ke workspace [orgId] sesudah migrasi guest
  /// disetujui user: gabung per id (yang sudah ada di akun menang),
  /// yang baru ditandai kotor supaya naik cloud. Return jumlah pindah.
  static Future<int> copyGuestToOrg(String orgId) async {
    var moved = 0;
    final guestPayments = await _readPaymentsScope(guestOrgId);
    for (final kind in EntityKind.values) {
      final guest = await _readRawScope(kind, guestOrgId);
      if (guest.isEmpty) continue;
      final existing = await _readRawScope(kind, orgId);
      final seen = {for (final p in existing) (p['id'] ?? '').toString()};
      final added = [
        for (final p in guest)
          if (!seen.contains((p['id'] ?? '').toString())) p,
      ];
      if (added.isEmpty) continue;
      moved += added.length;
      await _writeRawScope(kind, orgId, [...existing, ...added]);
    }
    if (guestPayments.isNotEmpty) {
      final existing = await _readPaymentsScope(orgId);
      String keyOf(Map<String, dynamic> p) =>
          '${p['billId']}|${p['date']}|${p['amount']}|${p['paidAt']}';
      final seen = {for (final p in existing) keyOf(p)};
      final merged = [
        ...existing,
        for (final p in guestPayments)
          if (!seen.contains(keyOf(p))) p,
      ];
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(_paymentsKey, orgId), jsonEncode(merged));
    }
    final prefs = await SharedPreferences.getInstance();
    for (final kind in EntityKind.values) {
      await prefs.remove(_key(kind.prefsKey, guestOrgId));
      await prefs.remove('${_metaPrefix}@$guestOrgId@${kind.name}');
    }
    await prefs.remove(_key(_paymentsKey, guestOrgId));
    unawaited(syncNow());
    return moved;
  }

  // ---------- siklus sinkron -------------------------------------------

  /// Pasang pendengar online + sinkron awal (app start/ganti workspace
  /// = MainShell baru memanggil ini lagi).
  static void start() {
    if (!_listening) {
      _listening = true;
      netOnline.addListener(() {
        if (netOnline.value) unawaited(syncNow());
      });
    }
    unawaited(syncNow());
  }

  /// Satu siklus pull -> gabung -> push. Aman dipanggil berkali-kali;
  /// panggilan saat siklus jalan mengantre satu putaran lagi.
  static Future<void> syncNow() async {
    if (_syncing) {
      _rerun = true;
      return;
    }
    final s = await scope();
    final prefs = await SharedPreferences.getInstance();
    await _refreshPending(prefs, s);
    if (s.isEmpty || s == guestOrgId) return;
    if (!SupabaseConfig.isConfigured || _sessionUserId() == null) return;

    _syncing = true;
    try {
      var remoteChanged = false;
      for (final kind in EntityKind.values) {
        remoteChanged = await _pullKind(prefs, s, kind) || remoteChanged;
      }
      await _pushDirty(prefs, s);
      _failed = false;
      markOnline();
      if (remoteChanged) remoteRevision.value++;
    } catch (e) {
      // Gagal sinkron: data lokal utuh, antrean kotor dipertahankan.
      _failed = true;
      if (isNetworkError(e)) markOffline();
      debugPrint('[entity_sync] siklus gagal: $e');
    } finally {
      _syncing = false;
      await _refreshPending(prefs, s);
      revision.value++;
      if (_rerun) {
        _rerun = false;
        unawaited(syncNow());
      }
    }
  }

  static Future<bool> _pullKind(
    SharedPreferences prefs,
    String scope,
    EntityKind kind,
  ) async {
    final rows = await SupabaseConfig.client
        .from(kind.table)
        .select('id,payload,updated_at,deleted_at')
        .eq('org_id', scope);
    final remote = [
      for (final r in List<Map<String, dynamic>>.from(rows))
        RemoteEntity.tryParse(r),
    ].whereType<RemoteEntity>().toList();
    final local = await _syncForm(kind, scope);
    final meta = await _readMeta(prefs, scope, kind);
    final merged = mergeRemote(local: local, meta: meta, remote: remote);
    await _writeMeta(prefs, scope, kind, merged.meta);
    if (kind == EntityKind.bills) {
      await _storeBillsMerged(prefs, scope, merged.payloads);
    } else {
      await prefs.setString(
        _key(kind.prefsKey, scope),
        jsonEncode(merged.payloads),
      );
    }
    return merged.changedFromRemote;
  }

  /// Pisah payload tagihan hasil gabung jadi daftar tagihan + riwayat.
  /// Riwayat yatim (tagihannya tidak ada) dipertahankan lokal.
  static Future<void> _storeBillsMerged(
    SharedPreferences prefs,
    String scope,
    List<Map<String, dynamic>> payloads,
  ) async {
    final bills = <Map<String, dynamic>>[];
    final payments = <Map<String, dynamic>>[];
    final billIds = <String>{};
    for (final p in payloads) {
      final copy = Map<String, dynamic>.from(p);
      final pays = copy.remove('payments');
      bills.add(copy);
      billIds.add((copy['id'] ?? '').toString());
      if (pays is List) {
        for (final e in pays) {
          if (e is Map) payments.add(Map<String, dynamic>.from(e));
        }
      }
    }
    final existing = await _readPaymentsScope(scope);
    payments.addAll([
      for (final p in existing)
        if (!billIds.contains((p['billId'] ?? '').toString())) p,
    ]);
    await prefs.setString(
      _key(EntityKind.bills.prefsKey, scope),
      jsonEncode(bills),
    );
    await prefs.setString(_key(_paymentsKey, scope), jsonEncode(payments));
  }

  static Future<void> _pushDirty(SharedPreferences prefs, String scope) async {
    for (final kind in EntityKind.values) {
      final meta = await _readMeta(prefs, scope, kind);
      final dirtyIds = [
        for (final e in meta.entries)
          if (e.value.dirty) e.key,
      ];
      if (dirtyIds.isEmpty) continue;
      final local = await _syncForm(kind, scope);
      final byId = {for (final p in local) (p['id'] ?? '').toString(): p};
      final rows = <Map<String, dynamic>>[];
      for (final id in dirtyIds) {
        final m = meta[id]!;
        final updatedAt = DateTime.fromMillisecondsSinceEpoch(
          m.updatedAtMs,
          isUtc: true,
        ).toIso8601String();
        rows.add({
          'org_id': scope,
          'id': id,
          'payload': m.deleted ? {'id': id} : (byId[id] ?? {'id': id}),
          'updated_at': updatedAt,
          'deleted_at': m.deleted ? updatedAt : null,
        });
      }
      await SupabaseConfig.client
          .from(kind.table)
          .upsert(rows, onConflict: 'org_id,id');
      // Bersihkan hanya yang capnya tidak berubah selama push.
      final fresh = await _readMeta(prefs, scope, kind);
      for (final id in dirtyIds) {
        final cur = fresh[id];
        if (cur != null && cur.updatedAtMs == meta[id]!.updatedAtMs) {
          fresh[id] = cur.copyWith(dirty: false);
        }
      }
      await _writeMeta(prefs, scope, kind, fresh);
    }
  }
}
