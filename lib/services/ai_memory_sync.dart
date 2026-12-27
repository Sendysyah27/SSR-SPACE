import 'dart:async';

import 'package:ssr_space/services/ai_finance_profile.dart';
import 'package:ssr_space/services/ai_memory.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/ai_persona.dart';
import 'package:ssr_space/services/ai_soul.dart';
import 'package:ssr_space/services/ai_sync_trigger.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/utils/org_prefs.dart';

// Sinkron memori Mang AI antar HP (batch +369, Fase 2 memori;
// profil keuangan terstruktur ikut +371): fakta + ringkasan +
// persona + profil keuangan + kebiasaan merchant mengikuti akun.
// Riwayat chat TIDAK disinkron (tetap lokal per HP), begitu juga
// kunci API/PIN/QRIS — yang naik hanya memori di atas.
//
// Model data server (migration_44):
// - user_ai_memory (org_id, user_id, kind
//   fact/summary/persona/profile, item_key, item_text, updated_at,
//   deleted_at): fakta/ringkasan item_key = item_text = teks item;
//   persona item_key='persona' item_text = JSON persona; profil
//   item_key='profile' item_text = JSON profil (migration_45).
//   Hapus = tombstone (deleted_at terisi,
//   item_text dikosongkan), bukan delete-row, supaya HP lain yang
//   masih menyimpan salinan basi tahu item ini sudah dihapus.
// - user_merchant_aliases + deleted_at/updated_at: hapus alias juga
//   tombstone.
//
// Aturan gabung (merge MURNI di bawah, teruji unit):
// - Union: item lokal + item server hidup digabung, dedupe per key.
// - Tombstone server membuang salinan lokal basi; item yang ditambah
//   lagi SESUDAH tombstone (antrean naik lebih baru) hidup lagi.
// - Antrean hapus offline menang atas baris server yang masih hidup:
//   flush tombstone antrean terjadi SEBELUM pull.
// - Cap (fakta 20, ringkasan 30, alias 100) mengeviksi yang tertua /
//   paling jarang, tapi antrean-naik baru dilindungi; item legacy
//   lokal pra-sinkron (belum pernah naik, tanpa cap waktu) mengalah
//   dari item server. Eviksi cap ikut di-tombstone ke server.
// - Persona: terakhir diubah menang (cap waktu lokal vs server);
//   lokal legacy tanpa cap waktu kalah dari server, server kosong
//   berarti persona lokal yang naik.
//
// Semua jalur fail-open senyap: tamu/tanpa org/offline = no-op,
// antrean pending tetap tersimpan untuk percobaan berikutnya. Isi
// memori tidak pernah dilog.

/// Baris user_ai_memory dari server (satu kind fakta/ringkasan).
class AiRemoteMemoryRow {
  final String key;
  final String text;
  final DateTime? updatedAt;
  final DateTime? deletedAt;

  const AiRemoteMemoryRow({
    required this.key,
    required this.text,
    this.updatedAt,
    this.deletedAt,
  });
}

/// Baris user_merchant_aliases dari server.
class AiRemoteAliasRow {
  final MerchantAlias alias;
  final DateTime? deletedAt;

  const AiRemoteAliasRow({required this.alias, this.deletedAt});
}

DateTime? _parseTime(Object? raw) =>
    raw == null ? null : DateTime.tryParse(raw.toString());

/// Gabung daftar fakta/ringkasan lokal dengan baris server + antrean
/// pending kind yang sama. MURNI. Return item akhir (tertua ->
/// terbaru) + key yang tereviksi cap (untuk di-tombstone pemanggil).
({List<String> items, List<String> evictedKeys}) mergeMemoryItems({
  required List<String> local,
  required List<AiRemoteMemoryRow> remote,
  required List<AiPendingOp> pending,
  required int cap,
}) {
  final pendingByKey = <String, AiPendingOp>{
    for (final op in pending) op.key: op,
  };
  final remoteByKey = <String, AiRemoteMemoryRow>{
    for (final r in remote) r.key: r,
  };
  final localIndex = <String, int>{
    for (var i = 0; i < local.length; i++) local[i]: i,
  };

  // Kunci kandidat hidup + cap waktu efektif untuk urutan/eviksi.
  // Legacy lokal (tak ada di server, tak ada antrean) diberi waktu
  // paling tua supaya mengalah saat cap penuh; urutan antar-legacy
  // mengikuti urutan lokal.
  final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  final alive = <String, DateTime>{};
  final keys = <String>{
    ...local,
    ...remoteByKey.keys,
    for (final op in pending)
      if (!op.isDelete) op.key,
  };
  for (final key in keys) {
    if (key.trim().isEmpty) continue;
    final op = pendingByKey[key];
    if (op != null && op.isDelete) continue; // antrean hapus menang
    final row = remoteByKey[key];
    if (row != null && row.deletedAt != null) {
      // Tombstone: hanya hidup lagi bila ditambah lagi sesudahnya.
      if (op == null || !op.at.isAfter(row.deletedAt!)) continue;
    }
    if (op != null) {
      alive[key] = op.at;
    } else if (row != null && row.updatedAt != null) {
      alive[key] = row.updatedAt!;
    } else if (row != null) {
      alive[key] = epoch.add(Duration(seconds: localIndex[key] ?? 0));
    } else {
      alive[key] = epoch.add(Duration(seconds: localIndex[key] ?? 0));
    }
  }

  final ordered = alive.keys.toList()
    ..sort((a, b) {
      final byTime = alive[a]!.compareTo(alive[b]!);
      if (byTime != 0) return byTime;
      return (localIndex[a] ?? 1 << 30).compareTo(localIndex[b] ?? 1 << 30);
    });

  // Eviksi cap: tertua dulu, tapi antrean-naik dilindungi selama
  // masih ada kandidat lain; bila semua antrean-naik, yang tertua
  // di antara mereka yang mengalah.
  final evicted = <String>[];
  while (ordered.length > cap) {
    final victim = ordered.firstWhere(
      (k) => pendingByKey[k] == null || pendingByKey[k]!.isDelete,
      orElse: () => ordered.first,
    );
    ordered.remove(victim);
    evicted.add(victim);
  }
  return (items: ordered, evictedKeys: evicted);
}

/// Gabung alias merchant lokal dengan baris server + antrean pending
/// alias. MURNI. Dedupe per key: count = maks, kategori/dompet dari
/// lastUsed terbaru (kosong di yang terbaru -> ambil yang lama),
/// lastUsed = terbaru. Cap mengeviksi count terkecil (seri: lastUsed
/// terlama), antrean-naik dilindungi.
({List<MerchantAlias> items, List<String> evictedKeys}) mergeAliases({
  required List<MerchantAlias> local,
  required List<AiRemoteAliasRow> remote,
  required List<AiPendingOp> pending,
  int cap = merchantAliasCap,
}) {
  final pendingByKey = <String, AiPendingOp>{
    for (final op in pending) op.key: op,
  };
  final localByKey = <String, MerchantAlias>{for (final a in local) a.key: a};
  final remoteByKey = <String, AiRemoteAliasRow>{
    for (final r in remote) r.alias.key: r,
  };

  final merged = <String, MerchantAlias>{};
  final keys = <String>{...localByKey.keys, ...remoteByKey.keys};
  for (final key in keys) {
    if (key.isEmpty) continue;
    final op = pendingByKey[key];
    if (op != null && op.isDelete) continue; // antrean hapus menang
    final row = remoteByKey[key];
    final loc = localByKey[key];
    if (row != null && row.deletedAt != null) {
      // Tombstone membuang salinan basi; hidup lagi hanya bila alias
      // dipakai lagi (lastUsed lokal) atau antrean-naik sesudah hapus.
      final lastUsed = loc == null ? null : _parseTime(loc.lastUsed);
      final revived =
          (lastUsed != null && lastUsed.isAfter(row.deletedAt!)) ||
          (op != null && op.at.isAfter(row.deletedAt!));
      if (!revived) continue;
    }
    if (loc == null) {
      merged[key] = row!.alias;
      continue;
    }
    if (row == null) {
      merged[key] = loc;
      continue;
    }
    final rem = row.alias;
    final locTime = _parseTime(loc.lastUsed);
    final remTime = _parseTime(rem.lastUsed);
    final localNewer =
        locTime != null && (remTime == null || !locTime.isBefore(remTime));
    final newer = localNewer ? loc : rem;
    final older = localNewer ? rem : loc;
    merged[key] = MerchantAlias(
      key: key,
      category: (newer.category?.isNotEmpty ?? false)
          ? newer.category
          : older.category,
      wallet: (newer.wallet?.isNotEmpty ?? false) ? newer.wallet : older.wallet,
      count: loc.count > rem.count ? loc.count : rem.count,
      lastUsed: newer.lastUsed.isNotEmpty ? newer.lastUsed : older.lastUsed,
    );
  }

  int byLastUsed(MerchantAlias a, MerchantAlias b) {
    final at = _parseTime(a.lastUsed);
    final bt = _parseTime(b.lastUsed);
    if (at != null && bt != null) return at.compareTo(bt);
    return a.lastUsed.compareTo(b.lastUsed);
  }

  final items = merged.values.toList()
    ..sort((a, b) {
      final byUsed = byLastUsed(a, b);
      return byUsed != 0 ? byUsed : a.key.compareTo(b.key);
    });

  final evicted = <String>[];
  while (items.length > cap) {
    var worst = -1;
    for (var i = 0; i < items.length; i++) {
      final op = pendingByKey[items[i].key];
      if (op != null && !op.isDelete) continue; // lindungi antrean-naik
      if (worst < 0 ||
          items[i].count < items[worst].count ||
          (items[i].count == items[worst].count &&
              byLastUsed(items[i], items[worst]) < 0)) {
        worst = i;
      }
    }
    if (worst < 0) {
      // Semua antrean-naik: eviksi yang paling jarang/terlama juga.
      worst = 0;
      for (var i = 1; i < items.length; i++) {
        if (items[i].count < items[worst].count ||
            (items[i].count == items[worst].count &&
                byLastUsed(items[i], items[worst]) < 0)) {
          worst = i;
        }
      }
    }
    evicted.add(items[worst].key);
    items.removeAt(worst);
  }
  return (items: items, evictedKeys: evicted);
}

/// Persona: true bila versi server yang menang. Terakhir diubah
/// menang; lokal legacy tanpa cap waktu kalah dari server; server
/// kosong (null) berarti lokal yang naik. MURNI.
bool personaRemoteWins(DateTime? localUpdatedAt, DateTime? remoteUpdatedAt) {
  if (remoteUpdatedAt == null) return false;
  if (localUpdatedAt == null) return true;
  return remoteUpdatedAt.isAfter(localUpdatedAt);
}

/// Keputusan sinkron profil keuangan (+371). MURNI.
enum AiProfileSyncAction {
  /// Tidak ada yang perlu dilakukan.
  none,

  /// Profil server hidup yang menang: terapkan ke lokal.
  applyRemote,

  /// Hapus server (tombstone/antrean hapus) yang menang: kosongkan
  /// lokal dengan cap waktu hapus.
  applyRemoteDelete,

  /// Profil lokal terisi yang menang: naikkan ke server.
  pushLocal,

  /// Profil lokal kosong hasil hapus yang menang: naikkan tombstone.
  pushTombstone,
}

/// Aturan profil: terakhir diubah menang utuh (bukan gabung per
/// bidang). Profil kosong bawaan HP baru (tanpa cap waktu) TIDAK
/// pernah menimpa profil HP lain — server hidup selalu diterapkan.
/// Hapus lokal tercatat cap waktu + antrean hapus offline; edit
/// sesudah hapus (cap waktu lebih baru dari deleted_at) hidup lagi.
/// [pending] = operasi antrean profil terakhir HP ini bila ada.
AiProfileSyncAction profileSyncDecision({
  required bool localEmpty,
  required DateTime? localUpdatedAt,
  required AiRemoteMemoryRow? remote,
  AiPendingOp? pending,
}) {
  final remoteAlive = remote != null && remote.deletedAt == null;
  final remoteAt = remoteAlive
      ? (remote.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
      : null;
  // Antrean hapus offline menang atas baris server yang tidak lebih
  // baru dari hapus itu (flush tombstone terjadi sebelum pull).
  if (pending != null && pending.isDelete) {
    if (!remoteAlive) return AiProfileSyncAction.applyRemoteDelete;
    if (!remoteAt!.isAfter(pending.at)) {
      return AiProfileSyncAction.applyRemoteDelete;
    }
    return AiProfileSyncAction.applyRemote;
  }
  if (remoteAlive) {
    if (localUpdatedAt == null) return AiProfileSyncAction.applyRemote;
    if (remoteAt!.isAfter(localUpdatedAt)) {
      return AiProfileSyncAction.applyRemote;
    }
    if (localUpdatedAt.isAfter(remoteAt)) {
      return localEmpty
          ? AiProfileSyncAction.pushTombstone
          : AiProfileSyncAction.pushLocal;
    }
    return AiProfileSyncAction.none;
  }
  if (remote != null && remote.deletedAt != null) {
    if (localUpdatedAt != null &&
        localUpdatedAt.isAfter(remote.deletedAt!) &&
        !localEmpty) {
      return AiProfileSyncAction.pushLocal;
    }
    return AiProfileSyncAction.applyRemoteDelete;
  }
  // Server belum punya baris profil.
  if (!localEmpty) return AiProfileSyncAction.pushLocal;
  if (localUpdatedAt != null) return AiProfileSyncAction.pushTombstone;
  return AiProfileSyncAction.none;
}

bool _syncInFlight = false;
bool _syncRerun = false;
bool _initialized = false;
Timer? _debounce;

/// Sinkronkan memori Mang AI dengan server. Fail-open senyap:
/// tamu/tanpa org/offline/gagal jaringan = no-op, antrean pending
/// tetap utuh. Panggilan saat sync berjalan menandai satu rerun
/// sesudahnya (perubahan yang masuk di tengah sync tidak hilang).
Future<void> syncAiMemory() async {
  if (_syncInFlight) {
    _syncRerun = true;
    return;
  }
  _syncInFlight = true;
  try {
    do {
      _syncRerun = false;
      await _syncOnce();
    } while (_syncRerun);
  } catch (_) {
    // best-effort: _syncOnce sudah fail-open; jaga-jaga saja.
  } finally {
    _syncInFlight = false;
  }
}

Future<void> _syncOnce() async {
  try {
    if (!SupabaseConfig.isConfigured) return;
    final client = SupabaseConfig.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return; // tamu: memori tetap lokal
    final orgId = await activeOrgId();
    if (orgId.isEmpty) return;

    final pending = await loadAiPendingOps();
    List<AiPendingOp> opsOf(String kind) => [
      for (final o in pending)
        if (o.kind == kind) o,
    ];

    // 1) Flush antrean hapus jadi tombstone SEBELUM pull, supaya
    // hapus offline menang dan item tak bangkit dari baris server.
    final aliasDeletes = [
      for (final o in opsOf(aiSyncKindAlias))
        if (o.isDelete) o,
    ];
    if (aliasDeletes.isNotEmpty) {
      await client.from('user_merchant_aliases').upsert([
        for (final o in aliasDeletes)
          {
            'org_id': orgId,
            'user_id': uid,
            'merchant_key': o.key,
            'category': null,
            'wallet_name': null,
            'use_count': 0,
            'last_used_at': o.at.toUtc().toIso8601String(),
            'updated_at': o.at.toUtc().toIso8601String(),
            'deleted_at': o.at.toUtc().toIso8601String(),
          },
      ], onConflict: 'org_id,user_id,merchant_key');
    }
    for (final kind in [aiSyncKindFact, aiSyncKindSummary, aiSyncKindProfile]) {
      final deletes = [
        for (final o in opsOf(kind))
          if (o.isDelete) o,
      ];
      if (deletes.isEmpty) continue;
      await client.from('user_ai_memory').upsert([
        for (final o in deletes)
          {
            'org_id': orgId,
            'user_id': uid,
            'kind': kind,
            'item_key': o.key,
            'item_text': '',
            'updated_at': o.at.toUtc().toIso8601String(),
            'deleted_at': o.at.toUtc().toIso8601String(),
          },
      ], onConflict: 'org_id,user_id,kind,item_key');
    }

    // 2) Pull baris milik sendiri, termasuk tombstone.
    final aliasRows = await client
        .from('user_merchant_aliases')
        .select(
          'merchant_key,category,wallet_name,use_count,last_used_at,deleted_at',
        )
        .eq('org_id', orgId)
        .eq('user_id', uid);
    final memoryRows = await client
        .from('user_ai_memory')
        .select('kind,item_key,item_text,updated_at,deleted_at')
        .eq('org_id', orgId)
        .eq('user_id', uid);

    List<AiRemoteMemoryRow> rowsOf(String kind) => [
      for (final r in memoryRows)
        if (r['kind']?.toString() == kind)
          AiRemoteMemoryRow(
            key: r['item_key']?.toString() ?? '',
            text: r['item_text']?.toString() ?? '',
            updatedAt: _parseTime(r['updated_at']),
            deletedAt: _parseTime(r['deleted_at']),
          ),
    ];
    final remoteFacts = rowsOf(aiSyncKindFact);
    final remoteSummaries = rowsOf(aiSyncKindSummary);
    final remoteAliases = [
      for (final r in aliasRows)
        AiRemoteAliasRow(
          alias: MerchantAlias(
            key: r['merchant_key']?.toString() ?? '',
            category: r['category']?.toString(),
            wallet: r['wallet_name']?.toString(),
            count: r['use_count'] is num ? (r['use_count'] as num).toInt() : 1,
            lastUsed: r['last_used_at']?.toString() ?? '',
          ),
          deletedAt: _parseTime(r['deleted_at']),
        ),
    ];

    // 3) Gabung + simpan lokal (save-list tidak memicu sync lagi).
    final factMerge = mergeMemoryItems(
      local: await loadAiMemory(),
      remote: remoteFacts,
      pending: opsOf(aiSyncKindFact),
      cap: aiMemoryCap,
    );
    final summaryMerge = mergeMemoryItems(
      local: await loadAiSummaries(),
      remote: remoteSummaries,
      pending: opsOf(aiSyncKindSummary),
      cap: aiSummaryCap,
    );
    final aliasMerge = mergeAliases(
      local: await loadMerchantAliases(),
      remote: remoteAliases,
      pending: opsOf(aiSyncKindAlias),
    );
    await saveAiMemoryList(factMerge.items);
    await saveAiSummariesList(summaryMerge.items);
    await saveMerchantAliasesList(aliasMerge.items);

    // 4) Persona: terakhir diubah menang.
    final now = DateTime.now().toUtc();
    final localPersona = await loadAiPersona();
    final localPersonaAt = await loadAiPersonaUpdatedAt();
    final remotePersonaRows = rowsOf('persona');
    final remotePersona = remotePersonaRows.isEmpty
        ? null
        : remotePersonaRows.first;
    final remotePersonaAlive =
        remotePersona != null && remotePersona.deletedAt == null
        ? remotePersona
        : null;
    if (personaRemoteWins(localPersonaAt, remotePersonaAlive?.updatedAt)) {
      final parsed = aiPersonaFromSyncText(remotePersonaAlive!.text);
      if (parsed != null) {
        // Terapkan dengan cap waktu server supaya tidak dianggap
        // perubahan user baru (dan tidak memicu sync balik).
        await saveAiPersona(parsed, fromSyncAt: remotePersonaAlive.updatedAt);
      }
      // Teks server rusak: jangan timpa lokal, jangan push balik.
    } else {
      // Lokal menang / server kosong. Persona default yang belum
      // pernah diubah user tidak dinaikkan, supaya install segar
      // tidak menimpa persona legacy HP lain yang belum naik.
      final isDefault =
          localPersona.persona == kAiPersonaDefault &&
          localPersona.customInstruction.isEmpty &&
          localPersona.nickname.isEmpty;
      if (localPersonaAt != null || !isDefault) {
        final stamp = localPersonaAt ?? now;
        if (localPersonaAt == null) {
          // Persona lama pertama naik: cap waktu lokal sekarang.
          await saveAiPersona(localPersona, fromSyncAt: stamp);
        }
        await client.from('user_ai_memory').upsert({
          'org_id': orgId,
          'user_id': uid,
          'kind': 'persona',
          'item_key': 'persona',
          'item_text': aiPersonaToSyncText(localPersona),
          'updated_at': stamp.toUtc().toIso8601String(),
          'deleted_at': null,
        }, onConflict: 'org_id,user_id,kind,item_key');
      }
    }

    // 4b) Profil keuangan (+371): satu baris kind='profile',
    // terakhir diubah menang, hapus tombstone, profil kosong
    // bawaan HP baru tidak menimpa profil HP lain.
    final localProfile = await loadAiFinanceProfile();
    final localProfileAt = await loadAiFinanceProfileUpdatedAt();
    final remoteProfileRows = rowsOf(aiSyncKindProfile);
    final remoteProfile = remoteProfileRows.isEmpty
        ? null
        : remoteProfileRows.first;
    final profilePending = opsOf(aiSyncKindProfile);
    final profileAction = profileSyncDecision(
      localEmpty: localProfile.isEmpty,
      localUpdatedAt: localProfileAt,
      remote: remoteProfile,
      pending: profilePending.isEmpty ? null : profilePending.last,
    );
    switch (profileAction) {
      case AiProfileSyncAction.applyRemote:
        final parsed = aiFinanceProfileFromSyncText(remoteProfile!.text);
        if (parsed != null) {
          await saveAiFinanceProfile(
            parsed,
            fromSyncAt: remoteProfile.updatedAt ?? now,
          );
        }
        // Teks server rusak: jangan timpa lokal, jangan push balik.
      case AiProfileSyncAction.applyRemoteDelete:
        await clearAiFinanceProfile(
          fromSyncAt:
              remoteProfile?.deletedAt ??
              (profilePending.isEmpty ? now : profilePending.last.at),
        );
      case AiProfileSyncAction.pushLocal:
        await client.from('user_ai_memory').upsert({
          'org_id': orgId,
          'user_id': uid,
          'kind': aiSyncKindProfile,
          'item_key': 'profile',
          'item_text': aiFinanceProfileToSyncText(localProfile),
          'updated_at': (localProfileAt ?? now).toUtc().toIso8601String(),
          'deleted_at': null,
        }, onConflict: 'org_id,user_id,kind,item_key');
      case AiProfileSyncAction.pushTombstone:
        final stamp = (localProfileAt ?? now).toUtc().toIso8601String();
        await client.from('user_ai_memory').upsert({
          'org_id': orgId,
          'user_id': uid,
          'kind': aiSyncKindProfile,
          'item_key': 'profile',
          'item_text': '',
          'updated_at': stamp,
          'deleted_at': stamp,
        }, onConflict: 'org_id,user_id,kind,item_key');
      case AiProfileSyncAction.none:
        break;
    }

    // 5) Push hasil gabung (deleted_at=null). Item lama yang sudah
    // ada di server mempertahankan updated_at server-nya; item baru
    // memakai waktu antrean-naik, legacy lokal memakai sekarang.
    Future<void> pushMemory(
      String kind,
      ({List<String> items, List<String> evictedKeys}) merge,
      List<AiRemoteMemoryRow> remote,
    ) async {
      final remoteByKey = {for (final r in remote) r.key: r};
      final pendingByKey = {for (final o in opsOf(kind)) o.key: o};
      if (merge.items.isNotEmpty) {
        await client.from('user_ai_memory').upsert([
          for (final item in merge.items)
            {
              'org_id': orgId,
              'user_id': uid,
              'kind': kind,
              'item_key': item,
              'item_text': item,
              'updated_at': _memoryPushTime(
                remoteByKey[item],
                pendingByKey[item],
                now,
              ).toIso8601String(),
              'deleted_at': null,
            },
        ], onConflict: 'org_id,user_id,kind,item_key');
      }
      if (merge.evictedKeys.isNotEmpty) {
        await client.from('user_ai_memory').upsert([
          for (final key in merge.evictedKeys)
            {
              'org_id': orgId,
              'user_id': uid,
              'kind': kind,
              'item_key': key,
              'item_text': '',
              'updated_at': now.toIso8601String(),
              'deleted_at': now.toIso8601String(),
            },
        ], onConflict: 'org_id,user_id,kind,item_key');
      }
    }

    await pushMemory(aiSyncKindFact, factMerge, remoteFacts);
    await pushMemory(aiSyncKindSummary, summaryMerge, remoteSummaries);

    if (aliasMerge.items.isNotEmpty) {
      await client.from('user_merchant_aliases').upsert([
        for (final a in aliasMerge.items)
          {
            'org_id': orgId,
            'user_id': uid,
            'merchant_key': a.key,
            'category': a.category,
            'wallet_name': a.wallet,
            'use_count': a.count,
            'last_used_at': a.lastUsed.isEmpty
                ? now.toIso8601String()
                : a.lastUsed,
            'updated_at': (_parseTime(a.lastUsed) ?? now)
                .toUtc()
                .toIso8601String(),
            'deleted_at': null,
          },
      ], onConflict: 'org_id,user_id,merchant_key');
    }
    if (aliasMerge.evictedKeys.isNotEmpty) {
      await client.from('user_merchant_aliases').upsert([
        for (final key in aliasMerge.evictedKeys)
          {
            'org_id': orgId,
            'user_id': uid,
            'merchant_key': key,
            'category': null,
            'wallet_name': null,
            'use_count': 0,
            'last_used_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
            'deleted_at': now.toIso8601String(),
          },
      ], onConflict: 'org_id,user_id,merchant_key');
    }

    // 6) Bersihkan antrean snapshot awal saja; operasi yang masuk
    // selama sync tetap antre.
    await clearAiPendingOps(pending);
  } catch (_) {
    // best-effort: offline/gagal server = memori lokal tetap dipakai,
    // antrean pending tidak dibersihkan, dicoba lagi pemicu berikut.
  }
}

DateTime _memoryPushTime(
  AiRemoteMemoryRow? remote,
  AiPendingOp? pending,
  DateTime now,
) {
  if (pending != null && !pending.isDelete) return pending.at.toUtc();
  if (remote != null && remote.deletedAt == null && remote.updatedAt != null) {
    return remote.updatedAt!.toUtc();
  }
  return now;
}

void _scheduleSync() {
  _debounce?.cancel();
  _debounce = Timer(const Duration(milliseconds: 800), () {
    unawaited(syncAiMemory());
  });
}

/// Pasang pemicu sinkron sekali per proses: perubahan memori lokal
/// (debounce 800 ms, mutator beruntun jadi satu sync), login baru
/// (onAuthStateChange dengan sesi), lalu satu sync awal. Tak
/// memblokir startup; semua fail-open senyap.
void initAiMemorySync() {
  if (_initialized) return;
  _initialized = true;
  registerAiMemorySyncHandler(_scheduleSync);
  try {
    if (SupabaseConfig.isConfigured) {
      SupabaseConfig.client.auth.onAuthStateChange.listen((state) {
        if (state.session != null) _scheduleSync();
      });
    }
  } catch (_) {
    // best-effort: Supabase belum siap = pemicu login dilewati,
    // sync awal + pemicu perubahan tetap jalan.
  }
  unawaited(syncAiMemory());
}
