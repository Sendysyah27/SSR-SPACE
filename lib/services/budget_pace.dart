import 'package:ssr_space/services/home_period.dart';

/// Pace budget per kategori. Dart murni, offline-first.
///
/// Aman: laju aman sampai akhir bulan. Waspada: proyeksi habis sebelum
/// akhir bulan tapi masih >7 hari. Bahaya: sudah jebol atau diproyeksi
/// habis dalam 7 hari ke depan. Kategori tabungan dikecualikan
/// (pemanggil menyaring, itu target terkumpul bukan batas pakai).
enum PaceState { safe, warn, danger }

class BudgetPace {
  final PaceState state;
  final DateTime? depletedDate;
  final double dailyAvg;
  final double projected;
  const BudgetPace({
    required this.state,
    required this.depletedDate,
    required this.dailyAvg,
    required this.projected,
  });
}

/// Inti hitung pace untuk jendela apa pun: [elapsed] = hari yang sudah
/// berjalan (1..[total]), [total] = panjang jendela dalam hari,
/// [start] = hari pertama jendela, [asOf] = hari acuan ("hari ini").
BudgetPace _pace({
  required double spent,
  required double limit,
  required int elapsed,
  required int total,
  required DateTime start,
  required DateTime asOf,
}) {
  final e = elapsed.clamp(1, total);
  if (limit <= 0) {
    return const BudgetPace(
      state: PaceState.safe,
      depletedDate: null,
      dailyAvg: 0,
      projected: 0,
    );
  }
  if (spent >= limit) {
    final avg = spent / e;
    return BudgetPace(
      state: PaceState.danger,
      depletedDate: DateTime(asOf.year, asOf.month, asOf.day),
      dailyAvg: avg,
      projected: avg * total,
    );
  }
  final avg = spent / e;
  final projected = avg * total;
  if (avg <= 0 || projected <= limit) {
    return BudgetPace(
      state: PaceState.safe,
      depletedDate: null,
      dailyAvg: avg,
      projected: projected,
    );
  }
  final daysNeeded = (limit / avg).ceil().clamp(1, total);
  final date = start.add(Duration(days: daysNeeded - 1));
  final daysToDeplete = daysNeeded - e;
  final state = daysToDeplete <= 7 ? PaceState.danger : PaceState.warn;
  return BudgetPace(
    state: state,
    depletedDate: date,
    dailyAvg: avg,
    projected: projected,
  );
}

BudgetPace budgetPace({
  required double spent,
  required double limit,
  required DateTime today,
}) {
  final dim = DateTime(today.year, today.month + 1, 0).day;
  final elapsed = today.day.clamp(1, dim);
  return _pace(
    spent: spent,
    limit: limit,
    elapsed: elapsed,
    total: dim,
    start: DateTime(today.year, today.month, 1),
    asOf: today,
  );
}

/// Pace untuk periode Beranda (batch 2.83.1+303): limit bulanan yang
/// disimpan di budget diskalakan ke periode — harian = limit / hari
/// dalam bulan, mingguan = limit * 7 / hari, bulanan = limit, tahunan =
/// limit * 12, kustom = limit * hari-rentang / hari-dalam-bulan-awal.
/// Proyeksi & tanggal habis dihitung terhadap jendela periode, bukan
/// bulan kalender. Perilaku bulan identik dengan [budgetPace].
BudgetPace budgetPaceForPeriod({
  required double spent,
  required double limit,
  required HomePeriod period,
  required DateTime today,
}) {
  return _pace(
    spent: spent,
    limit: limit * monthlyLimitFactor(period),
    elapsed: period.elapsedDays(today),
    total: period.totalDays,
    start: period.start,
    asOf: today,
  );
}
