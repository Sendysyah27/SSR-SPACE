import 'dart:io';

import 'package:ssr_space/services/backup_json.dart';
import 'package:ssr_space/services/bill_split.dart';
import 'package:ssr_space/services/debt_store.dart';
import 'package:ssr_space/services/debt_track.dart';
import 'package:ssr_space/services/export_files.dart';
import 'package:ssr_space/services/goal_store.dart';
import 'package:ssr_space/services/pg_trigger_codes.dart';
import 'package:ssr_space/services/recurring_bills.dart';
import 'package:ssr_space/services/savings_goal.dart';
import 'package:ssr_space/services/split_store.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';
import 'package:ssr_space/services/tx_outbox.dart';

/// Hasil restore: hitung jujur per baris (ok/lewat/gagal + dompet dibuat
/// + tertahan kuota + data lokal yang ikut pulih). quotaBlocked =
/// baris yang ditolak trigger QUOTA_EXCEEDED (paket Gratis penuh).
class RestoreResult {
  final int walletsCreated;
  final int ok;
  final int skipped;
  final int failed;
  final int quotaBlocked;

  /// Transaksi yang sudah ada (restore ulang) — dilewati, tidak dobel.
  final int duplicates;

  /// Baris tidak ikut karena cap restore.
  final int cappedCount;

  /// Budget yang ter-upsert.
  final int budgetsOk;

  /// Entitas lokal baru masuk (target+utang+tagihan+patungan).
  final int localAdded;

  /// Entitas lokal dilewati (sudah ada / penuh / rusak).
  final int localSkipped;

  const RestoreResult({
    required this.walletsCreated,
    required this.ok,
    required this.skipped,
    required this.failed,
    this.quotaBlocked = 0,
    this.duplicates = 0,
    this.cappedCount = 0,
    this.budgetsOk = 0,
    this.localAdded = 0,
    this.localSkipped = 0,
  });
}

/// Ambil seluruh data org + data lokal HP untuk backup. Transaksi
/// diambil berchunk [backupChunkSize] dengan [onProgress]
/// (sudahDiambil, totalDiketahui) supaya UI tidak membeku diam.
/// Berhenti di [backupExportTxCap]; total server dicatat di
/// [ParsedBackup.txTotalOnServer] agar UI jujur bila terpotong.
Future<ParsedBackup> fetchBackup(
  String orgId,
  String orgName, {
  void Function(int fetched, int total)? onProgress,
}) async {
  final c = SupabaseConfig.client;
  final wallets = await c
      .from('wallets')
      .select()
      .eq('org_id', orgId)
      .order('created_at');
  // Hitung total dulu (head count) untuk progres + kejujuran cap.
  var total = 0;
  try {
    total = await c
        .from('transactions')
        .count(CountOption.exact)
        .eq('org_id', orgId);
  } catch (_) {
    // best-effort: total tak diketahui, progres tetap jalan per chunk.
    total = 0;
  }
  final txs = <Map<String, dynamic>>[];
  while (txs.length < backupExportTxCap) {
    final want = backupChunkSize.clamp(0, backupExportTxCap - txs.length);
    final rows = await c
        .from('transactions')
        .select()
        .eq('org_id', orgId)
        .order('date')
        .order('created_at')
        .range(txs.length, txs.length + want - 1);
    final batch = List<Map<String, dynamic>>.from(rows);
    txs.addAll(batch);
    onProgress?.call(txs.length, total);
    if (batch.length < want) break;
  }
  final budgets = await c
      .from('budgets')
      .select()
      .eq('org_id', orgId)
      .order('month');
  // Data lokal satu HP: target, utang, tagihan + riwayat, patungan.
  final goals = await loadGoals();
  final debts = await loadDebts();
  final bills = await loadBills();
  final payments = await loadPayments();
  final splits = await loadSplits();
  return ParsedBackup(
    orgId: orgId,
    orgName: orgName,
    wallets: List<Map<String, dynamic>>.from(wallets),
    txs: txs,
    budgets: List<Map<String, dynamic>>.from(budgets),
    goals: [for (final g in goals) g.toJson()],
    debts: [for (final d in debts) d.toJson()],
    // walletName ikut agar restore di HP/workspace lain bisa
    // memetakan walletId lama ke dompet live per nama.
    bills: [
      for (final b in bills)
        {
          ...b.toJson(),
          'walletName': () {
            for (final w in List<Map<String, dynamic>>.from(wallets)) {
              if ((w['id'] ?? '').toString() == b.walletId) {
                return (w['name'] ?? '').toString();
              }
            }
            return '';
          }(),
        },
    ],
    billPayments: [for (final p in payments) p.toJson()],
    splits: [for (final s in splits) s.toJson()],
    txTotalOnServer: total,
  );
}

/// Simpan JSON ke Documents (izin ditolak = lempar [ExportNoPermission]).
Future<String> saveBackupFile(String fileName, String content) =>
    saveToDocuments(
      fileName: fileName,
      write: (p) async {
        final f = File(p);
        await f.writeAsString(content);
      },
    );

/// Rencana pratinjau sebelum pulihkan (tanpa tulis apa pun).
Future<RestorePlan> previewRestore(
  String orgId,
  ParsedBackup backup,
) async {
  final live = await WalletService().list(orgId);
  return planRestore(
    backupWallets: backup.wallets,
    backupTxs: backup.txs,
    liveWallets: [
      for (final w in live) {'id': w.id, 'name': w.name},
    ],
  );
}

final _uuidRe = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Id transaksi yang sudah ada di org tujuan (untuk dedup restore
/// ulang). Dicek berchunk; gagal cek = himpunan kosong dan dedup
/// jatuh ke konflik PK saat insert (tetap tidak dobel di org sama).
Future<Set<String>> _existingTxIds(String orgId, List<String> ids) async {
  final found = <String>{};
  final c = SupabaseConfig.client;
  for (var i = 0; i < ids.length; i += backupChunkSize) {
    final end = (i + backupChunkSize).clamp(0, ids.length);
    try {
      final rows = await c
          .from('transactions')
          .select('id')
          .eq('org_id', orgId)
          .inFilter('id', ids.sublist(i, end));
      for (final r in List<Map<String, dynamic>>.from(rows)) {
        found.add((r['id'] ?? '').toString());
      }
    } catch (_) {
      // best-effort: dedup cadangan via 23505 saat insert.
    }
  }
  return found;
}

/// Gabung data lokal backup ke store prefs HP ini. Idempoten per id;
/// entri rusak dilewati dan dihitung. Return (added, skipped).
Future<(int, int)> _restoreLocal(
  ParsedBackup backup,
  Map<String, String> walletNameToId,
) async {
  var added = 0;
  var skipped = 0;

  final goalsIn = [
    for (final g in backup.goals) SavingsGoal.tryParse(g),
  ].whereType<SavingsGoal>().toList();
  skipped += backup.goals.length - goalsIn.length;
  final goalsRes = mergeLocalById(
    existing: await loadGoals(),
    incoming: goalsIn,
    idOf: (g) => g.id,
    max: maxGoals,
  );
  await saveGoals(goalsRes.merged, baselineIds: {
    for (final g in goalsIn) g.id,
  });
  added += goalsRes.added;
  skipped += goalsRes.duplicates + goalsRes.overCap;

  final debtsIn = [
    for (final d in backup.debts) DebtRecord.tryParse(d),
  ].whereType<DebtRecord>().toList();
  skipped += backup.debts.length - debtsIn.length;
  final debtsRes = mergeLocalById(
    existing: await loadDebts(),
    incoming: debtsIn,
    idOf: (d) => d.id,
    max: maxDebts,
  );
  await saveDebts(debtsRes.merged, baselineIds: {
    for (final d in debtsIn) d.id,
  });
  added += debtsRes.added;
  skipped += debtsRes.duplicates + debtsRes.overCap;

  final billsIn = <RecurringBill>[];
  for (final raw in backup.bills) {
    final b = RecurringBill.tryParse(raw);
    if (b == null) continue;
    // Petakan dompet lama -> live per nama bila cocok; bila tidak,
    // walletId asal dipertahankan (tagihan tetap tampil, user bisa
    // edit dompetnya) — tidak dibuang diam-diam.
    final wname = (raw['walletName'] ?? '').toString().trim().toLowerCase();
    final liveId = walletNameToId[wname];
    billsIn.add(
      liveId != null && liveId.isNotEmpty
          ? b.copyWith(walletId: liveId)
          : b,
    );
  }
  skipped += backup.bills.length - billsIn.length;
  final billsRes = mergeLocalById(
    existing: await loadBills(),
    incoming: billsIn,
    idOf: (b) => b.id,
    max: maxBills,
  );
  await saveBills(billsRes.merged, baselineIds: {
    for (final b in billsIn) b.id,
  });
  added += billsRes.added;
  skipped += billsRes.duplicates + billsRes.overCap;

  // Riwayat bayar tagihan: kunci dedup billId|tanggal|nominal|paidAt.
  final paysIn = [
    for (final p in backup.billPayments) PaymentEntry.tryParse(p),
  ].whereType<PaymentEntry>().toList();
  skipped += backup.billPayments.length - paysIn.length;
  String payKey(PaymentEntry p) =>
      '${p.billId}|${p.date}|${p.amount}|${p.paidAt}';
  final paysRes = mergeLocalById(
    existing: await loadPayments(),
    incoming: paysIn,
    idOf: payKey,
    max: maxPayments,
  );
  await savePayments(paysRes.merged, baseline: true);
  skipped += paysRes.duplicates + paysRes.overCap;

  final splitsIn = [
    for (final s in backup.splits) SplitBill.tryParse(s),
  ].whereType<SplitBill>().toList();
  skipped += backup.splits.length - splitsIn.length;
  final splitsRes = mergeLocalById(
    existing: await loadSplits(),
    incoming: splitsIn,
    idOf: (s) => s.id,
    max: maxSplits,
  );
  await saveSplits(splitsRes.merged, baselineIds: {
    for (final s in splitsIn) s.id,
  });
  added += splitsRes.added;
  skipped += splitsRes.duplicates + splitsRes.overCap;

  return (added, skipped);
}

/// Pulihkan backup ke org aktif: buat dompet hilang, insert transaksi
/// berchunk dengan progres, upsert budget, gabung data lokal.
/// Restore ulang file yang sama tidak menggandakan transaksi
/// (id asal dicek) maupun entitas lokal (gabung per id).
/// Butuh internet untuk bagian server; hitungan jujur dilaporkan.
Future<RestoreResult> restoreBackup(
  String orgId,
  ParsedBackup backup, {
  void Function(int done, int total)? onProgress,
}) async {
  final live = await WalletService().list(orgId);
  final plan = planRestore(
    backupWallets: backup.wallets,
    backupTxs: backup.txs,
    liveWallets: [
      for (final w in live) {'id': w.id, 'name': w.name},
    ],
  );
  final nameToId = <String, String>{
    for (final w in live) w.name.trim().toLowerCase(): w.id,
  };
  var created = 0;
  var quotaBlocked = 0;
  for (final entry in plan.missingWallets.entries) {
    try {
      final id = await WalletService().create(
        orgId,
        entry.key,
        entry.value,
        currency: plan.missingWalletCurrencies[entry.key] ?? 'IDR',
      );
      nameToId[entry.key.trim().toLowerCase()] = id;
      created++;
    } on QuotaExceededException {
      // Dompet Gratis penuh: catat jujur, lanjutkan sisa rencana
      // (transaksi yang butuh dompet ini jadi skipped di bawah).
      quotaBlocked++;
    } on PostgrestException catch (e) {
      if (pgIsQuotaExceeded(e)) {
        quotaBlocked++;
      } else {
        rethrow;
      }
    }
  }

  // Dedup restore ulang: id asal yang sudah ada di org ini dilewati.
  final backupIds = [
    for (final r in plan.ready)
      if (_uuidRe.hasMatch((r['backup_id'] ?? '').toString()))
        (r['backup_id'] ?? '').toString(),
  ];
  final existingIds = await _existingTxIds(orgId, backupIds);

  var ok = 0;
  var skipped = plan.skipped;
  var failed = 0;
  var duplicates = 0;
  final payloads = <Map<String, dynamic>>[];
  final uid = SupabaseConfig.client.auth.currentUser?.id;
  for (final r in plan.ready) {
    final backupId = (r['backup_id'] ?? '').toString();
    if (existingIds.contains(backupId)) {
      duplicates++;
      continue;
    }
    final wid = nameToId[(r['wallet_name'] ?? '').toString().toLowerCase()];
    final toName = (r['to_wallet_name'] ?? '').toString();
    final toId = toName.isEmpty ? null : nameToId[toName.toLowerCase()];
    if (wid == null || wid.isEmpty) {
      skipped++;
      continue;
    }
    if ((r['type'] ?? '') == 'transfer' && (toId == null || toId.isEmpty)) {
      skipped++;
      continue;
    }
    final amount = (r['amount'] as num?)?.toDouble() ?? 0;
    if (amount <= 0) {
      failed++;
      continue;
    }
    final date = (r['date'] ?? '').toString();
    final createdAt = (r['created_at'] ?? '').toString();
    final cat = (r['category'] ?? '').toString();
    final note = (r['note'] ?? '').toString();
    final pl = txInsertPayload(
      orgId: orgId,
      type: (r['type'] ?? '').toString(),
      amount: amount,
      walletId: wid,
      toWalletId: toId,
      category: cat.isEmpty ? null : cat,
      note: note.isEmpty ? null : note,
      date: date.isEmpty ? null : date,
      createdAt: createdAt.isEmpty ? null : createdAt,
      createdBy: uid,
      title: (r['title'] ?? '').toString().isEmpty
          ? null
          : r['title'].toString(),
      tags: r['tags'] is List
          ? [for (final t in r['tags'] as List) t.toString()]
          : null,
      currency: (r['currency'] ?? '').toString().isEmpty
          ? null
          : r['currency'].toString(),
      amountOriginal: (r['amount_original'] as num?)?.toDouble(),
      amountTo: (r['amount_to'] as num?)?.toDouble(),
      fxRate: (r['fx_rate'] as num?)?.toDouble(),
      feeAmount: (r['fee_amount'] as num?)?.toDouble(),
    );
    // Pertahankan id asal (uuid) agar restore ulang ter-dedup.
    // Kode TX tidak di-mint per baris di sini (20rb RPC = lambat);
    // backfillMissingCodes mengisi bertahap tiap app start.
    if (_uuidRe.hasMatch(backupId)) pl['id'] = backupId;
    payloads.add(pl);
  }

  const chunkSize = 200;
  var done = 0;
  for (var i = 0; i < payloads.length; i += chunkSize) {
    final end = (i + chunkSize).clamp(0, payloads.length);
    final chunk = payloads.sublist(i, end);
    try {
      await SupabaseConfig.client.from('transactions').insert(chunk);
      ok += chunk.length;
    } on PostgrestException catch (e) {
      if (isMissingNewColumnError(e.code, e.message)) {
        // Server pra-migration_40: data inti masuk, field baru
        // dititipkan lokal per transaksi (tidak hilang diam-diam).
        for (final pl in chunk) {
          final id = pl['id']?.toString();
          if (id != null && id.isNotEmpty) {
            await TxNewFieldStash.stash(id, pl);
          }
        }
        try {
          await SupabaseConfig.client.from('transactions').insert([
            for (final pl in chunk) stripNewTxColumns(pl),
          ]);
          ok += chunk.length;
        } catch (_) {
          failed += chunk.length;
        }
        done += chunk.length;
        onProgress?.call(done, payloads.length);
        continue;
      }
      if (e.code == '23505' || pgIsQuotaExceeded(e)) {
        for (final pl in chunk) {
          try {
            await SupabaseConfig.client.from('transactions').insert(pl);
            ok++;
          } on PostgrestException catch (re) {
            if (re.code == '23505' && pl.containsKey('id')) {
              // Id bentrok tapi tidak ada di org ini (backup dari
              // workspace lain di server sama): coba id baru sekali.
              try {
                final retry = {...pl, 'id': const Uuid().v4()};
                await SupabaseConfig.client
                    .from('transactions')
                    .insert(retry);
                ok++;
              } on PostgrestException catch (re2) {
                if (re2.code == '23505') {
                  duplicates++;
                } else if (pgIsQuotaExceeded(re2)) {
                  quotaBlocked++;
                } else {
                  failed++;
                }
              } catch (_) {
                failed++;
              }
            } else if (re.code == '23505') {
              duplicates++;
            } else if (pgIsQuotaExceeded(re)) {
              quotaBlocked++;
            } else {
              failed++;
            }
          } catch (_) {
            failed++;
          }
        }
      } else {
        failed += chunk.length;
      }
    } catch (_) {
      failed += chunk.length;
    }
    done += chunk.length;
    onProgress?.call(done, payloads.length);
  }

  // Budget: upsert per (org, kategori, bulan) — dulu ikut backup
  // tapi tidak pernah di-restore; sekarang pulih juga.
  var budgetsOk = 0;
  final budgetRows = <Map<String, dynamic>>[
    for (final b in backup.budgets)
      if ((b['category'] ?? '').toString().isNotEmpty &&
          (b['month'] ?? '').toString().isNotEmpty &&
          ((b['limit_amount'] as num?)?.toDouble() ?? 0) > 0)
        {
          'org_id': orgId,
          'category': (b['category'] ?? '').toString(),
          'month': (b['month'] ?? '').toString(),
          'limit_amount': (b['limit_amount'] as num).toDouble(),
        },
  ];
  for (var i = 0; i < budgetRows.length; i += chunkSize) {
    final end = (i + chunkSize).clamp(0, budgetRows.length);
    try {
      await SupabaseConfig.client.from('budgets').upsert(
            budgetRows.sublist(i, end),
            onConflict: 'org_id,category,month',
          );
      budgetsOk += end - i;
    } on PostgrestException catch (e) {
      if (pgIsQuotaExceeded(e)) {
        quotaBlocked += end - i;
      } else {
        failed += end - i;
      }
    } catch (_) {
      failed += end - i;
    }
  }

  final (localAdded, localSkipped) = await _restoreLocal(backup, nameToId);

  return RestoreResult(
    walletsCreated: created,
    ok: ok,
    skipped: skipped,
    failed: failed,
    quotaBlocked: quotaBlocked,
    duplicates: duplicates,
    cappedCount: plan.cappedCount,
    budgetsOk: budgetsOk,
    localAdded: localAdded,
    localSkipped: localSkipped,
  );
}
