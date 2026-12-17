import 'package:ssr_space/services/weekly_insight.dart';

/// Satu sumber periode Beranda. Dart murni (tanpa Flutter/Supabase) —
/// bisa di-test tanpa backend.
///
/// Kontrak (mockup §1, keputusan Sendy 1 Des 2026 21:27 WIB): satu state
/// periode dipakai hero, pace, ring kesehatan, insight, dan daftar
/// transaksi. Ganti periode = semua blok me-refresh bersamaan.
///
/// Asumsi batch 2.83.1+303 (dipilih sesuai kontrak, bukan ditanya satu
/// per satu): minggu mulai Senin (ikut `weekStart` bila diubah user);
/// pace = limit bulanan dibagi rata per periode; insight = bucket
/// mengikuti periode; chip pembanding = vs periode sebelumnya yang
/// setara (kemarin / minggu lalu / bulan lalu / tahun lalu / periode
/// lalu). Bila Sendy minta lain, ubah di sini saja — satu tempat.
enum HomePeriodKind { day, week, month, year, custom }

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Jendela periode: [start] inklusif (tengah malam lokal),
/// [end] eksklusif.
class HomePeriod {
  final HomePeriodKind kind;
  final DateTime start;
  final DateTime end;
  const HomePeriod({
    required this.kind,
    required this.start,
    required this.end,
  });

  /// Jumlah hari dalam periode (day = 1, week = 7, month = 28..31,
  /// year = 365/366, custom = panjang rentang).
  int get totalDays => end.difference(start).inDays;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  bool containsToday([DateTime? now]) =>
      contains(_day(now ?? DateTime.now()));

  /// Hari yang sudah berjalan dalam periode: 1..totalDays (0 bila
  /// periode belum mulai, totalDays bila sudah lewat).
  int elapsedDays([DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    if (today.isBefore(start)) return 0;
    if (!today.isBefore(end)) return totalDays;
    return today.difference(start).inDays + 1;
  }

  /// Periode sebelumnya yang setara panjangnya, tepat sebelum periode
  /// ini (day: kemarin; week: minggu lalu; month: bulan lalu; year:
  /// tahun lalu; custom: rentang sebelumnya sama panjang).
  HomePeriod get previous {
    switch (kind) {
      case HomePeriodKind.day:
        return HomePeriod(
          kind: kind,
          start: start.subtract(const Duration(days: 1)),
          end: start,
        );
      case HomePeriodKind.week:
        return HomePeriod(
          kind: kind,
          start: start.subtract(const Duration(days: 7)),
          end: start,
        );
      case HomePeriodKind.month:
        final prev = DateTime(start.year, start.month - 1, 1);
        return HomePeriod(kind: kind, start: prev, end: start);
      case HomePeriodKind.year:
        final prev = DateTime(start.year - 1, 1, 1);
        return HomePeriod(kind: kind, start: prev, end: start);
      case HomePeriodKind.custom:
        final len = totalDays;
        return HomePeriod(
          kind: kind,
          start: start.subtract(Duration(days: len)),
          end: start,
        );
    }
  }

  /// Batas tanggal untuk query Supabase (`date >= start`, `date < end`).
  String get startYmd => _ymd(start);
  String get endYmd => _ymd(end);

  @override
  bool operator ==(Object other) =>
      other is HomePeriod &&
      kind == other.kind &&
      start == other.start &&
      end == other.end;

  @override
  int get hashCode => Object.hash(kind, start, end);
}

/// Selesaikan periode aktif dari kode pill (`homePeriod`).
/// `weekStart`: 1 = Senin (default), 7 = Minggu.
/// `customStart`/`customEnd`: rentang kustom tersimpan (tanggal saja,
/// inklusif); bila tak ada / tak valid, Calendar jatuh ke bulan.
HomePeriod resolveHomePeriod(
  String kind, {
  DateTime? now,
  int weekStart = 1,
  DateTime? customStart,
  DateTime? customEnd,
}) {
  final today = _day(now ?? DateTime.now());
  switch (kind) {
    case 'day':
      return HomePeriod(
        kind: HomePeriodKind.day,
        start: today,
        end: today.add(const Duration(days: 1)),
      );
    case 'week':
      final mon = weekMonday(today, weekStart);
      return HomePeriod(
        kind: HomePeriodKind.week,
        start: mon,
        end: mon.add(const Duration(days: 7)),
      );
    case 'year':
      return HomePeriod(
        kind: HomePeriodKind.year,
        start: DateTime(today.year, 1, 1),
        end: DateTime(today.year + 1, 1, 1),
      );
    case 'calendar':
      if (customStart != null && customEnd != null) {
        final s = _day(customStart);
        final e = _day(customEnd);
        if (!e.isBefore(s)) {
          return HomePeriod(
            kind: HomePeriodKind.custom,
            start: s,
            end: e.add(const Duration(days: 1)),
          );
        }
      }
      // Jatuh ke bulan bila belum ada rentang tersimpan.
      return HomePeriod(
        kind: HomePeriodKind.month,
        start: DateTime(today.year, today.month, 1),
        end: DateTime(today.year, today.month + 1, 1),
      );
    case 'month':
    default:
      return HomePeriod(
        kind: HomePeriodKind.month,
        start: DateTime(today.year, today.month, 1),
        end: DateTime(today.year, today.month + 1, 1),
      );
  }
}

/// Selesaikan periode dari anchor (dipakai navigator prev/next):
/// jangkar tanggal di dalam periode yang dituju.
HomePeriod resolveHomePeriodAt(
  String kind,
  DateTime anchor, {
  int weekStart = 1,
  DateTime? customStart,
  DateTime? customEnd,
}) =>
    resolveHomePeriod(
      kind,
      now: anchor,
      weekStart: weekStart,
      customStart: customStart,
      customEnd: customEnd,
    );

/// Nama bulan singkat 3 huruf dari kunci `m01`..`m12`
/// ("Desember" -> "Des", "December" -> "Dec").
String shortMonthName(int month, String Function(String) tr) {
  final key = 'm${month.toString().padLeft(2, '0')}';
  final name = tr(key);
  return name.length <= 3 ? name : name.substring(0, 3);
}

/// Label periode untuk hero / judul kartu ("Hari ini", "Minggu ini",
/// "Desember 2026", "2026", "1–7 Des").
String homePeriodLabel(HomePeriod p, String Function(String) tr) {
  switch (p.kind) {
    case HomePeriodKind.day:
      return tr('beranda_today');
    case HomePeriodKind.week:
      return tr('per_this_week');
    case HomePeriodKind.month:
      return '${tr('m${p.start.month.toString().padLeft(2, '0')}')} '
          '${p.start.year}';
    case HomePeriodKind.year:
      return '${p.start.year}';
    case HomePeriodKind.custom:
      return shortRangeLabel(p, tr);
  }
}

/// Label rentang singkat ("1–7 Des", "28 Nov–3 Des",
/// "28 Des 2025–3 Jan 2026").
String shortRangeLabel(HomePeriod p, String Function(String) tr) {
  final s = p.start;
  final e = p.end.subtract(const Duration(days: 1));
  final sm = shortMonthName(s.month, tr);
  final em = shortMonthName(e.month, tr);
  if (s.year == e.year && s.month == e.month) {
    return '${s.day}–${e.day} $sm';
  }
  if (s.year == e.year) {
    return '${s.day} $sm–${e.day} $em';
  }
  return '${s.day} $sm ${s.year}–${e.day} $em ${e.year}';
}

/// Label pembanding untuk chip delta kesehatan ("kemarin",
/// "minggu lalu", "bulan lalu", "tahun lalu", "periode lalu").
String homePeriodPrevLabel(HomePeriod p, String Function(String) tr) {
  switch (p.kind) {
    case HomePeriodKind.day:
      return tr('per_prev_day');
    case HomePeriodKind.week:
      return tr('per_prev_week');
    case HomePeriodKind.month:
      return tr('per_prev_month');
    case HomePeriodKind.year:
      return tr('per_prev_year');
    case HomePeriodKind.custom:
      return tr('per_prev_custom');
  }
}

/// Faktor skala limit bulanan ke periode (pace/health): harian 1/dim,
/// mingguan 7/dim, bulanan 1, tahunan 12, kustom hari-rentang/dim.
/// `dim` = hari dalam bulan tempat periode dimulai.
double monthlyLimitFactor(HomePeriod p) {
  final dim = DateTime(p.start.year, p.start.month + 1, 0).day;
  switch (p.kind) {
    case HomePeriodKind.day:
      return 1 / dim;
    case HomePeriodKind.week:
      return 7 / dim;
    case HomePeriodKind.month:
      return 1;
    case HomePeriodKind.year:
      return 12;
    case HomePeriodKind.custom:
      return p.totalDays / dim;
  }
}

/// Satu batang insight: label sumbu + total belanja bucket itu.
class PeriodBar {
  final String label;
  final double value;

  /// True bila bucket ini memuat hari/jam berjalan (periode aktif
  /// yang sedang berjalan) — grafik menyorot batang ini.
  final bool isCurrent;
  const PeriodBar({
    required this.label,
    required this.value,
    this.isCurrent = false,
  });
}

/// Bucket belanja (out, non-tabungan — pemanggil menyaring) per periode.
/// Day: 24 bucket per jam. Week: 7 bucket harian. Month: bucket per
/// minggu (label nomor minggu dalam bulan). Year: 12 bucket bulanan.
/// Custom: otomatis dari panjang rentang (<=2 hari: per jam; <=62 hari:
/// per hari; selebihnya: per bulan kalender).
List<PeriodBar> periodBars({
  required List<WeeklyTx> txs,
  required HomePeriod period,
  required String Function(String) tr,
  DateTime? now,
}) {
  List<PeriodBar> build(
    int count,
    int Function(DateTime d) index,
    String Function(int i) label,
  ) {
    final sums = List<double>.filled(count, 0);
    for (final t in txs) {
      final d = DateTime(t.date.year, t.date.month, t.date.day);
      if (!period.contains(d)) continue;
      final i = index(t.date);
      if (i < 0 || i >= count) continue;
      sums[i] += t.amount;
    }
    final at = now ?? DateTime.now();
    final cur = period.containsToday(at) ? index(at) : -1;
    return [
      for (var i = 0; i < count; i++)
        PeriodBar(label: label(i), value: sums[i], isCurrent: i == cur),
    ];
  }

  String wdShort(int weekday) {
    final name = tr('wd_$weekday');
    return name.length <= 3 ? name : name.substring(0, 3);
  }

  switch (period.kind) {
    case HomePeriodKind.day:
      return build(24, (d) => d.hour, (i) => '$i');
    case HomePeriodKind.week:
      // Senin..Minggu (weekday 1..7) mengikuti start periode.
      return build(
        7,
        (d) => d.difference(period.start).inDays,
        (i) => wdShort(period.start.add(Duration(days: i)).weekday),
      );
    case HomePeriodKind.month:
      final weeks = (period.totalDays / 7).ceil();
      return build(
        weeks,
        (d) => (d.day - 1) ~/ 7,
        (i) => '${i + 1}',
      );
    case HomePeriodKind.year:
      return build(
        12,
        (d) => d.month - 1,
        (i) => shortMonthName(i + 1, tr),
      );
    case HomePeriodKind.custom:
      final days = period.totalDays;
      if (days <= 2) {
        return build(24, (d) => d.hour, (i) => '$i');
      }
      if (days <= 62) {
        final spansMonths = period.start.month !=
            period.end
                .subtract(const Duration(days: 1))
                .month;
        return build(
          days,
          (d) => d.difference(period.start).inDays,
          (i) {
            final day = period.start.add(Duration(days: i));
            return spansMonths
                ? '${day.day} ${shortMonthName(day.month, tr)}'
                : '${day.day}';
          },
        );
      }
      // >62 hari: bucket per bulan kalender yang dilewati rentang.
      final months = <DateTime>[];
      var cur = DateTime(period.start.year, period.start.month, 1);
      final last =
          period.end.subtract(const Duration(days: 1));
      while (!cur.isAfter(DateTime(last.year, last.month, 1))) {
        months.add(cur);
        cur = DateTime(cur.year, cur.month + 1, 1);
      }
      return build(
        months.length,
        (d) => (d.year - months.first.year) * 12 + d.month - months.first.month,
        (i) => shortMonthName(months[i].month, tr),
      );
  }
}
