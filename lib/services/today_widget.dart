import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/budget_service.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/services/month.dart';
import 'package:ssr_space/services/saving.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/services/widget_snapshot.dart';
import 'package:ssr_space/utils/diag_log.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';

// Snapshot widget homescreen Ledger Editorial (+349).
//
// Tiga provider native (Hari Ini / Budget / Saldo) hanya membaca string
// prefs masing-masing — tanpa token, tanpa query, tanpa MethodChannel
// refresh broadcast sesudah snapshot ditulis (+366, throttle 2 dtk).
// Satu fetch gabungan menulis ketiga snapshot: transaksi bulan berjalan
// + limit budget + saldo dompet; chart 7 hari memakai transaksi bulan
// yang sama, dan hanya query rentang tambahan bila 7 hari menyeberang
// bulan. Ditulis saat Beranda dimuat, tiap transaksi tersimpan
// (manual/auto/force), budget berubah, dan saat tema/mask/bahasa/
// mata uang berubah (listener terdaftar sekali, debounce).
// Toggle mati menghapus semua snapshot.
const _kSnapshot = 'widget_snapshot';

const _allSnapshotKeys = <String>[
  _kSnapshot,
  widgetBudgetSnapshotKey,
  widgetBalanceSnapshotKey,
];

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';


/// Tema terresolve app untuk snapshot: 'dark' | 'light'.
String get _widgetTheme => themeEffective.value == 'gelap' ? 'dark' : 'light';

bool get _english => localeCode.value == 'en';

/// Penulis legacy Hari-ini (kompatibilitas pemanggil lama). Field
/// terstruktur dikosongkan; provider fallback ke text/text2 dengan aman.
/// Jalur utama +349 adalah [refreshBudgetWidgetSnapshot] (gabungan).
Future<void> refreshTodayWidget({
  required String date,
  required String text,
  String text2 = '',
}) async {
  DiagLog.write('DIAG refreshTodayWidget start');
  _ensureWidgetListeners();
  try {
    final prefs = await SharedPreferences.getInstance();
    if (!widgetToday.value) {
      await _clearAll(prefs);
      await requestWidgetRefresh();
      return;
    }
    await prefs.setString(
      _kSnapshot,
      formatSnapshot(
        date: date,
        text: text,
        text2: text2,
        masked: maskAmounts.value,
        theme: _widgetTheme,
      ),
    );
    await requestWidgetRefresh();
    DiagLog.write('DIAG refreshTodayWidget done');
  } catch (_) {
    DiagLog.write('DIAG refreshTodayWidget error');
  }
}

/// Minta provider native gambar ulang SEKARANG (+366).
/// Channel 'ssr_space/widget' sudah lama ada di MainActivity (broadcast
/// APPWIDGET_UPDATE, handler try-catch) tapi Dart tak pernah memanggil —
/// widget baru segar pada update period 30 menit, jadi install segar
/// tampak kosong. Kini dipanggil sesudah snapshot ditulis/dihapus,
/// throttle 2 dtk, fail-open total: CatatActivity (FlutterActivity
/// kedua, tanpa channel ini) melempar MissingPluginException yang
/// ditelan di sini — snapshot tetap tertulis, redraw menyusul period
/// atau saat app utama dibuka.
const _widgetChannel = MethodChannel('ssr_space/widget');
DateTime? _lastWidgetRefresh;

Future<void> requestWidgetRefresh() async {
  final now = DateTime.now();
  final last = _lastWidgetRefresh;
  if (last != null && now.difference(last) < const Duration(seconds: 2)) {
    return;
  }
  _lastWidgetRefresh = now;
  try {
    await _widgetChannel.invokeMethod<bool>('refresh');
  } catch (_) {
    // Fail-open: tanpa channel / native menolak bukan error user.
  }
}

Future<void> _clearAll(SharedPreferences prefs) async {
  for (final k in _allSnapshotKeys) {
    try {
      await prefs.remove(k);
    } catch (_) {}
  }
}

// --- Listener tema/mask/bahasa/mata uang ---------------------------------
// Terdaftar sekali pada refresh pertama. Perubahan di-debounce lalu
// snapshot ditulis ulang untuk org aktif — tanpa channel native.

bool _listenersReady = false;
Timer? _refreshDebounce;

void _ensureWidgetListeners() {
  if (_listenersReady) return;
  _listenersReady = true;
  themeEffective.addListener(_scheduleWidgetRefresh);
  maskAmounts.addListener(_scheduleWidgetRefresh);
  localeCode.addListener(_scheduleWidgetRefresh);
  currencyCode.addListener(_scheduleWidgetRefresh);
}

void _scheduleWidgetRefresh() {
  if (!widgetToday.value) return;
  _refreshDebounce?.cancel();
  _refreshDebounce = Timer(const Duration(milliseconds: 400), () {
    unawaited(refreshWidgetSnapshotsForActiveOrg().catchError((_) {}));
  });
}

/// Tulis ulang snapshot untuk workspace aktif (tema/mask berubah,
/// toggle widget baru dinyalakan). Fail-open total.
Future<void> refreshWidgetSnapshotsForActiveOrg() async {
  _ensureWidgetListeners();
  try {
    if (!widgetToday.value) return;
    final orgId = await activeOrgId();
    if (orgId.isEmpty) return;
    await refreshBudgetWidgetSnapshot(orgId);
  } catch (_) {
    DiagLog.write('DIAG refreshWidgetSnapshotsForActiveOrg error');
  }
}

// --- Fetch gabungan -------------------------------------------------------

class _WidgetFigures {
  final DateTime now;
  final String today;
  final double todayOut;
  final bool hasBudget;
  final double budgetLeft;
  final double budgetTotal;
  final bool anyOver;
  final bool hasBalance;
  final double balanceTotal;
  final int walletCount;
  final List<int> bars;

  const _WidgetFigures({
    required this.now,
    required this.today,
    required this.todayOut,
    required this.hasBudget,
    required this.budgetLeft,
    required this.budgetTotal,
    required this.anyOver,
    required this.hasBalance,
    required this.balanceTotal,
    required this.walletCount,
    required this.bars,
  });

  String get dateLabel => widgetDateLabel(now, english: _english);
  String get lamp => widgetBudgetLamp(left: budgetLeft, anyOver: anyOver);
  String get statusLabel =>
      tr(lamp == 'danger' ? 'wg_status_danger' : 'wg_status_safe');
}

/// Query angka widget sekali jalan. Null bila query inti gagal
/// (pemanggil skip, snapshot lama tidak ditimpa angka basi/palsu).
/// Saldo gagal sendiri tidak menggagalkan hari-ini/budget.
Future<_WidgetFigures?> _widgetFigures(String orgId) async {
  try {
    final now = DateTime.now();
    final today = _ymd(now);
    final month = currentMonth();
    final txs = await TransactionService().listMonth(orgId, month);
    final limits = await fetchBudgetLimits(orgId);

    var todayOut = 0.0;
    final spent = <String, double>{};
    for (final t in txs) {
      if (t.type != 'out') continue;
      if (t.date == today) todayOut += t.amount;
      if (!(t.date ?? '').startsWith(month)) continue;
      if (isSavingCategory(t.category)) continue;
      final top = topOf(t.category);
      final k = top.isEmpty ? tr('cat_other') : top;
      spent[k] = (spent[k] ?? 0) + t.amount;
    }
    var hasBudget = false;
    var left = 0.0;
    var total = 0.0;
    var anyOver = false;
    for (final b in limits) {
      if (isSavingCategory(b.category) || b.limit <= 0) continue;
      hasBudget = true;
      total += b.limit;
      final s = spent[b.category] ?? 0;
      left += b.limit - s;
      if (s > b.limit) anyOver = true;
    }

    // Chart 7 hari: pakai transaksi bulan berjalan; query rentang hanya
    // bila jendela 7 hari menyeberang ke bulan sebelumnya.
    final start7 = DateTime(now.year, now.month, now.day - 6);
    var chartTxs = txs;
    if (start7.month != now.month || start7.year != now.year) {
      try {
        chartTxs = await TransactionService().listRange(
          orgId,
          _ymd(start7),
          _ymd(DateTime(now.year, now.month, now.day + 1)),
          limit: 1000,
        );
      } catch (_) {
        chartTxs = txs; // fail-open: bar bulan lalu kosong, bukan palsu
      }
    }
    final bars = normalizeWidgetBars(
      widgetOutByDay(
        chartTxs.map(
          (t) => (date: t.date, type: t.type, amount: t.amount),
        ),
        now,
      ),
    );

    var hasBalance = false;
    var balanceTotal = 0.0;
    var walletCount = 0;
    try {
      final rows = await WalletService().balances(orgId);
      for (final b in rows) {
        balanceTotal += b.balance;
      }
      walletCount = rows.length;
      hasBalance = true;
    } catch (_) {
      // Snapshot saldo lama dibiarkan; label tanggalnya jujur.
    }

    return _WidgetFigures(
      now: now,
      today: today,
      todayOut: todayOut,
      hasBudget: hasBudget,
      budgetLeft: left,
      budgetTotal: total,
      anyOver: anyOver,
      hasBalance: hasBalance,
      balanceTotal: balanceTotal,
      walletCount: walletCount,
      bars: bars,
    );
  } catch (_) {
    return null;
  }
}

String _signedOut(double value) =>
    value > 0 ? '−${amt(value)}' : amt(value);
String _signedOutCompact(double value) =>
    value > 0 ? '−${amtCompact(value)}' : amtCompact(value);

/// Tulis ketiga snapshot dari satu fetch. Nama fungsi dipertahankan
/// (semua jalur simpan/budget existing memanggil ini).
Future<void> refreshBudgetWidgetSnapshot(String orgId) async {
  DiagLog.write('DIAG refreshBudgetWidgetSnapshot start');
  _ensureWidgetListeners();
  try {
    if (!widgetToday.value || orgId.isEmpty) return;
    final f = await _widgetFigures(orgId);
    if (f == null) return;
    final prefs = await SharedPreferences.getInstance();
    if (!widgetToday.value) {
      await _clearAll(prefs);
      await requestWidgetRefresh();
      return;
    }
    final theme = _widgetTheme;
    final masked = maskAmounts.value;
    final chartLabel = tr('wg_chart_7d');
    final todayCompact = _signedOutCompact(f.todayOut);
    final budgetCompact = f.hasBudget ? amtCompact(f.budgetLeft) : '—';
    final balanceCompact =
        f.hasBalance ? amtCompact(f.balanceTotal) : '—';

    // Hari Ini — kiri keluar hari ini, kanan saldo + budget.
    await prefs.setString(
      _kSnapshot,
      formatSnapshot(
        date: f.today,
        text: tr('wg_out_today').replaceFirst('{m}', amt(f.todayOut)),
        text2: f.hasBudget
            ? tr('wg_budget_left').replaceFirst('{m}', amt(f.budgetLeft))
            : '',
        masked: masked,
        dateLabel: f.dateLabel,
        theme: theme,
        pLabel: tr('wg_out_today_label'),
        pValue: _signedOut(f.todayOut),
        pMeta: f.hasBudget ? f.statusLabel : tr('wg_no_budget'),
        r1Label: tr('wg_balance_short'),
        r1Value: balanceCompact,
        r2Label: tr('wg_budget_short'),
        r2Value: budgetCompact,
        bars: f.bars,
        chartLabel: chartLabel,
      ),
    );

    // Budget — kiri sisa budget, kanan hari ini + saldo.
    // Tanpa budget: kunci dihapus agar provider tampilkan ajakan jujur.
    if (f.hasBudget) {
      await prefs.setString(
        widgetBudgetSnapshotKey,
        formatSnapshot(
          date: f.today,
          text: tr('wg_budget_left').replaceFirst('{m}', amt(f.budgetLeft)),
          text2: tr(f.lamp == 'danger' ? 'pace_danger' : 'pace_safe'),
          masked: masked,
          dateLabel: f.dateLabel,
          theme: theme,
          pLabel: tr('wg_budget_left_label'),
          pValue: amt(f.budgetLeft),
          pMeta: '${f.statusLabel} · ${amtCompact(f.budgetTotal)}',
          r1Label: tr('wg_today_short'),
          r1Value: todayCompact,
          r2Label: tr('wg_balance_short'),
          r2Value: balanceCompact,
          bars: f.bars,
          chartLabel: chartLabel,
        ),
      );
    } else {
      await prefs.remove(widgetBudgetSnapshotKey);
    }

    // Saldo — kiri total saldo, kanan hari ini + budget.
    if (f.hasBalance) {
      await prefs.setString(
        widgetBalanceSnapshotKey,
        formatSnapshot(
          date: f.today,
          text: '${tr('w_total')} ${amt(f.balanceTotal)}',
          text2: tr('wg_balance_meta')
              .replaceFirst('{n}', '${f.walletCount}')
              .replaceFirst('{d}', f.today),
          masked: masked,
          dateLabel: f.dateLabel,
          theme: theme,
          pLabel: tr('wg_total_balance'),
          pValue: amt(f.balanceTotal),
          pMeta: tr('wg_wallet_active')
              .replaceFirst('{n}', '${f.walletCount}'),
          r1Label: tr('wg_today_short'),
          r1Value: todayCompact,
          r2Label: tr('wg_budget_short'),
          r2Value: budgetCompact,
          bars: f.bars,
          chartLabel: chartLabel,
        ),
      );
    }
    await requestWidgetRefresh();
    DiagLog.write('DIAG refreshBudgetWidgetSnapshot done');
  } catch (_) {
    DiagLog.write('DIAG refreshBudgetWidgetSnapshot error');
  }
}

/// Kompatibilitas pemanggil lama: kini ikut fetch gabungan agar ketiga
/// widget selalu konsisten (tema/chart/metrik kanan sama).
Future<void> refreshWidgetBudgetSnapshot(String orgId) =>
    refreshBudgetWidgetSnapshot(orgId);

/// Kompatibilitas pemanggil lama: idem fetch gabungan.
Future<void> refreshWidgetBalanceSnapshot(String orgId) =>
    refreshBudgetWidgetSnapshot(orgId);

Future<void> clearTodaySnapshot() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await _clearAll(prefs);
    await requestWidgetRefresh();
  } catch (_) {}
}
