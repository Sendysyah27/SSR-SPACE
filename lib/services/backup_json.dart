/// Backup JSON penuh + rencana restore. Murni Dart.
/// Format 3 (fondasi entry sheet): format 2 + field transaksi baru
/// (title/tags/currency/amount_original/amount_to/fx_rate/
/// fee_amount/updated_at) + mata uang dompet ikut restore.
/// Format 1 dan 2 tetap bisa di-restore. App lama menolak format
/// lebih baru dengan BackupInvalid('bad-version') — gagal jujur,
/// bukan membuang field baru diam-diam.
class BackupInvalid implements Exception {
  /// bad-root | bad-app | bad-version
  final String reason;
  const BackupInvalid(this.reason);
  @override
  String toString() => 'BackupInvalid($reason)';
}

/// Format backup yang ditulis versi ini.
const backupFormat = 3;

/// Maks transaksi per backup/restore. Naik dari 2.000 (P1-6): ekspor
/// dan restore berchunk dengan progres, jadi batas ini hanya rem
/// memori HP lemah. Bila tercapai, UI menyebut eksplisit berapa yang
/// tidak ikut — tidak pernah potong diam-diam.
const restoreTxCap = 20000;

/// Maks transaksi per export backup JSON = cap restore, agar backup
/// selalu bisa di-restore utuh.
const backupExportTxCap = restoreTxCap;

/// Ukuran chunk ambil/kirim transaksi (progres per chunk).
const backupChunkSize = 500;

Map<String, dynamic> buildBackup({
  required String orgId,
  required String orgName,
  required List<Map<String, dynamic>> wallets,
  required List<Map<String, dynamic>> txs,
  required List<Map<String, dynamic>> budgets,
  List<Map<String, dynamic>> goals = const [],
  List<Map<String, dynamic>> debts = const [],
  List<Map<String, dynamic>> bills = const [],
  List<Map<String, dynamic>> billPayments = const [],
  List<Map<String, dynamic>> splits = const [],
  DateTime? now,
}) =>
    {
      'app': 'ssr-space',
      'format': backupFormat,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'org': {'id': orgId, 'name': orgName},
      'wallets': wallets,
      'transactions': txs,
      'budgets': budgets,
      'local': {
        'goals': goals,
        'debts': debts,
        'bills': bills,
        'billPayments': billPayments,
        'splits': splits,
      },
    };

class ParsedBackup {
  final int format;
  final String orgId;
  final String orgName;
  final List<Map<String, dynamic>> wallets;
  final List<Map<String, dynamic>> txs;
  final List<Map<String, dynamic>> budgets;

  /// Data lokal satu HP (format 2; format 1 = kosong semua):
  /// target nabung, utang-piutang, tagihan rutin + riwayat bayar,
  /// patungan. Bentuk = toJson masing-masing store prefs.
  final List<Map<String, dynamic>> goals;
  final List<Map<String, dynamic>> debts;
  final List<Map<String, dynamic>> bills;
  final List<Map<String, dynamic>> billPayments;
  final List<Map<String, dynamic>> splits;

  /// Total transaksi di server saat ekspor bila melebihi cap
  /// (0 = tidak diketahui / tidak terpotong). Diisi fetchBackup,
  /// bukan dari file.
  final int txTotalOnServer;

  const ParsedBackup({
    this.format = backupFormat,
    required this.orgId,
    required this.orgName,
    required this.wallets,
    required this.txs,
    required this.budgets,
    this.goals = const [],
    this.debts = const [],
    this.bills = const [],
    this.billPayments = const [],
    this.splits = const [],
    this.txTotalOnServer = 0,
  });

  /// Jumlah entitas lokal yang ikut backup ini.
  int get localCount =>
      goals.length + debts.length + bills.length + splits.length;

  /// Rakit ulang jadi map file backup format terkini.
  Map<String, dynamic> toBackupMap({DateTime? now}) => buildBackup(
        orgId: orgId,
        orgName: orgName,
        wallets: wallets,
        txs: txs,
        budgets: budgets,
        goals: goals,
        debts: debts,
        bills: bills,
        billPayments: billPayments,
        splits: splits,
        now: now,
      );
}

List<Map<String, dynamic>> _mapList(dynamic v) {
  if (v is! List) throw const BackupInvalid('bad-root');
  return [
    for (final r in v)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

/// Daftar lokal toleran: absen/rusak = kosong (format 1 tak punya).
List<Map<String, dynamic>> _localList(dynamic local, String key) {
  if (local is! Map) return const [];
  final v = local[key];
  if (v is! List) return const [];
  return [
    for (final r in v)
      if (r is Map) Map<String, dynamic>.from(r),
  ];
}

/// Validasi ketat: root/app/format salah → lempar (fail-closed).
/// Format 1, 2, dan 3 diterima; format lebih baru ditolak jujur.
ParsedBackup parseBackup(dynamic raw) {
  if (raw is! Map) throw const BackupInvalid('bad-root');
  final m = Map<String, dynamic>.from(raw);
  if (m['app'] != 'ssr-space') throw const BackupInvalid('bad-app');
  final format = m['format'];
  if (format != 1 && format != 2 && format != 3) {
    throw const BackupInvalid('bad-version');
  }
  final org = m['org'];
  if (org is! Map) throw const BackupInvalid('bad-root');
  final local = m['local'];
  return ParsedBackup(
    format: format as int,
    orgId: (org['id'] ?? '').toString(),
    orgName: (org['name'] ?? '').toString(),
    wallets: _mapList(m['wallets']),
    txs: _mapList(m['transactions']),
    budgets: _mapList(m['budgets']),
    goals: _localList(local, 'goals'),
    debts: _localList(local, 'debts'),
    bills: _localList(local, 'bills'),
    billPayments: _localList(local, 'billPayments'),
    splits: _localList(local, 'splits'),
  );
}

/// Hasil gabung entitas lokal saat restore.
class LocalMergeResult<T> {
  final List<T> merged;
  final int added;

  /// Sudah ada (id sama) — restore ulang tidak menggandakan.
  final int duplicates;

  /// Tidak muat batas store (maks per jenis).
  final int overCap;
  const LocalMergeResult({
    required this.merged,
    required this.added,
    required this.duplicates,
    required this.overCap,
  });
}

/// Gabung [incoming] ke [existing] per id stabil: yang sudah ada
/// dipertahankan apa adanya (tidak ditimpa), yang baru ditambah
/// sampai [max]. Idempoten: restore file yang sama dua kali =
/// added 0 pada kali kedua.
LocalMergeResult<T> mergeLocalById<T>({
  required List<T> existing,
  required List<T> incoming,
  required String Function(T) idOf,
  required int max,
}) {
  final seen = {for (final e in existing) idOf(e)};
  final merged = [...existing];
  var added = 0;
  var duplicates = 0;
  var overCap = 0;
  for (final item in incoming) {
    final id = idOf(item);
    if (id.isEmpty || seen.contains(id)) {
      duplicates++;
      continue;
    }
    if (merged.length >= max) {
      overCap++;
      continue;
    }
    seen.add(id);
    merged.add(item);
    added++;
  }
  return LocalMergeResult(
    merged: merged,
    added: added,
    duplicates: duplicates,
    overCap: overCap,
  );
}

/// Hasil perencanaan restore (sebelum tulis apa pun). Baris selalu
/// berkunci NAMA dompet (id backup tak berlaku di sini); service
/// membuat yang hilang dulu lalu menukar nama jadi id live.
class RestorePlan {
  /// backupWalletId -> liveWalletId (yang cocok nama, case-insensitive).
  final Map<String, String> walletMap;

  /// Nama dompet hilang -> type (untuk dibuat). Key = nama asli.
  final Map<String, String> missingWallets;

  /// Nama dompet hilang -> mata uang (format 3; lama = IDR).
  final Map<String, String> missingWalletCurrencies;

  /// Baris tx siap insert: {backup_id, type, amount, wallet_name,
  /// to_wallet_name, category, note, date, created_at} + field baru
  /// format 3 bila ada (title/tags/currency/amount_original/
  /// amount_to/fx_rate/fee_amount).
  /// to_wallet_name '' = tak ada. backup_id = id transaksi asal
  /// (untuk dedup restore ulang; '' bila tak ada).
  final List<Map<String, dynamic>> ready;

  /// Baris dilewati (jenis/nominal tak valid, dompet tak dikenal,
  /// transfer tanpa tujuan).
  final int skipped;

  /// Berapa baris tidak ikut karena cap (0 = utuh).
  final int cappedCount;

  bool get capped => cappedCount > 0;

  const RestorePlan({
    required this.walletMap,
    required this.missingWallets,
    this.missingWalletCurrencies = const {},
    required this.ready,
    required this.skipped,
    required this.cappedCount,
  });
}

/// Susun rencana: cocokkan dompet per nama, strip field server
/// (code/source/hash/created_by/org), buang baris rusak, potong cap
/// dengan hitungan eksplisit. Id transaksi asal dipertahankan di
/// `backup_id` supaya restore ulang tidak menggandakan.
RestorePlan planRestore({
  required List<Map<String, dynamic>> backupWallets,
  required List<Map<String, dynamic>> backupTxs,
  required List<Map<String, dynamic>> liveWallets,
  int cap = restoreTxCap,
}) {
  final liveByName = <String, String>{
    for (final w in liveWallets)
      (w['name'] ?? '').toString().trim().toLowerCase():
          (w['id'] ?? '').toString(),
  };
  final backupName = <String, String>{};
  final backupType = <String, String>{};
  final backupCurrency = <String, String>{};
  for (final w in backupWallets) {
    final id = (w['id'] ?? '').toString();
    final name = (w['name'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty) continue;
    backupName[id] = name;
    backupType[name] = (w['type'] ?? 'cash').toString();
    final cur = (w['currency'] ?? 'IDR').toString().trim().toUpperCase();
    backupCurrency[name] = cur.isEmpty ? 'IDR' : cur;
  }
  final walletMap = <String, String>{};
  final missingWallets = <String, String>{};
  final missingWalletCurrencies = <String, String>{};
  for (final entry in backupName.entries) {
    final hit = liveByName[entry.value.toLowerCase()];
    if (hit != null && hit.isNotEmpty) {
      walletMap[entry.key] = hit;
    } else {
      missingWallets[entry.value] = backupType[entry.value] ?? 'cash';
      missingWalletCurrencies[entry.value] =
          backupCurrency[entry.value] ?? 'IDR';
    }
  }
  String? nameOf(String backupId) => backupName[backupId];
  final ready = <Map<String, dynamic>>[];
  var skipped = 0;
  var cappedCount = 0;
  for (final t in backupTxs) {
    if (ready.length >= cap) {
      cappedCount++;
      continue;
    }
    final type = (t['type'] ?? '').toString();
    if (type != 'in' && type != 'out' && type != 'transfer') {
      skipped++;
      continue;
    }
    final amount = (t['amount'] as num?)?.toDouble() ?? 0;
    if (amount <= 0) {
      skipped++;
      continue;
    }
    final wname = nameOf((t['wallet_id'] ?? '').toString());
    if (wname == null || wname.isEmpty) {
      skipped++;
      continue;
    }
    var toName = '';
    if (type == 'transfer') {
      final tn = nameOf((t['to_wallet_id'] ?? '').toString());
      if (tn == null || tn.isEmpty) {
        skipped++;
        continue;
      }
      toName = tn;
    }
    ready.add({
      'backup_id': (t['id'] ?? '').toString(),
      'type': type,
      'amount': amount,
      'wallet_name': wname,
      'to_wallet_name': toName,
      'category': (t['category'] ?? '').toString(),
      'note': (t['note'] ?? '').toString(),
      'date': (t['date'] ?? '').toString(),
      'created_at': (t['created_at'] ?? '').toString(),
      // Field baru format 3: diteruskan apa adanya bila ada,
      // tidak pernah dibuang diam-diam.
      if (t['title'] != null) 'title': t['title'].toString(),
      if (t['tags'] is List)
        'tags': [
          for (final tag in t['tags'] as List) tag.toString(),
        ],
      if (t['currency'] != null) 'currency': t['currency'].toString(),
      if (t['amount_original'] is num)
        'amount_original': (t['amount_original'] as num).toDouble(),
      if (t['amount_to'] is num)
        'amount_to': (t['amount_to'] as num).toDouble(),
      if (t['fx_rate'] is num) 'fx_rate': (t['fx_rate'] as num).toDouble(),
      if (t['fee_amount'] is num)
        'fee_amount': (t['fee_amount'] as num).toDouble(),
    });
  }
  return RestorePlan(
    walletMap: walletMap,
    missingWallets: missingWallets,
    missingWalletCurrencies: missingWalletCurrencies,
    ready: ready,
    skipped: skipped,
    cappedCount: cappedCount,
  );
}
