import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/dashboard_cards.dart';

void main() {
  test('default 14 kartu berurutan (5 dashboard + 9 susun)', () {
    expect(kDashboardDefault, [
      'budget',
      'fitur',
      'utang',
      'allowance',
      'networth',
      'streak',
      'health',
      'pace',
      'nudge',
      'insight',
      'dream',
      'level',
      'calm',
      'reminder',
    ]);
  });

  test('parse rusak jatuh ke default', () {
    expect(parseDashboardOrder(null), kDashboardDefault);
    expect(parseDashboardOrder('ngawur'), kDashboardDefault);
    expect(parseDashboardOrder(['fitur', 'asing', 'budget']), [
      'fitur',
      'budget',
      'utang',
      'allowance',
      'networth',
      'streak',
      'health',
      'pace',
      'nudge',
      'insight',
      'dream',
      'level',
      'calm',
      'reminder',
    ]);
    expect(parseDashboardOrder([]), kDashboardDefault);
  });

  test('order lama tanpa allowance dilengkapi di belakang', () {
    expect(parseDashboardOrder(['utang', 'budget', 'fitur']), [
      'utang',
      'budget',
      'fitur',
      'allowance',
      'networth',
      'streak',
      'health',
      'pace',
      'nudge',
      'insight',
      'dream',
      'level',
      'calm',
      'reminder',
    ]);
  });

  test('order lama tanpa networth dilengkapi di belakang', () {
    expect(parseDashboardOrder(['utang', 'budget', 'fitur', 'allowance']), [
      'utang',
      'budget',
      'fitur',
      'allowance',
      'networth',
      'streak',
      'health',
      'pace',
      'nudge',
      'insight',
      'dream',
      'level',
      'calm',
      'reminder',
    ]);
  });

  test('order lama 5 kartu dilengkapi 9 kartu susun di belakang', () {
    expect(
      parseDashboardOrder([
        'budget',
        'fitur',
        'utang',
        'allowance',
        'networth',
      ]),
      kDashboardDefault,
    );
  });

  test('round-trip via stringList prefs', () {
    final order = [
      'reminder',
      'streak',
      'budget',
      'fitur',
      'utang',
      'allowance',
      'networth',
      'health',
      'pace',
      'nudge',
      'insight',
      'dream',
      'level',
      'calm',
    ];
    expect(parseDashboardOrder(List.of(order)), order);
  });

  test('geser naik-turun + jepit batas', () {
    expect(moveDashboardCard(['a', 'b', 'c'], 'b', -1), ['b', 'a', 'c']);
    expect(moveDashboardCard(['a', 'b', 'c'], 'b', 1), ['a', 'c', 'b']);
    expect(moveDashboardCard(['a', 'b'], 'a', -1), ['a', 'b']);
    expect(moveDashboardCard(['a', 'b'], 'b', 1), ['a', 'b']);
    expect(moveDashboardCard(['a'], 'asing', 1), ['a']);
  });

  test('geser kartu susun baru (streak/health) ikut aturan sama', () {
    expect(moveDashboardCard(['streak', 'health', 'pace'], 'health', -1), [
      'health',
      'streak',
      'pace',
    ]);
    expect(moveDashboardCard(['streak', 'health', 'pace'], 'pace', 1), [
      'streak',
      'health',
      'pace',
    ]);
  });

  test('sembunyi tampilkan', () {
    expect(isDashboardHidden({'fitur'}, 'fitur'), isTrue);
    expect(isDashboardHidden({'fitur'}, 'budget'), isFalse);
    expect(isDashboardHidden({'streak'}, 'streak'), isTrue);
    expect(isDashboardHidden({'streak'}, 'health'), isFalse);
  });

  test('lampu: hijau emas merah', () {
    expect(budgetLight(spent: 30, limit: 100, warnPct: 80), 'green');
    expect(budgetLight(spent: 85, limit: 100, warnPct: 80), 'gold');
    expect(budgetLight(spent: 100, limit: 100, warnPct: 80), 'red');
    expect(budgetLight(spent: 150, limit: 100, warnPct: 80), 'red');
    expect(budgetLight(spent: 0, limit: 0, warnPct: 80), 'green');
  });

  test('ymdOf format YYYY-MM-DD', () {
    expect(ymdOf(DateTime(2026, 1, 5)), '2026-01-05');
    expect(ymdOf(DateTime(2026, 12, 31)), '2026-12-31');
  });

  test('isYesterdayYmd: kemarin saja yang true', () {
    final now = DateTime(2026, 12, 1, 10, 30);
    expect(isYesterdayYmd('2026-11-30', now), isTrue);
    expect(isYesterdayYmd('2026-12-01', now), isFalse);
    expect(isYesterdayYmd('2026-11-29', now), isFalse);
    expect(isYesterdayYmd(null, now), isFalse);
    expect(isYesterdayYmd('', now), isFalse);
  });

  test('isYesterdayYmd: lintas batas bulan dan tahun', () {
    expect(isYesterdayYmd('2026-02-28', DateTime(2026, 3, 1, 8)), isTrue);
    expect(isYesterdayYmd('2025-12-31', DateTime(2026, 1, 1, 8)), isTrue);
    expect(isYesterdayYmd('2026-02-27', DateTime(2026, 3, 1, 8)), isFalse);
  });

  test('default ramping: 6 kartu inti tampil, sisanya opt-in', () {
    expect(kDashboardDefaultVisible, [
      'budget',
      'allowance',
      'networth',
      'pace',
      'dream',
      'reminder',
    ]);
    final hidden = defaultDashboardHidden();
    expect(hidden.length, 8);
    expect(hidden, containsAll(['fitur', 'utang', 'streak', 'health',
      'nudge', 'insight', 'level', 'calm']));
    for (final id in kDashboardDefaultVisible) {
      expect(hidden.contains(id), isFalse, reason: id);
    }
  });

  test('resolveDashboardHidden: belum atur = ramping, sudah atur dihormati', () {
    expect(
      resolveDashboardHidden(rawOrder: null, rawHidden: null),
      defaultDashboardHidden(),
    );
    // Sudah pernah menyusun (order tersimpan) tanpa menyembunyikan:
    // tidak di-reset ke default ramping.
    expect(
      resolveDashboardHidden(rawOrder: kDashboardDefault, rawHidden: []),
      isEmpty,
    );
    expect(
      resolveDashboardHidden(rawOrder: null, rawHidden: ['fitur', 'asing']),
      {'fitur'},
    );
  });
}
