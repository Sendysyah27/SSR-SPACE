import 'package:ssr_space/services/entity_sync.dart';
import 'package:ssr_space/services/entity_sync_logic.dart';
import 'package:ssr_space/services/savings_goal.dart';

/// Target nabung per-workspace di prefs + sinkron cloud (P1-6).
/// Entri rusak dibuang saat baca. Cap buat [maxGoals] ditegakkan
/// layar saat menambah; store tidak memotong daftar supaya entitas
/// dari perangkat lain tidak terhapus oleh truncasi lokal.
Future<List<SavingsGoal>> loadGoals() async {
  final raw = await EntitySync.readRaw(EntityKind.goals);
  return [for (final e in raw) SavingsGoal.tryParse(e)]
      .whereType<SavingsGoal>()
      .toList();
}

Future<void> saveGoals(
  List<SavingsGoal> goals, {
  Set<String> baselineIds = const {},
}) => EntitySync.writeRaw(EntityKind.goals, [
  for (final g in goals) g.toJson(),
], baselineIds: baselineIds);
