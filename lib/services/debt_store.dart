import 'package:ssr_space/services/debt_track.dart';
import 'package:ssr_space/services/entity_sync.dart';
import 'package:ssr_space/services/entity_sync_logic.dart';

// Penyimpanan per-workspace daftar utang-piutang + sinkron cloud
// (P1-6). Dipisah dari layar agar service notifikasi bisa pakai
// tanpa import file widget (debt_track.dart tetap murni untuk test).
// Cap buat [maxDebts] ditegakkan layar; store tidak memotong daftar
// supaya entitas perangkat lain tidak terhapus truncasi lokal.

/// Kunci prefs lama daftar utang-piutang (sebelum per-workspace).
const kDebtsKey = 'debts';

Future<List<DebtRecord>> loadDebts() async {
  final raw = await EntitySync.readRaw(EntityKind.debts);
  return [for (final e in raw) DebtRecord.tryParse(e)]
      .whereType<DebtRecord>()
      .toList();
}

Future<void> saveDebts(
  List<DebtRecord> debts, {
  Set<String> baselineIds = const {},
}) => EntitySync.writeRaw(EntityKind.debts, [
  for (final d in debts) d.toJson(),
], baselineIds: baselineIds);
