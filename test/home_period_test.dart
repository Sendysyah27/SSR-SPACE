import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/budget_pace.dart';
import 'package:ssr_space/services/home_period.dart';
import 'package:ssr_space/services/weekly_insight.dart';

DateTime d(int y, int m, int day, [int h = 0]) => DateTime(y, m, day, h);

/// tr() palsu (ID) untuk label — kunci yang dipakai model saja.
String tr(String key) {
  const months = {
    'm01': 'Januari',
    'm02': 'Februari',
    'm03': 'Maret',
    'm04': 'April',
    'm05': 'Mei',
    'm06': 'Juni',
    'm07': 'Juli',
    'm08': 'Agustus',
    'm09': 'September',
    'm10': 'Oktober',
    'm11': 'November',
    'm12': 'Desember',
  };
  const weekdays = {
    'wd_1': 'Senin',
    'wd_2': 'Selasa',
    'wd_3': 'Rabu',
    'wd_4': 'Kamis',
    'wd_5': 'Jumat',
    'wd_6': 'Sabtu',
    'wd_7': 'Minggu',
  };
  const fixed = {
    'beranda_today': 'Hari ini',
    'per_this_week': 'Minggu ini',
    'per_prev_day': 'kemarin',
    'per_prev_week': 'minggu lalu',
    'per_prev_month': 'bulan lalu',
    'per_prev_year': 'tahun lalu',
    'per_prev_custom': 'periode lalu',
  };
  return months[key] ?? weekdays[key] ?? fixed[key] ?? key;
}

WeeklyTx tx(int y, int m, int day, double amount, [int h = 12]) =>
    WeeklyTx(date: d(y, m, day, h), amount: amount, category: 'Belanja');

void main() {
  group('resolveHomePeriod', () {
    test('day: hari ini 00:00-24:00', () {
      final p = resolveHomePeriod('day', now: d(2026, 12, 2, 15));
      expect(p.kind, HomePeriodKind.day);
      expect(p.start, d(2026, 12, 2));
      expect(p.end, d(2026, 12, 3));
      expect(p.totalDays, 1);
      expect(p.containsToday(d(2026, 12, 2, 23)), true);
    });

    test('week: Senin-Minggu, default Senin', () {
      // 2 Des 2026 = Rabu.
      final p = resolveHomePeriod('week', now: d(2026, 12, 2));
      expect(p.start, d(2026, 11, 30));
      expect(p.end, d(2026, 12, 7));
      expect(p.totalDays, 7);
    });

    test('week: awal Minggu bila weekStart=7', () {
      final p =
          resolveHomePeriod('week', now: d(2026, 12, 2), weekStart: 7);
      expect(p.start, d(2026, 11, 29));
      expect(p.end, d(2026, 12, 6));
    });

    test('month: 1-akhir bulan, Februari kabisat 29 hari', () {
      final feb = resolveHomePeriod('month', now: d(2024, 2, 15));
      expect(feb.start, d(2024, 2, 1));
      expect(feb.end, d(2024, 3, 1));
      expect(feb.totalDays, 29);
      final dec = resolveHomePeriod('month', now: d(2026, 12, 2));
      expect(dec.totalDays, 31);
    });

    test('year: 1 Jan-31 Des, kabisat 366 hari', () {
      final p = resolveHomePeriod('year', now: d(2024, 6, 15));
      expect(p.start, d(2024, 1, 1));
      expect(p.end, d(2025, 1, 1));
      expect(p.totalDays, 366);
    });

    test('calendar: rentang tersimpan inklusif', () {
      final p = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 12, 1),
        customEnd: d(2026, 12, 7),
      );
      expect(p.kind, HomePeriodKind.custom);
      expect(p.start, d(2026, 12, 1));
      expect(p.end, d(2026, 12, 8));
      expect(p.totalDays, 7);
    });

    test('calendar: tanpa rentang jatuh ke bulan', () {
      final p = resolveHomePeriod('calendar', now: d(2026, 12, 2));
      expect(p.kind, HomePeriodKind.month);
    });

    test('calendar: akhir sebelum awal jatuh ke bulan', () {
      final p = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 12, 7),
        customEnd: d(2026, 12, 1),
      );
      expect(p.kind, HomePeriodKind.month);
    });

    test('kind tak dikenal jatuh ke bulan', () {
      final p = resolveHomePeriod('ngawur', now: d(2026, 12, 2));
      expect(p.kind, HomePeriodKind.month);
    });
  });

  group('previous + elapsed', () {
    test('previous: day/week/month/year/custom', () {
      final day = resolveHomePeriod('day', now: d(2026, 12, 2)).previous;
      expect(day.start, d(2026, 12, 1));
      expect(day.end, d(2026, 12, 2));
      final week = resolveHomePeriod('week', now: d(2026, 12, 2)).previous;
      expect(week.start, d(2026, 11, 23));
      expect(week.end, d(2026, 11, 30));
      final month = resolveHomePeriod('month', now: d(2026, 12, 2)).previous;
      expect(month.start, d(2026, 11, 1));
      expect(month.end, d(2026, 12, 1));
      final year = resolveHomePeriod('year', now: d(2026, 12, 2)).previous;
      expect(year.start, d(2025, 1, 1));
      expect(year.end, d(2026, 1, 1));
      final custom = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 12, 1),
        customEnd: d(2026, 12, 7),
      ).previous;
      expect(custom.start, d(2026, 11, 24));
      expect(custom.end, d(2026, 12, 1));
    });

    test('elapsedDays: tengah periode + sudah lewat', () {
      final week = resolveHomePeriod('week', now: d(2026, 12, 2));
      expect(week.elapsedDays(d(2026, 12, 2)), 3);
      expect(week.elapsedDays(d(2026, 12, 10)), 7);
      expect(week.elapsedDays(d(2026, 11, 29)), 0);
    });
  });

  group('label', () {
    test('label per kind', () {
      expect(
        homePeriodLabel(resolveHomePeriod('day', now: d(2026, 12, 2)), tr),
        'Hari ini',
      );
      expect(
        homePeriodLabel(resolveHomePeriod('week', now: d(2026, 12, 2)), tr),
        'Minggu ini',
      );
      expect(
        homePeriodLabel(resolveHomePeriod('month', now: d(2026, 12, 2)), tr),
        'Desember 2026',
      );
      expect(
        homePeriodLabel(resolveHomePeriod('year', now: d(2026, 12, 2)), tr),
        '2026',
      );
      expect(
        homePeriodLabel(
          resolveHomePeriod(
            'calendar',
            now: d(2026, 12, 2),
            customStart: d(2026, 12, 1),
            customEnd: d(2026, 12, 7),
          ),
          tr,
        ),
        '1–7 Des',
      );
    });

    test('shortRangeLabel: beda bulan & beda tahun', () {
      final cross = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 11, 28),
        customEnd: d(2026, 12, 3),
      );
      expect(shortRangeLabel(cross, tr), '28 Nov–3 Des');
      final years = resolveHomePeriod(
        'calendar',
        now: d(2026, 1, 5),
        customStart: d(2025, 12, 28),
        customEnd: d(2026, 1, 3),
      );
      expect(shortRangeLabel(years, tr), '28 Des 2025–3 Jan 2026');
    });

    test('prev label per kind', () {
      expect(
        homePeriodPrevLabel(
          resolveHomePeriod('day', now: d(2026, 12, 2)),
          tr,
        ),
        'kemarin',
      );
      expect(
        homePeriodPrevLabel(
          resolveHomePeriod('week', now: d(2026, 12, 2)),
          tr,
        ),
        'minggu lalu',
      );
      expect(
        homePeriodPrevLabel(
          resolveHomePeriod('year', now: d(2026, 12, 2)),
          tr,
        ),
        'tahun lalu',
      );
    });
  });

  group('periodBars', () {
    test('day: 24 bucket per jam', () {
      final p = resolveHomePeriod('day', now: d(2026, 12, 2));
      final bars = periodBars(
        txs: [tx(2026, 12, 2, 50000, 9), tx(2026, 12, 2, 25000, 9)],
        period: p,
        tr: tr,
      );
      expect(bars.length, 24);
      expect(bars[9].value, 75000);
      expect(bars[10].value, 0);
      expect(bars[9].label, '9');
    });

    test('isCurrent: bucket berjalan ditandai, periode lampau tidak', () {
      final p = resolveHomePeriod('month', now: d(2026, 12, 16));
      final bars =
          periodBars(txs: const [], period: p, tr: tr, now: d(2026, 12, 16));
      expect(bars.where((b) => b.isCurrent).length, 1);
      expect(bars[2].isCurrent, isTrue);
      final past = periodBars(
        txs: const [],
        period: p.previous,
        tr: tr,
        now: d(2026, 12, 16),
      );
      expect(past.any((b) => b.isCurrent), isFalse);
    });

    test('week: 7 bucket harian Senin-Minggu', () {
      final p = resolveHomePeriod('week', now: d(2026, 12, 2));
      final bars = periodBars(
        txs: [tx(2026, 11, 30, 10000), tx(2026, 12, 2, 20000)],
        period: p,
        tr: tr,
      );
      expect(bars.length, 7);
      expect(bars[0].label, 'Sen');
      expect(bars[0].value, 10000);
      expect(bars[2].value, 20000);
      expect(bars[2].label, 'Rab');
    });

    test('month: bucket per minggu dalam bulan', () {
      final p = resolveHomePeriod('month', now: d(2026, 12, 2));
      final bars = periodBars(
        txs: [tx(2026, 12, 1, 10000), tx(2026, 12, 8, 20000)],
        period: p,
        tr: tr,
      );
      expect(bars.length, 5);
      expect(bars[0].value, 10000);
      expect(bars[1].value, 20000);
    });

    test('year: 12 bucket bulanan', () {
      final p = resolveHomePeriod('year', now: d(2026, 12, 2));
      final bars = periodBars(
        txs: [tx(2026, 1, 5, 10000), tx(2026, 12, 2, 30000)],
        period: p,
        tr: tr,
      );
      expect(bars.length, 12);
      expect(bars[0].label, 'Jan');
      expect(bars[0].value, 10000);
      expect(bars[11].label, 'Des');
      expect(bars[11].value, 30000);
    });

    test('custom: <=2 hari per jam, <=62 hari per hari, >62 hari per bulan',
        () {
      final short = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 12, 1),
        customEnd: d(2026, 12, 2),
      );
      expect(
        periodBars(txs: const [], period: short, tr: tr).length,
        24,
      );
      final mid = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 12, 1),
        customEnd: d(2026, 12, 10),
      );
      final midBars = periodBars(
        txs: [tx(2026, 12, 3, 5000)],
        period: mid,
        tr: tr,
      );
      expect(midBars.length, 10);
      expect(midBars[2].value, 5000);
      final long = resolveHomePeriod(
        'calendar',
        now: d(2026, 12, 2),
        customStart: d(2026, 9, 15),
        customEnd: d(2026, 12, 2),
      );
      final longBars = periodBars(txs: const [], period: long, tr: tr);
      expect(longBars.length, 4);
      expect(longBars.first.label, 'Sep');
      expect(longBars.last.label, 'Des');
    });

    test('di luar periode tidak dihitung', () {
      final p = resolveHomePeriod('day', now: d(2026, 12, 2));
      final bars = periodBars(
        txs: [tx(2026, 12, 1, 99999), tx(2026, 12, 2, 1000)],
        period: p,
        tr: tr,
      );
      expect(bars.fold<double>(0, (s, b) => s + b.value), 1000);
    });
  });

  group('budgetPaceForPeriod', () {
    test('bulan identik dengan budgetPace', () {
      final period = resolveHomePeriod('month', now: d(2026, 10, 9));
      final a = budgetPace(spent: 500000, limit: 1000000, today: d(2026, 10, 9));
      final b = budgetPaceForPeriod(
        spent: 500000,
        limit: 1000000,
        period: period,
        today: d(2026, 10, 9),
      );
      expect(b.state, a.state);
      expect(b.depletedDate, a.depletedDate);
      expect(b.projected, a.projected);
    });

    test('harian: limit dibagi hari dalam bulan', () {
      // Desember 31 hari: limit 310rb -> 10rb/hari. Pakai 5rb -> aman.
      final period = resolveHomePeriod('day', now: d(2026, 12, 2));
      final p = budgetPaceForPeriod(
        spent: 5000,
        limit: 310000,
        period: period,
        today: d(2026, 12, 2),
      );
      expect(p.state, PaceState.safe);
      expect(p.projected, 5000);
      // Pakai 15rb -> jebol harian.
      final over = budgetPaceForPeriod(
        spent: 15000,
        limit: 310000,
        period: period,
        today: d(2026, 12, 2),
      );
      expect(over.state, PaceState.danger);
    });

    test('mingguan: limit * 7 / hari dalam bulan', () {
      final period = resolveHomePeriod('week', now: d(2026, 12, 2));
      // Limit 310rb -> mingguan 70rb. Belanja 3 hari pertama 30rb:
      // rata-rata 10rb/hari, proyeksi 70rb -> pas batas -> aman.
      final p = budgetPaceForPeriod(
        spent: 30000,
        limit: 310000,
        period: period,
        today: d(2026, 12, 2),
      );
      expect(p.state, PaceState.safe);
      expect(p.projected, 70000);
    });

    test('tahunan: limit * 12, tanggal habis di dalam tahun', () {
      final period = resolveHomePeriod('year', now: d(2026, 7, 1));
      final p = budgetPaceForPeriod(
        spent: 900000,
        limit: 100000,
        period: period,
        today: d(2026, 7, 1),
      );
      // Limit tahunan 1,2jt; rata-rata 900rb/182 hari ~4945/hari;
      // proyeksi ~1,8jt > 1,2jt -> waspada/bahaya, tanggal habis 2026.
      expect(p.state, isNot(PaceState.safe));
      expect(p.depletedDate, isNotNull);
      expect(p.depletedDate!.year, 2026);
    });
  });
}
