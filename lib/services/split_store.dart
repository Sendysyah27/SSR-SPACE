import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/bill_split.dart';

/// Penyimpanan prefs daftar patungan (maks [maxSplits]).
/// Dipisah dari layar agar backup bisa pakai tanpa import widget.
const kSplitsKey = 'bill_splits';

Future<List<SplitBill>> loadSplits() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(kSplitsKey);
  if (raw == null || raw.isEmpty) return [];
  try {
    final list = jsonDecode(raw) as List;
    final out = <SplitBill>[];
    for (final e in list) {
      final b = SplitBill.tryParse(e);
      if (b != null) out.add(b);
      if (out.length >= maxSplits) break;
    }
    return out;
  } catch (_) {
    // best-effort: prefs rusak = daftar kosong, sama seperti layar lama.
    return [];
  }
}

Future<void> saveSplits(List<SplitBill> splits) async {
  final capped = splits.take(maxSplits).toList();
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    kSplitsKey,
    jsonEncode([for (final s in capped) s.toJson()]),
  );
}
