import 'package:ssr_space/services/bill_split.dart';
import 'package:ssr_space/services/entity_sync.dart';
import 'package:ssr_space/services/entity_sync_logic.dart';

/// Penyimpanan per-workspace daftar patungan + sinkron cloud (P1-6).
/// Dipisah dari layar agar backup bisa pakai tanpa import widget.
/// Cap buat [maxSplits] ditegakkan layar; store tidak memotong
/// daftar supaya entitas perangkat lain tidak terhapus truncasi.
const kSplitsKey = 'bill_splits';

Future<List<SplitBill>> loadSplits() async {
  final raw = await EntitySync.readRaw(EntityKind.splits);
  return [for (final e in raw) SplitBill.tryParse(e)]
      .whereType<SplitBill>()
      .toList();
}

Future<void> saveSplits(
  List<SplitBill> splits, {
  Set<String> baselineIds = const {},
}) => EntitySync.writeRaw(EntityKind.splits, [
  for (final s in splits) s.toJson(),
], baselineIds: baselineIds);
