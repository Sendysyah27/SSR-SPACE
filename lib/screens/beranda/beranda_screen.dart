import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/screens/lainnya/ai_chat_screen.dart';
import 'package:ssr_space/utils/datetime.dart';
import 'package:ssr_space/services/budget_pace.dart';
import 'package:ssr_space/services/budget_service.dart';
import 'package:ssr_space/services/calm_streak.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/services/dashboard_cards.dart';
import 'package:ssr_space/services/allowance.dart';
import 'package:ssr_space/services/debt_track.dart';
import 'package:ssr_space/services/networth.dart';
import 'package:ssr_space/services/wallet_composition.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/services/health_score.dart';
import 'package:ssr_space/services/home_period.dart';
import 'package:ssr_space/services/month.dart';
import 'package:ssr_space/services/month_figures.dart';
import 'package:ssr_space/services/saving.dart';
import 'package:ssr_space/services/weekly_insight.dart';
import 'package:ssr_space/services/savings_goal.dart';
import 'package:ssr_space/services/goal_forecast.dart';
import 'package:ssr_space/services/goal_store.dart';
import 'package:ssr_space/services/game_badges.dart';
import 'package:ssr_space/services/game_level.dart';
import 'package:ssr_space/services/gamification_service.dart';
import 'package:ssr_space/screens/dompet/wallets_screen.dart';
import 'package:ssr_space/screens/lainnya/arcade_screen.dart';
import 'package:ssr_space/screens/lainnya/bill_splits_screen.dart';
import 'package:ssr_space/services/debt_store.dart';
import 'package:ssr_space/screens/lainnya/debts_screen.dart';
import 'package:ssr_space/screens/lainnya/goals_screen.dart';
import 'package:ssr_space/screens/lainnya/nfc_cards_screen.dart';
import 'package:ssr_space/screens/lainnya/net_worth_screen.dart';
import 'package:ssr_space/screens/lainnya/notif_settings_screen.dart';
import 'package:ssr_space/screens/lainnya/recurring_bills_screen.dart';
import 'package:ssr_space/screens/lainnya/settings_screen.dart';
import 'package:ssr_space/screens/lainnya/subscriptions_screen.dart';
import 'package:ssr_space/services/due_reminder.dart';
import 'package:ssr_space/services/recurring_bills.dart';
import 'package:ssr_space/services/today_widget.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/tx_day_group.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/utils/diag_log.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/models/wallet_balance.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/screens/budget/budgets_screen.dart';
import 'package:ssr_space/screens/transaksi/transactions_screen.dart';
import 'package:ssr_space/widgets/day_header.dart';
import 'package:ssr_space/widgets/mask_toggle.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/theme/glass.dart';
import 'package:ssr_space/widgets/drib_card.dart';
import 'package:ssr_space/widgets/skeletons.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';
import 'package:ssr_space/widgets/state_views.dart';
import 'package:ssr_space/widgets/tx_input_sheet.dart';
import 'package:ssr_space/widgets/status_chip.dart';
import 'package:ssr_space/widgets/tx_row.dart';
import 'package:ssr_space/widgets/tx_detail_sheet.dart';
import 'package:ssr_space/theme/tokens.dart';
import 'package:ssr_space/widgets/premium/premium_section_header.dart';
import 'package:ssr_space/widgets/tx_type_selector.dart';

/// Cache memori TTL 60 dtk untuk limit budget bulan berjalan — pola
/// [WalletCache]. Beranda satu-satunya pemakai; diisi sesudah fetch,
/// dilewati bila _load(force:true) (simpan/edit/hapus, burst realtime).
class _BudgetLimitsCache {
  static List<Budget>? _cached;
  static String? _orgId;
  static DateTime? _at;
  static const _ttl = Duration(seconds: 60);

  static List<Budget>? peek(String orgId) {
    if (_orgId != orgId || _cached == null || _at == null) return null;
    if (DateTime.now().difference(_at!) > _ttl) return null;
    return _cached;
  }

  static void store(String orgId, List<Budget> v) {
    _orgId = orgId;
    _cached = List.of(v);
    _at = DateTime.now();
  }
}

/// Cache memori TTL 60 dtk untuk status gamifikasi server — pola
/// [WalletCache]. Null (RPC belum ada/offline) TIDAK di-cache: fallback
/// lokal yang menghitung ulang tiap load lebih jujur daripada null basi.
class _GamificationCache {
  static GamificationStatus? _cached;
  static String? _orgId;
  static DateTime? _at;
  static const _ttl = Duration(seconds: 60);

  static GamificationStatus? peek(String orgId) {
    if (_orgId != orgId || _cached == null || _at == null) return null;
    if (DateTime.now().difference(_at!) > _ttl) return null;
    return _cached;
  }

  static void store(String orgId, GamificationStatus v) {
    _orgId = orgId;
    _cached = v;
    _at = DateTime.now();
  }
}

/// Agregat sebulan: RPC month_mix dulu, fallback listMonth bila RPC
/// gagal (paritas perilaku _load lama). Dipakai F1 agar kedua jalur
/// bisa jalan paralel di Future.wait.
Future<MonthFigures> _monthFigures(String orgId, String month) async {
  try {
    final mix = await TransactionService().monthMix(orgId, month);
    return foldMonthMix(
      mix.rows,
      otherLabel: tr('cat_other'),
      totalN: mix.totalN,
    );
  } catch (_) {
    final full = await TransactionService().listMonth(orgId, month);
    return foldMonthMix(
      mixRowsFromTx([
        for (final t in full)
          {'type': t.type, 'category': t.category, 'amount': t.amount},
      ]),
      otherLabel: tr('cat_other'),
      totalN: full.length,
    );
  }
}

/// Agregat rentang (pill day/week/year/custom): lipat dari listRange
/// (maks 500 baris — month_mix RPC hanya paham bulan). Bila baris
/// mentok di limit, angka hero = batas bawah, bukan eksak (pemanggil
/// menandai figTruncated supaya label jujur "500+").
Future<MonthFigures> _rangeFigures(String orgId, HomePeriod period) async {
  final rows = await TransactionService().listRange(
    orgId,
    period.startYmd,
    period.endYmd,
    limit: 500,
  );
  return foldMonthMix(
    mixRowsFromTx([
      for (final t in rows)
        {'type': t.type, 'category': t.category, 'amount': t.amount},
    ]),
    otherLabel: tr('cat_other'),
    totalN: rows.length,
  );
}

/// Dompet + saldo: [WalletCache.peek] dulu; bila miss, fetch list +
/// balances paralel lalu isi cache (store sebelumnya hanya dipanggil
/// form catat — Beranda kini ikut mengisi).
Future<({List<Wallet> ws, Map<String, double> bals})> _walletSnapshot(
  String orgId,
  CachedWallets? peeked,
) async {
  if (peeked != null) {
    return (ws: peeked.wallets, bals: peeked.balances);
  }
  final r = await Future.wait([
    WalletService().list(orgId),
    WalletService().balances(orgId),
  ]);
  final ws = r[0] as List<Wallet>;
  final bals = r[1] as List<WalletBalance>;
  final map = {for (final b in bals) b.walletId: b.balance};
  WalletCache.store(orgId, ws, map);
  return (ws: ws, bals: map);
}

/// Limit budget bulan berjalan dengan cache memori (lihat
/// [_BudgetLimitsCache]). Null = fetch gagal (pemanggil fail-open).
Future<List<Budget>?> _budgetLimitsCached(
  String orgId,
  List<Budget>? peeked,
) async {
  if (peeked != null) return peeked;
  try {
    final v = await fetchBudgetLimits(orgId);
    _BudgetLimitsCache.store(orgId, v);
    return v;
  } catch (_) {
    return null;
  }
}

/// Status gamifikasi dengan cache memori (lihat [_GamificationCache]).
Future<GamificationStatus?> _gamificationCached(
  String orgId,
  GamificationStatus? peeked,
) async {
  if (peeked != null) return peeked;
  final s = await fetchGamification(orgId);
  if (s != null) _GamificationCache.store(orgId, s);
  return s;
}

/// Gradient hero kartu saldo sesuai [cardTheme] — pemetaan sama dengan
/// BalanceCard._gradientFor (widget restyle itu tak dipakai layar mana
/// pun; hero Beranda kini jadi konsumen tema ini). Teks di atasnya
/// selalu DribTokens.onNavy.
LinearGradient _heroGradient(String themeId) {
  if (themeId == 'ocean') return DribTokens.oceanDeep;
  if (themeId == 'midnight') return DribTokens.midnightBlue;
  if (themeId == 'steel') return DribTokens.steelBlue;
  return DribTokens.balanceGradient;
}

class BerandaScreen extends StatefulWidget {
  final VoidCallback? onCatat;
  final VoidCallback? onBudget;
  final VoidCallback? onLaporan;
  final VoidCallback? onProfil;
  final VoidCallback? onMangAi;

  const BerandaScreen({
    super.key,
    this.onCatat,
    this.onBudget,
    this.onLaporan,
    this.onProfil,
    this.onMangAi,
  });

  @override
  State<BerandaScreen> createState() => BerandaScreenState();
}

class BerandaScreenState extends State<BerandaScreen> {
  String month = currentMonth();
  String orgName = '-';
  List<SaasTransaction> items = [];
  // Angka hero eksak via RPC (tak tergantung halaman display).
  double figIn = 0;
  double figOut = 0;
  int figN = 0;
  /// Nama dompet per id untuk badge baris poster; diisi dari snapshot
  /// wallet saat _load, kosong sampai snapshot pertama tiba.
  Map<String, String> walletNameById = {};
  List<RecurringBill> billsDue = [];
  /// Tagihan rutin aktif terdekat (maks 5) untuk seksi Pengingat -
  /// dihitung di _load dari allBills memakai daysUntilDue
  /// (due_reminder.dart). Nol query baru.
  List<RecurringBill> upcomingBills = [];
  bool loading = true;

  /// Refresh latar (F3): konten lama tetap tampil + indikator kecil
  /// "Memperbarui…" di atasnya; skeleton hanya bila belum ada data.
  bool refreshing = false;

  /// Generation counter (F4): hasil _load lama diabaikan bila _load
  /// yang lebih baru sudah dimulai (bolak-balik tab cepat).
  int _loadGen = 0;

  /// Kartu gagal dimuat di load terakhir padahal datanya kosong
  /// (temuan #8): tampilkan kartu "gagal memuat, ketuk coba lagi"
  /// alih-alih SizedBox.shrink diam-diam. False = kartu sembunyi
  /// karena memang tak ada data (bukan karena gagal).
  bool healthFailed = false;
  bool paceFailed = false;
  bool dreamFailed = false;
  // NICE-TO-HAVE #N5: agregat turunan di-memoize — dihitung ulang hanya bila
  // identitas list transaksi berganti, bukan tiap build (DateTime.tryParse
  // per item itu mahal bila build sering).
  List<SaasTransaction>? _memoSrc;
  List<DayBucket>? _memoBuckets;
  List<bool>? _memoCalm;
  ({double inToday, double outToday, List<SaasTransaction> txs})? _memoToday;
  String? err;
  DailyStreak? streak;
  HealthBreakdown? health;
  int? healthDelta;
  int paceWarn = 0;
  int paceDanger = 0;
  List<MapEntry<String, BudgetPace>> paceNotes = [];

  /// Sisa budget bulan tampil (null = tak ada budget / gagal hitung).
  /// Dipakai snapshot widget; dihitung dari data yang sudah dipegang.
  double? snapBudgetLeft;

  /// Budget dashboard: kategori + limit + spent + warnPct (definisi sama
  /// dengan pace: non-tabungan, limit > 0). Nol query baru.
  List<Budget> dashBudgets = [];

  /// Rata belanja non-tabungan per hari bulan berjalan (untuk jatah).
  double dashAvgOut = 0;

  /// Utang dashboard: prefs-lokal (tanpa server), fail-open kosong.
  List<DebtRecord> dashDebts = [];

  /// Kekayaan bersih dashboard (null = gagal muat / tanpa data).
  NetWorth? dashNet;

  /// Dashboard: urutan kartu + sembunyi + mode Susun (prefs, fail-open).
  List<String> dashOrder = kDashboardDefault;
  Set<String> dashHidden = {};
  bool arranging = false;
  WeeklyInsight? insight;  String? insightDismissKey;
  EmergencyStatus? emergency;
  SavingsGoal? nearGoal;
  double nearAuto = 0;
  int gameXp = 0;

  /// Jangkar periode (tanggal di dalam periode yang dituju). Ganti pill
  /// = reset ke hari ini; navigator prev/next menggeser jangkar per
  /// satuan periode. `month` selalu = bulan jangkar (dipakai cache +
  /// navigasi Transaksi).
  DateTime _anchor = DateTime.now();
  String _lastPeriodKind = homePeriod.value;

  /// Bucket insight per periode (dari baris rentang futs[10], bukan
  /// dari items 100 baris — lihat _load).
  List<PeriodBar> periodBarsData = const [];
  int? _selectedBar;
  HomePeriod? _selectedBarPeriod;

  /// True bila baris rentang mentok limit 500 (angka hero batas bawah).
  bool figTruncated = false;

  /// Label pembanding chip delta skor ("kemarin" / "minggu lalu" / ...).
  String? healthDeltaVs;

  @override
  void initState() {
    super.initState();
    DiagLog.write('DIAG Beranda initState');
    homePeriod.addListener(_onPeriodChanged);
    _load();
  }

  @override
  void dispose() {
    homePeriod.removeListener(_onPeriodChanged);
    super.dispose();
  }

  /// Ganti pill = jangkar kembali ke hari ini + muat ulang sekali.
  /// (setHomePeriod no-op bila nilainya sama — ketuk pill aktif tak
  /// memicu load ganda.)
  void _onPeriodChanged() {
    final kind = homePeriod.value;
    if (kind == _lastPeriodKind) return;
    _lastPeriodKind = kind;
    _setAnchor(DateTime.now());
    _load();
  }

  /// Periode aktif dari pill + jangkar + rentang kustom tersimpan.
  HomePeriod _period() {
    final custom = homePeriodCustom.value;
    return resolveHomePeriodAt(
      homePeriod.value,
      _anchor,
      weekStart: weekStart.value,
      customStart: custom?.start,
      customEnd: custom?.end,
    );
  }

  void _setAnchor(DateTime a) {
    _anchor = DateTime(a.year, a.month, a.day);
    month =
        '${_anchor.year}-${_anchor.month.toString().padLeft(2, '0')}';
  }

  /// Geser jangkar per satuan periode aktif (day ±1, week ±7, month
  /// ±1 bulan, year ±1 tahun); tanggal dijepit ke akhir bulan tujuan.
  void _shiftAnchor(int dir) {
    final a = _anchor;
    late final DateTime next;
    switch (homePeriod.value) {
      case 'day':
        next = a.add(Duration(days: dir));
      case 'week':
        next = a.add(Duration(days: 7 * dir));
      case 'year':
        final dim = DateTime(a.year + dir, a.month + 1, 0).day;
        next = DateTime(a.year + dir, a.month, a.day.clamp(1, dim));
      case 'month':
      default:
        final m = DateTime(a.year, a.month + dir, 1);
        final dim = DateTime(m.year, m.month + 1, 0).day;
        next = DateTime(m.year, m.month, a.day.clamp(1, dim));
    }
    _setAnchor(next);
    _load();
  }

  /// Buka pemilih rentang pill Kalender. Batal = tetap di pill lama.
  /// Bila sudah di Kalender, pilih ulang rentang lalu muat ulang
  /// (setHomePeriod no-op saat nilai sama, jadi _load dipanggil
  /// eksplisit di jalur itu).
  Future<void> _pickCustomRange() async {
    final cur = homePeriodCustom.value;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = cur != null
        ? DateTimeRange(start: cur.start, end: cur.end)
        : DateTimeRange(
            start: today.subtract(const Duration(days: 6)),
            end: today,
          );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5, 1, 1),
      lastDate: today,
      initialDateRange: initial,
    );
    if (picked == null) return;
    final wasCalendar = homePeriod.value == 'calendar';
    await setCustomPeriodRange(picked.start, picked.end);
    await setHomePeriod('calendar');
    if (wasCalendar) _load();
  }

  /// Label periode aktif ("Hari ini", "Minggu ini", "Desember 2026",
  /// "2026", "1–7 Des") — dipakai hero + judul kartu bar + sheet.
  String _periodLabel() => homePeriodLabel(_period(), tr);

  String _periodLower() {
    final l = _periodLabel();
    return localeCode.value == 'en' ? l : l.toLowerCase();
  }

  /// Muat ulang Beranda. [force] = lewati cache memori TTL (dipakai
  /// sesudah simpan/edit/hapus dan saat MainShell menandai tab kotor).
  Future<void> reload({bool force = false}) => _load(force: force);

  void _openGoals() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const GoalsScreen()),
    );
  }

  void _openBills() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RecurringBillsScreen()),
    );
  }

  /// Tagihan rutin aktif terdekat (maks 5) berdasar nextDue.
  /// Urutan memakai daysUntilDue (due_reminder.dart) - logika yang sama
  /// dengan billDues: termasuk yang sudah lewat, paling dekat di atas.
  List<RecurringBill> _nearestBills(List<RecurringBill> all, DateTime today) {
    final scored = <({RecurringBill bill, int left})>[];
    for (final b in all) {
      if (!b.active) continue;
      final left = daysUntilDue(b.nextDue, today);
      if (left == null) continue;
      scored.add((bill: b, left: left));
    }
    scored.sort((a, b) => a.left.compareTo(b.left));
    return [for (final e in scored.take(5)) e.bill];
  }

  void _openArcade() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ArcadeScreen()),
    );
  }

  /// Pintu pengaturan langsung (gear AppBar): settings terkubur di hub,
  /// satu ketuk dari layar utama tanpa lewat avatar dulu.
  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  /// Tutup kartu insight minggu ini (prefs saja, tanpa server).
  Future<void> _dismissInsight() async {
    final key = insightDismissKey;
    if (key != null) {
      try {
        await (await SharedPreferences.getInstance()).setBool(key, true);
      } catch (_) {
        // Fail-open: kartu sekadar muncul lagi besok.
      }
    }
    if (mounted) {
      setState(() {
        insight = null;
        insightDismissKey = null;
      });
    }
  }

  /// Buka detail transaksi ala Ollo; muat ulang bila ada perubahan.
  Future<void> _openTxDetail(SaasTransaction tx) async {
    if (await showOlloTxDetailSheet(context, tx) && mounted) {
      _load(force: true);
    }
  }

  /// Sheet daftar transaksi; tap item -> detail (lalu muat ulang bila berubah).
  Future<void> _showTxListSheet(
      BuildContext context, String title, List<SaasTransaction> items,
      {String? subtitle}) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      showDragHandle: false,
      builder: (ctx) => _TxListSheet(
        title: title,
        subtitle: subtitle,
        items: items,
        onTapItem: (tx) async {
          Navigator.of(ctx).pop();
          await Future.delayed(const Duration(milliseconds: 200));
          if (mounted) _openTxDetail(tx);
        },
      ),
    );
  }

  Future<void> _load({bool force = false}) async {
    DiagLog.write('DIAG Beranda _load start');
    // F4: generation counter — hasil load lama diabaikan bila load
    // yang lebih baru sudah dimulai.
    final gen = ++_loadGen;
    bool alive() => mounted && gen == _loadGen;
    // F3: konten lama TIDAK dibuang di awal load (tak ada reset
    // snapBudgetLeft/dashBudgets/dashNet/dashDebts, tak ada
    // setState(loading:true) bila items sudah ada). Skeleton hanya
    // bila benar-benar belum ada data (lihat _body).
    final hadItems = items.isNotEmpty;
    if (mounted) {
      setState(() {
        err = null;
        if (hadItems) refreshing = true;
      });
    }
    // Pembungkus fail-open per future paralel: gagal = null, pemanggil
    // memakai nilai lama / menyembunyikan kartu — bukan ErrorView total.
    Future<T?> safe<T>(Future<T> f) async {
      try {
        return await f;
      } catch (_) {
        return null;
      }
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      if (!alive()) return;
      try {
        final rawDashOrder = prefs.getStringList('dashboard_order');
        final rawDashHidden = prefs.getStringList('dashboard_hidden');
        dashOrder = parseDashboardOrder(rawDashOrder);
        // Belum pernah atur = default ramping 6 kartu inti; yang sudah
        // menyusun sendiri tidak di-reset.
        dashHidden = resolveDashboardHidden(
          rawOrder: rawDashOrder,
          rawHidden: rawDashHidden,
        );
      } catch (_) {}
      final orgId = prefs.getString('active_org_id') ?? '';
      if (orgId.isEmpty) {
        if (!alive()) return;
        setState(() {
          loading = false;
          refreshing = false;
          items = [];
          billsDue = [];
          figIn = 0;
          figOut = 0;
          figN = 0;
        });
        return;
      }
      // Periode aktif: satu sumber untuk hero, pace, skor, insight,
      // transaksi (batch pill 2.83.1+303). isCur = periode memuat hari
      // ini (dulu: month == currentMonth()).
      final now = DateTime.now();
      final period = _period();
      final isCur = period.containsToday(now);
      // F2 cache-first: first load tampilkan cache dulu (loading=false
      // seketika), lalu fetch jaringan di bawah dan update bila berubah.
      var cacheShown = false;
      // Cache bulan hanya untuk pill Month (cache keyed-bulan; pill
      // lain selalu fetch jaringan).
      if (!hadItems && period.kind == HomePeriodKind.month) {
        try {
          final cachedTx = await readTxCache(orgId, month);
          if (cachedTx != null && alive()) {
            final cachedItems = cachedTx
                .map(SaasTransaction.tryFromMap)
                .whereType<SaasTransaction>()
                .toList();
            MonthFigures cf;
            final cachedMix = await readMixCache(orgId, month, null);
            if (cachedMix != null) {
              final rows = cachedMix['rows'] is List
                  ? [
                      for (final r in (cachedMix['rows'] as List))
                        if (r is Map)
                          MonthMixRow.fromMap(
                            Map<String, dynamic>.from(r),
                          ),
                    ]
                  : const <MonthMixRow>[];
              cf = foldMonthMix(
                rows,
                otherLabel: tr('cat_other'),
                totalN: (cachedMix['total_n'] as num?)?.toInt() ?? 0,
              );
            } else {
              cf = foldMonthMix(
                mixRowsFromTx([
                  for (final t in cachedTx)
                    {
                      'type': t['type'],
                      'category': t['category'],
                      'amount': t['amount'],
                    },
                ]),
                otherLabel: tr('cat_other'),
                totalN: cachedTx.length,
              );
            }
            setState(() {
              items = cachedItems;
              figIn = cf.totalIn;
              figOut = cf.totalOut;
              figN = cf.totalN;
              loading = false;
            });
            cacheShown = true;
          }
        } catch (_) {
          // best-effort: cache rusak = lanjut jaringan seperti biasa.
        }
      }
      // F1: query independen paralel (satu Future.wait) + dedup.
      // - fetchBudgetLimits SEKALI (dipakai health + pace + clean30).
      // - listMonth(cur) kedua untuk clean30 DIHAPUS: clean30 dihitung
      //   dari hist 12 bulan (sudah dimuat, terurut terbaru dulu).
      // - monthMix(prev) hanya bila bulan berjalan.
      final histStart = DateTime(now.year, now.month - 11, 1);
      final histEnd = now.add(const Duration(days: 1));
      final peekedWallets = force ? null : WalletCache.peek(orgId);
      final peekedLimits = force ? null : _BudgetLimitsCache.peek(orgId);
      final peekedGame = force ? null : _GamificationCache.peek(orgId);
      // Dua fase (perbaikan lemot unlock -> Beranda 18 Des 2026):
      // dulu 12 query ditunggu sekaligus (Future.wait) dan Beranda
      // baru tampil sesudah yang TERLAMBAT selesai (hist 12 bulan
      // 500 baris + listMonth penuh + 3 RPC figures + gamifikasi).
      // Kini fase inti (transaksi + angka hero) tampil duluan;
      // fase berat baru DIMULAI sesudah inti selesai supaya tak
      // berebut bandwidth, lalu kartu-kartu menyusul di setState
      // akhir yang sama seperti dulu. Indeks futs dipertahankan.
      final isMonth = period.kind == HomePeriodKind.month;
      final coreFuts = await Future.wait([
        safe(
          isMonth
              ? TransactionService().listMonthPage(orgId, month)
              : TransactionService().listRangePage(
                  orgId,
                  period.startYmd,
                  period.endYmd,
                ),
        ), // core 0 = futs 0 txs
        isMonth
            ? safe(_monthFigures(orgId, month))
            : Future<MonthFigures?>.value(null), // core 1 = futs 1 fig
        // Pill non-bulan: fig hero dilipat dari barRows, jadi barRows
        // ikut fase inti agar angka hero eksak sejak tampil pertama.
        isMonth
            ? Future<List<SaasTransaction>?>.value(null)
            : safe(TransactionService().listRange(
                orgId,
                period.startYmd,
                period.endYmd,
                limit: 500,
              )), // core 2 = futs 10 barRows (non-bulan)
      ]);
      if (!alive()) return;
      // --- Fase 1: tampilkan inti (hero + transaksi) sekarang. ---
      final txsCore = coreFuts[0] as List<SaasTransaction>?;
      if (txsCore == null && items.isEmpty && !cacheShown) {
        // Fatal hanya bila tak ada apa pun untuk ditampilkan.
        throw StateError('beranda: listMonthPage gagal tanpa cache');
      }
      MonthFigures? figCore = coreFuts[1] as MonthFigures?;
      var truncCore = false;
      final barCore = coreFuts[2] as List<SaasTransaction>?;
      if (!isMonth && barCore != null) {
        truncCore = barCore.length >= 500;
        figCore = foldMonthMix(
          mixRowsFromTx([
            for (final t in barCore)
              {'type': t.type, 'category': t.category, 'amount': t.amount},
          ]),
          otherLabel: tr('cat_other'),
          totalN: barCore.length,
        );
      }
      figCore ??= txsCore != null
          ? foldMonthMix(
              mixRowsFromTx([
                for (final t in txsCore)
                  {
                    'type': t.type,
                    'category': t.category,
                    'amount': t.amount,
                  },
              ]),
              otherLabel: tr('cat_other'),
              totalN: txsCore.length,
            )
          : null;
      final figShow = figCore;
      setState(() {
        orgName = prefs.getString('active_org_name') ?? '-';
        if (txsCore != null) items = txsCore;
        if (figShow != null) {
          figIn = figShow.totalIn;
          figOut = figShow.totalOut;
          figN = figShow.totalN;
        }
        figTruncated = truncCore;
        loading = false;
        // refreshing tetap menyala sampai fase 2 selesai.
      });
      DiagLog.write('DIAG Beranda _load core done');
      // --- Fase 2: query berat menyusul (kartu dashboard). ---
      final heavyFuts = await Future.wait([
        isCur
            ? safe(
                isMonth
                    ? _monthFigures(orgId, prevMonth(month))
                    : _rangeFigures(orgId, period.previous),
              )
            : Future<MonthFigures?>.value(null), // heavy 0 = futs 2
        safe(_walletSnapshot(orgId, peekedWallets)), // heavy 1 = futs 3
        safe(_gamificationCached(orgId, peekedGame)), // heavy 2 = futs 4
        safe(_budgetLimitsCached(orgId, peekedLimits)), // heavy 3 = futs 5
        safe(TransactionService().listRange(
          orgId,
          _ymd(histStart),
          _ymd(histEnd),
          limit: 500,
        )), // heavy 4 = futs 6 hist
        safe(loadBills()), // heavy 5 = futs 7
        safe(loadDebts()), // heavy 6 = futs 8
        safe(loadGoals()), // heavy 7 = futs 9
        // Pill bulan: barRows hanya untuk bucket grafik, menyusul.
        isMonth
            ? safe(TransactionService().listMonth(orgId, month))
            : Future<List<SaasTransaction>?>.value(null), // heavy 8 = futs 10
        isCur
            ? safe(
                isMonth
                    ? _monthFigures(orgId, prevMonth(prevMonth(month)))
                    : _rangeFigures(orgId, period.previous.previous),
              )
            : Future<MonthFigures?>.value(null), // heavy 9 = futs 11
      ]);
      if (!alive()) return;
      final futs = <Object?>[
        coreFuts[0],
        coreFuts[1],
        heavyFuts[0],
        heavyFuts[1],
        heavyFuts[2],
        heavyFuts[3],
        heavyFuts[4],
        heavyFuts[5],
        heavyFuts[6],
        heavyFuts[7],
        isMonth ? heavyFuts[8] : coreFuts[2],
        heavyFuts[9],
      ];
      // --- Terapkan hasil: yang gagal = nilai lama dipertahankan. ---
      final txs = futs[0] as List<SaasTransaction>?;
      if (txs == null && items.isEmpty && !cacheShown) {
        // Fatal hanya bila tak ada apa pun untuk ditampilkan.
        throw StateError('beranda: listMonthPage gagal tanpa cache');
      }
      // Baris rentang (futs[10]): sumber fig pill non-bulan + bucket
      // insight. Pill Month tetap pakai RPC (futs[1]).
      final barRows = futs[10] as List<SaasTransaction>?;
      var truncated = false;
      MonthFigures? figNew = futs[1] as MonthFigures?;
      if (period.kind != HomePeriodKind.month && barRows != null) {
        truncated = barRows.length >= 500;
        figNew = foldMonthMix(
          mixRowsFromTx([
            for (final t in barRows)
              {
                'type': t.type,
                'category': t.category,
                'amount': t.amount,
              },
          ]),
          otherLabel: tr('cat_other'),
          totalN: barRows.length,
        );
      }
      // RPC + fallback listMonth gagal tapi halaman tampil ada: lipat
      // dari halaman itu (maks 100 baris — perkiraan, bukan eksak).
      figNew ??= txs != null
          ? foldMonthMix(
              mixRowsFromTx([
                for (final t in txs)
                  {
                    'type': t.type,
                    'category': t.category,
                    'amount': t.amount,
                  },
              ]),
              otherLabel: tr('cat_other'),
              totalN: txs.length,
            )
          : null;
      final fig = figNew ??
          MonthFigures(
            totalIn: figIn,
            totalOut: figOut,
            savingOut: 0,
            spendOut: 0,
            net: figIn - figOut,
            catTotals: const {},
            catTotalsNoSaving: const {},
            totalN: figN,
          );
      final prevFig = futs[2] as MonthFigures?;
      final prePrevFig = futs[11] as MonthFigures?;
      // null = fetch gagal (bedakan dari sukses berisi kosong):
      // data lama dipertahankan / kartu retry ditampilkan.
      final billsOk = futs[7] != null;
      final histOk = futs[6] != null;
      final goalsOk = futs[9] != null;
      final allBills = (futs[7] as List<RecurringBill>?) ?? [];
      final debts = (futs[8] as List<DebtRecord>?) ?? dashDebts;
      final goals = (futs[9] as List<SavingsGoal>?) ?? [];
      // Kekayaan bersih (bulan berjalan saja, preseden lama).
      var nw = dashNet;
      final snap = futs[3] as ({List<Wallet> ws, Map<String, double> bals})?;
      if (isCur && snap != null) {
        try {
          final comp = composeComposition(
            snap.bals,
            {for (final w in snap.ws) w.id: w.type},
          );
          final t = debtTotals(debts);
          final cand = netWorth(
            liquid: comp.liquid,
            savings: comp.savings,
            investments: comp.investments,
            receivable: t.receivable,
            debt: t.debt,
          );
          nw = cand.hasData ? cand : null;
        } catch (_) {
          // best-effort: dashNet lama dipertahankan.
        }
      }
      // Streak: server dulu, fallback lokal dari listDates bila perlu.
      // Fail-open: kartu sembunyi bila dua-duanya gagal.
      DailyStreak? st;
      final gameStatus = futs[4] as GamificationStatus?;
      try {
        st = gameStatus != null
            ? DailyStreak(
                days: gameStatus.streakDays,
                todayDone: gameStatus.streakTodayDone,
                graceUsed: gameStatus.streakGraceUsed,
              )
            : dailyStreak(
                await TransactionService().listDates(orgId),
                now,
              );
      } catch (_) {
        st = null;
      }
      if (!alive()) return;
      // Ack badge baru: fire-and-forget (dulu di-await di jalur kritis).
      unawaited(syncAchievements(gameStatus).catchError((_) {}));
      // --- Health + pace: try-catch PER FITUR (temuan #8). ---
      // Health dan pace berbagi input (limits + spent bulan berjalan);
      // keduanya dihitung terpisah supaya satu gagal tak mematikan
      // yang lain. limits==null (fetch gagal) = kedua kartu gagal.
      HealthBreakdown? hb;
      int? delta;
      var hFailed = false;
      var pFailed = false;
      var w = 0;
      var dgr = 0;
      var notes = <MapEntry<String, BudgetPace>>[];
      var left = snapBudgetLeft;
      var dash = List<Budget>.of(dashBudgets);
      var avgOut = dashAvgOut;
      final limits = futs[5] as List<Budget>?;
      if (isCur) {
        if (limits == null) {
          hFailed = true;
          pFailed = true;
        } else {
          final spent = Map<String, double>.of(fig.catTotalsNoSaving);
          try {
            final hbInputs = [
              for (final b in limits)
                if (!isSavingCategory(b.category) && b.limit > 0)
                  HealthBudget(
                    limit: b.limit * monthlyLimitFactor(period),
                    spent: spent[b.category] ?? 0,
                  ),
            ];
            hb = computeHealth(
              totalIn: fig.totalIn,
              budgets: hbInputs,
              savingOut: fig.savingOut,
              curOut: fig.spendOut,
              prevOut: prevFig?.spendOut ?? 0,
              streakDays: st?.days ?? 0,
            );
            // Delta vs periode sebelumnya yang setara, dihitung live
            // (dulu: skor tersimpan kemarin). Skor periode lalu pakai
            // fig periode lalu + prePrevFig sebagai pembanding trennya;
            // gagal hitung delta tak boleh mematikan skor utama.
            if (prevFig != null) {
              try {
                final prevHb = computeHealth(
                  totalIn: prevFig.totalIn,
                  budgets: [
                    for (final b in limits)
                      if (!isSavingCategory(b.category) && b.limit > 0)
                        HealthBudget(
                          limit: b.limit * monthlyLimitFactor(period),
                          spent:
                              prevFig.catTotalsNoSaving[b.category] ?? 0,
                        ),
                  ],
                  savingOut: prevFig.savingOut,
                  curOut: prevFig.spendOut,
                  prevOut: prePrevFig?.spendOut ?? 0,
                  streakDays: st?.days ?? 0,
                );
                delta = hb.total - prevHb.total;
              } catch (_) {
                // best-effort: delta gagal = chip sembunyi, skor tetap.
                delta = null;
              }
            }
          } catch (_) {
            hb = null;
            hFailed = true;
          }
          try {
            notes = <MapEntry<String, BudgetPace>>[];
            for (final b in limits) {
              if (isSavingCategory(b.category) || b.limit <= 0) continue;
              final pace = budgetPaceForPeriod(
                spent: spent[b.category] ?? 0,
                limit: b.limit,
                period: period,
                today: now,
              );
              if (pace.state == PaceState.warn) w++;
              if (pace.state == PaceState.danger) dgr++;
              if (pace.state != PaceState.safe &&
                  pace.depletedDate != null) {
                notes.add(MapEntry(b.category, pace));
              }
            }
            notes.sort((a, b) {
              final da = a.value.depletedDate!;
              final db = b.value.depletedDate!;
              final sa = a.value.state == PaceState.danger ? 0 : 1;
              final sb = b.value.state == PaceState.danger ? 0 : 1;
              if (sa != sb) return sa - sb;
              return da.compareTo(db);
            });
            var leftSum = 0.0;
            var anyBudget = false;
            final dashNext = <Budget>[];
            for (final b in limits) {
              if (isSavingCategory(b.category) || b.limit <= 0) continue;
              anyBudget = true;
              final sp = spent[b.category] ?? 0;
              // Sisa budget periode ini (limit bulanan diskalakan).
              final scaled = b.limit * monthlyLimitFactor(period);
              leftSum += scaled - sp;
              dashNext.add(
                Budget(
                  category: b.category,
                  limit: scaled,
                  spent: sp,
                  warnPct: b.warnPct,
                ),
              );
            }
            left = anyBudget ? leftSum : null;
            dash = dashNext;
            var spendSum = 0.0;
            for (final v in spent.values) {
              spendSum += v;
            }
            avgOut = spendSum / period.elapsedDays(now);
          } catch (_) {
            notes = <MapEntry<String, BudgetPace>>[];
            pFailed = true;
          }
        }
      }
      // Riwayat 12 bulan (dipakai insight + darurat + goal). Fail-open.
      final hist = (futs[6] as List<SaasTransaction>?) ?? <SaasTransaction>[];
      // F5: parse t.date SEKALI per transaksi (dulu DateTime.tryParse
      // berulang di loop bersarang insight/goal). topOf juga sekali.
      final histParsed = <({
        SaasTransaction t,
        DateTime? d,
        String top,
      })>[
        for (final t in hist)
          (
            t: t,
            d: DateTime.tryParse(t.date ?? ''),
            top: topOf(t.category),
          ),
      ];
      // Insight mingguan dari potongan 5 minggu terakhir.
      WeeklyInsight? wi;
      String? wiKey;
      try {
        // Jangkar insight = hari terakhir periode yang sudah terjadi:
        // periode berjalan -> hari ini (paritas lama); periode lampau
        // -> hari terakhir periode itu (kilasan minggu terakhirnya).
        final anchorNow = now.isBefore(period.end)
            ? now
            : period.end.subtract(const Duration(days: 1));
        final thisMon = weekMonday(anchorNow, weekStart.value);
        final lastMon = thisMon.subtract(const Duration(days: 7));
        final dismissKey =
            'insight_seen_${weekKey(lastMon)}_$orgId';
        if (prefs.getBool(dismissKey) != true) {
          final wtxs = <WeeklyTx>[];
          for (final e in histParsed) {
            final t = e.t;
            if (t.type != 'out') continue;
            if (isSavingCategory(t.category)) continue;
            final parsed = e.d;
            if (parsed == null) continue;
            final top = e.top;
            wtxs.add(WeeklyTx(
              date: parsed,
              amount: t.amount,
              category: top.isEmpty ? tr('cat_other') : top,
            ));
          }
          wi = buildWeeklyInsight(txs: wtxs, now: anchorNow);
          if (wi != null) wiKey = dismissKey;
        } else {
          wiKey = null;
        }
      } catch (_) {
        wi = null;
        wiKey = null;
      }
      // --- Dana darurat / goal / XP: try-catch PER FITUR (#8). ---
      // Satu gagal tak lagi me-reset ketiganya (dulu satu blok try
      // yang sama me-reset em=null, near=null, gameXp=0 sekaligus).
      EmergencyStatus? em;
      var emFailed = !histOk;
      var saved = 0.0;
      try {
        final cur = currentMonth();
        var mk = prevMonth(cur);
        final outs = <String, double>{};
        for (var i = 0; i < 3; i++) {
          outs[mk] = 0;
          mk = prevMonth(mk);
        }
        for (final e in histParsed) {
          final t = e.t;
          if (t.type != 'out') continue;
          if (isSavingCategory(t.category)) {
            saved += t.amount;
            continue;
          }
          final d = e.d;
          if (d == null) continue;
          final key =
              '${d.year.toString().padLeft(4, '0')}-'
              '${d.month.toString().padLeft(2, '0')}';
          if (outs.containsKey(key)) outs[key] = outs[key]! + t.amount;
        }
        final active = outs.values.where((v) => v > 0).toList();
        if (active.isNotEmpty) {
          final avg =
              active.fold<double>(0, (s, v) => s + v) / active.length;
          em = emergencyFund(monthlyExpense: avg, saved: saved);
        }
      } catch (_) {
        em = null;
        emFailed = true;
      }
      SavingsGoal? near;
      var nearSum = 0.0;
      var goalFailed = !histOk || !goalsOk;
      try {
        final open = <SavingsGoal>[];
        final sums = <String, double>{};
        for (final g in goals) {
          var sum = 0.0;
          if (g.auto) {
            for (final e in histParsed) {
              final t = e.t;
              if (t.type != 'out') continue;
              if (e.top != g.linkCategory) continue;
              final dd = e.d;
              if (dd == null) continue;
              if (g.since.isNotEmpty) {
                final s = DateTime.tryParse(g.since);
                if (s != null && dd.isBefore(s)) continue;
              }
              sum += t.amount;
            }
          }
          sums[g.id] = sum;
          if (g.remaining(sum) > 0) open.add(g);
        }
        open.sort((a, b) {
          if (a.deadline == null && b.deadline == null) return 0;
          if (a.deadline == null) return 1;
          if (b.deadline == null) return -1;
          return a.deadline!.compareTo(b.deadline!);
        });
        if (open.isNotEmpty) {
          near = open.first;
          nearSum = sums[near.id] ?? 0;
        }
      } catch (_) {
        near = null;
        goalFailed = true;
      }
      var xp = gameXp;
      try {
        // clean30 untuk fallback XP; paritas server: belanja digrup
        // per kategori lapis-atas, dibanding topOf(budget.category).
        // F1: tanpa fetch ulang — dari hist (terurut terbaru dulu,
        // bulan berjalan utuh selama <=500 baris) + limits yang sama.
        var clean = false;
        if (limits != null) {
          final spent = <String, double>{};
          for (final e in histParsed) {
            final t = e.t;
            final d = e.d;
            if (d == null) continue;
            if (d.year != now.year || d.month != now.month) continue;
            if (t.type != 'out') continue;
            if (isSavingCategory(t.category)) continue;
            final top = e.top;
            final k = top.isEmpty ? tr('cat_other') : top;
            spent[k] = (spent[k] ?? 0) + t.amount;
          }
          clean = limits.isNotEmpty &&
              limits.every((b) {
                if (isSavingCategory(b.category)) return true;
                final top = topOf(b.category);
                final k = top.isEmpty ? tr('cat_other') : top;
                return (spent[k] ?? 0) <= b.limit;
              });
        }
        // XP satu sumber lintas layar: server dulu, fallback semantik
        // server (fallback ini yang tampil bila RPC belum ada).
        final fallbackStats = GameStats(
          streakDays: st?.days ?? 0,
          totalSaved: saved,
          txCount: hist.length,
          cleanMonth: clean,
        );
        xp = gameStatus?.xp ?? fallbackXp(fallbackStats);
      } catch (_) {
        xp = 0;
      }
      // Bucket insight per periode (dari baris rentang futs[10]):
      // per jam (day), per hari (week), per minggu (month), per bulan
      // (year), otomatis (custom). Gagal = kartu tampil kosong.
      List<PeriodBar> bars = const [];
      try {
        if (barRows != null) {
          final outs = <WeeklyTx>[];
          for (final t in barRows) {
            if (t.type != 'out') continue;
            if (isSavingCategory(t.category)) continue;
            final parsed = DateTime.tryParse(t.date ?? '');
            if (parsed == null) continue;
            final top = topOf(t.category);
            outs.add(WeeklyTx(
              date: parsed,
              amount: t.amount,
              category: top.isEmpty ? tr('cat_other') : top,
            ));
          }
          bars = periodBars(txs: outs, period: period, tr: tr);
        }
      } catch (_) {
        // best-effort: bucket gagal = kartu tampil kosong.
        bars = const [];
      }
      if (!alive()) return;
      setState(() {
        orgName = prefs.getString('active_org_name') ?? '-';
        if (txs != null) items = txs;
        figIn = fig.totalIn;
        figOut = fig.totalOut;
        figN = fig.totalN;
        figTruncated = truncated;
        if (snap != null) {
          walletNameById = {for (final w in snap.ws) w.id: w.name};
        }
        if (billsOk) {
          billsDue = dueBills(allBills, now);
          upcomingBills = _nearestBills(allBills, now);
        }
        dashDebts = debts;
        dashNet = nw;
        streak = st ?? streak;
        health = hb;
        healthDelta = delta;
        healthDeltaVs =
            hb == null ? null : homePeriodPrevLabel(period, tr);
        paceWarn = w;
        paceDanger = dgr;
        paceNotes = notes;
        snapBudgetLeft = left;
        dashBudgets = dash;
        dashAvgOut = avgOut;
        insight = wi;
        insightDismissKey = wiKey;
        emergency = em;
        nearGoal = near;
        nearAuto = nearSum;
        gameXp = xp;
        periodBarsData = bars;
        // Kartu retry hanya bila datanya kosong DAN load-nya gagal
        // (bukan karena memang tak ada data).
        healthFailed = hFailed && hb == null;
        paceFailed = pFailed && w == 0 && dgr == 0 && notes.isEmpty;
        dreamFailed =
            (emFailed || goalFailed) && em == null && near == null;
        loading = false;
        refreshing = false;
      });
      _pushTodaySnapshot(txs ?? items);
      // Fan-out varian widget fase 2 (fire-and-forget, fail-open tiap
      // penulis; toggle-off no-op di dalam penulis).
      unawaited(refreshWidgetBudgetSnapshot(orgId).catchError((_) {}));
      unawaited(refreshWidgetBalanceSnapshot(orgId).catchError((_) {}));
      DiagLog.write('DIAG Beranda _load done');
    } catch (_) {
      DiagLog.write('DIAG Beranda _load error');
      if (!alive()) return;
      setState(() {
        loading = false;
        refreshing = false;
        if (items.isEmpty) err = tr('beranda_err');
      });
    }
  }

  void _goCatat() {
    final cb = widget.onCatat;
    if (cb != null) {
      cb();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TransactionsScreen()),
    );
  }

  void _goBudget() {
    final cb = widget.onBudget;
    if (cb != null) {
      cb();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BudgetsScreen()),
    );
  }

  void _openMonthTx() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionsScreen(initialMonth: month),
      ),
    );
  }

  /// Simpan order + hidden dashboard (fire-and-forget, fail-silent).
  Future<void> _saveDashPrefs() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('dashboard_order', dashOrder);
      await p.setStringList('dashboard_hidden', dashHidden.toList());
    } catch (_) {}
  }

  void _dashMove(String id, int dir) {
    setState(() => dashOrder = moveDashboardCard(dashOrder, id, dir));
    unawaited(_saveDashPrefs().catchError((_) {}));
  }

  void _dashToggleHide(String id) {
    final next = {...dashHidden};
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    setState(() => dashHidden = next);
    unawaited(_saveDashPrefs().catchError((_) {}));
  }

  /// Dispatcher kartu dashboard: Task 3-4 mengisi case budget/fitur/utang.
  Widget _dashCard(String id) {
    switch (id) {
      case 'budget':
        // Data budget milik periode berjalan (preseden kartu pace/health).
        if (!_period().containsToday()) return const SizedBox.shrink();
        return _DashBudgetCard(budgets: dashBudgets, onOpen: _goBudget);
      case 'fitur':
        return const _DashFeatureGrid();
      case 'utang':
        return _DashDebtCard(
          debts: dashDebts,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DebtsScreen()),
          ),
        );
      case 'allowance':
        // Jatah milik periode berjalan (preseden kartu pace/health).
        if (!_period().containsToday()) return const SizedBox.shrink();
        final left = snapBudgetLeft;
        if (left == null) return const SizedBox.shrink();
        return _DashAllowanceCard(
          remaining: left,
          avgDailyOut: dashAvgOut,
          today: DateTime.now(),
          onOpen: _goBudget,
        );
      case 'networth':
        if (!_period().containsToday()) return const SizedBox.shrink();
        final worth = dashNet;
        if (worth == null) return const SizedBox.shrink();
        return _DashNetWorthCard(
          worth: worth,
          onOpen: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NetWorthScreen()),
          ),
        );
      case 'streak':
        final st = streak;
        if (st == null) return const SizedBox.shrink();
        return _StreakCard(streak: st);
      case 'health':
        final h = health;
        if (h == null) {
          if (healthFailed) {
            return _LoadFailedCard(onRetry: () => _load(force: true));
          }
          return const SizedBox.shrink();
        }
        return _HealthCard(
          health: h,
          delta: healthDelta,
          deltaVs: healthDeltaVs,
        );
      case 'pace':
        if (paceWarn + paceDanger <= 0) {
          if (paceFailed) {
            return _LoadFailedCard(onRetry: () => _load(force: true));
          }
          return const SizedBox.shrink();
        }
        return _PaceBanner(
          warn: paceWarn,
          danger: paceDanger,
          onTap: _goBudget,
        );
      case 'nudge':
        if (paceNotes.isEmpty) return const SizedBox.shrink();
        final ns = paceNotes.take(2).toList();
        return Column(
          children: [
            for (var i = 0; i < ns.length; i++) ...[
              if (i > 0) const SizedBox(height: SsrSpace.md),
              _NudgeCard(cat: ns[i].key, pace: ns[i].value),
            ],
          ],
        );
      case 'insight':
        final wi = insight;
        if (wi == null) return const SizedBox.shrink();
        return _InsightCard(insight: wi, onDismiss: _dismissInsight);
      case 'dream':
        if (emergency == null && nearGoal == null) {
          if (dreamFailed) {
            return _LoadFailedCard(onRetry: () => _load(force: true));
          }
          return const SizedBox.shrink();
        }
        return _DreamCard(
          emergency: emergency,
          goal: nearGoal,
          goalAuto: nearAuto,
          onTap: _openGoals,
        );
      case 'level':
        return _LevelRow(xp: gameXp, onTap: _openArcade);
      case 'calm':
        final weeks = _memoCalm ?? const <bool>[];
        if (!weeks.any((b) => b)) return const SizedBox.shrink();
        return _CalmWeeks(weeks: weeks);
      case 'reminder':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PremiumSectionHeader(
              title: tr('reminder_title'),
              actionLabel: tr('r_see_all'),
              onAction: _openBills,
            ),
            const SizedBox(height: SsrSpace.sm),
            _ReminderCard(bills: upcomingBills, onTap: _openBills),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  /// Seksi dashboard di bawah hero: header Susun + kartu sesuai order.
  List<Widget> _dashSection() {
    final rows = <Widget>[
      PremiumSectionHeader(
        title: tr('dash_title'),
        actionLabel: tr(arranging ? 'dash_done' : 'dash_arrange'),
        onAction: () => setState(() => arranging = !arranging),
      ),
    ];
    var staggerIdx = 0;
    for (final id in dashOrder) {
      final hidden = isDashboardHidden(dashHidden, id);
      if (!arranging && hidden) continue;
      rows.add(const SizedBox(height: SsrSpace.md));
      if (!arranging) {
        rows.add(SsrStaggerItem(index: staggerIdx++, child: _dashCard(id)));
        continue;
      }
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Opacity(
                opacity: hidden ? 0.45 : 1,
                child: _dashCard(id),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const DuoIcon(AppIcons.arrowUp),
                  tooltip: tr('dash_arrange'),
                  onPressed: () => _dashMove(id, -1),
                ),
                IconButton(
                  icon: const DuoIcon(AppIcons.arrowDown),
                  tooltip: tr('dash_arrange'),
                  onPressed: () => _dashMove(id, 1),
                ),
                IconButton(
                  icon: DuoIcon(
                    hidden ? AppIcons.eyeOff : AppIcons.eye,
                  ),
                  tooltip: tr(hidden ? 'dash_show' : 'dash_hide'),
                  onPressed: () => _dashToggleHide(id),
                ),
              ],
            ),
          ],
        ),
      );
    }
    return rows;
  }

  /// Snapshot widget home: keluar hari ini + sisa budget periode berjalan.
  /// Ditulis fire-and-forget agar UI tak menunggu IO prefs. Fail-open
  /// total (2.13.1 FC dari trigger widget di path ini): body sync
  /// dibungkus try-catch + future tak pernah rethrow ke zone.
  /// Tanpa channel refresh di sini (hanya jalur simpan) + hanya periode
  /// berjalan (snapshot widget selalu soal hari ini — periode lampau
  /// tak berisi transaksi hari ini, jadi jangan dorong angka 0).
  void _pushTodaySnapshot(List<SaasTransaction> txs) {
    try {
      if (!_period().containsToday()) return;
      final now = DateTime.now();
      final today =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      var tOut = 0.0;
      for (final t in txs) {
        if (t.date != today) continue;
        if (t.type == 'out') tOut += t.amount;
      }
      final left = snapBudgetLeft;
      unawaited(
        refreshTodayWidget(
          date: today,
          text: tr('wg_out_today').replaceFirst('{m}', amt(tOut)),
          text2: left == null
              ? ''
              : tr('wg_budget_left').replaceFirst('{m}', amt(left)),
        ).catchError((_) {}),
      );
    } catch (_) {
      // Diam: widget snapshot tak boleh ganggu Beranda.
    }
  }

  /// Lewati: majukan nextDue satu periode tanpa insert.
  Future<void> _skipBill(RecurringBill bill) async {
    final all = await loadBills();
    final from =
        DateTime.tryParse(bill.nextDue) ?? DateTime.now();
    final next = [
      for (final b in all)
        if (b.id == bill.id)
          b.copyWith(
            nextDue: _ymd(advanceBill(b, from)),
          )
        else
          b,
    ];
    await saveBills(next);
    await _load(force: true);
  }

  /// Catat: buka sheet prefill, bila tersimpan rekam riwayat bayar
  /// (nominal master tagihan; nominal asli ada di baris transaksi)
  /// lalu majukan periode.
  Future<void> _recordBill(RecurringBill bill) async {
    final ok = await openTxInputSheet(
      context,
      initialType: 'out',
      initialAmountIdr: bill.amount,
      initialCategory: bill.category.isEmpty ? null : bill.category,
      initialWalletId: bill.walletId,
      initialNote: bill.label,
    );
    if (!ok) return;
    final all = await loadBills();
    final idx = all.indexWhere((b) => b.id == bill.id);
    if (idx < 0) return;
    final rec = recordPayment(all[idx], all[idx].nextDue, bill.amount, DateTime.now());
    all[idx] = rec.bill;
    await saveBills(all);
    final pays = await loadPayments();
    await savePayments([rec.entry, ...pays]);
    await _load(force: true);
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final initial = orgName.trim().isEmpty || orgName == '-'
        ? '?'
        : orgName.trim()[0].toUpperCase();
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: false,
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onProfil,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: dark ? Colors.white : Colors.black,
                child: Text(
                  initial,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: dark ? Colors.black : Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
        actions: [
          _clayAction(
            'assets/illustrations/clay_chat.png',
            tr('chat_title'),
            widget.onMangAi ??
                () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const AiChatScreen()),
                    ),
          ),
          _clayAction(
            'assets/illustrations/clay_theme.png',
            tr('st_title'),
            _openSettings,
          ),
          const MaskToggle(),
          const SizedBox(width: 8),
        ],
      ),
      body: AnimatedSwitcher(
        duration: SsrMotion.dur(context, SsrMotion.standard),
        reverseDuration:
            SsrMotion.dur(context, SsrMotion.exitOf(SsrMotion.standard)),
        switchInCurve: SsrMotion.enter,
        switchOutCurve: SsrMotion.exit,
        child: _body(),
      ),
    );
  }

  /// Tombol ikon clay header (aset generate image AI, tile putih
  /// kontras monokrom agar terbaca di mode gelap dan terang).
  Widget _clayAction(String asset, String tooltip, VoidCallback onPressed) {
    return IconButton(
      tooltip: tooltip,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      padding: EdgeInsets.zero,
      icon: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF38383A)
                : const Color(0xFFD9D9DE),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Image.asset(asset, fit: BoxFit.cover, cacheWidth: 108),
        ),
      ),
      onPressed: onPressed,
    );
  }

  /// Navigator periode (ganti MonthPicker): prev/next menggeser
  /// jangkar per satuan pill; next mati bila periode memuat hari ini.
  /// Kalender tak punya prev/next — label rentang diketuk untuk buka
  /// lagi pemilih tanggal.
  Widget _periodNavigator() {
    final period = _period();
    final label = _periodLabel();
    final textStyle = Theme.of(context).textTheme.titleMedium;
    if (period.kind == HomePeriodKind.custom) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton.icon(
            onPressed: _pickCustomRange,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(label, style: textStyle),
          ),
        ],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: tr('mp_prev'),
          icon: const Icon(Icons.chevron_left),
          onPressed: () => _shiftAnchor(-1),
        ),
        Text(label, style: textStyle),
        IconButton(
          tooltip: tr('mp_next'),
          icon: const Icon(Icons.chevron_right),
          onPressed:
              period.containsToday() ? null : () => _shiftAnchor(1),
        ),
      ],
    );
  }

  /// Kartu grafik pengeluaran per periode: batang berlebar maks,
  /// sumbu nilai ringkas + gridline, batang berjalan disorot penuh
  /// (lainnya redup), ketuk batang untuk nominalnya. Kosong = teks
  /// jujur. Data hanya pengeluaran non-tabungan (penyaringan di
  /// pemanggil) — judul kartu menyatakannya eksplisit.
  Widget _periodBarsCard() {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bars = periodBarsData;
    final total = bars.fold<double>(0, (s, b) => s + b.value);
    final max = bars.fold<double>(0, (m, b) => b.value > m ? b.value : m);
    final step = bars.length <= 12 ? 1 : (bars.length / 8).ceil();
    final sel = (_selectedBar != null &&
            _selectedBar! < bars.length &&
            _selectedBarPeriod == _period())
        ? _selectedBar
        : null;
    final curIdx = bars.indexWhere((b) => b.isCurrent);
    final focus = sel ?? (curIdx >= 0 ? curIdx : null);
    final axisStyle = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return DribCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${tr('beranda_chart_out')} \u00b7 ${_periodLabel()}',
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      focus != null
                          ? '${bars[focus].label} \u00b7 ${amt(bars[focus].value)}'
                          : tr('beranda_chart_hint'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                amt(total),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (bars.isEmpty || max <= 0)
            Text(
              tr('per_no_data'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else ...[
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 64,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(amtCompact(max), style: axisStyle),
                        Text(amtCompact(max / 2), style: axisStyle),
                        Text(amtCompact(0), style: axisStyle),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Stack(
                      children: [
                        // Gridline di maks / tengah / dasar.
                        for (final f in const [0.0, 0.5, 1.0])
                          Positioned(
                            left: 0,
                            right: 0,
                            top: f * 108,
                            child: Container(
                              height: 1,
                              color: scheme.outlineVariant
                                  .withValues(alpha: 0.5),
                            ),
                          ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (var i = 0; i < bars.length; i++)
                              Expanded(
                                child: Semantics(
                                  button: true,
                                  label:
                                      '${bars[i].label}: ${amt(bars[i].value)}',
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() {
                                      _selectedBar = i;
                                      _selectedBarPeriod = _period();
                                    }),
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: TweenAnimationBuilder<double>(
                                        // Tumbuh sekali saat masuk (begin 0),
                                        // lalu animate-on-change ganti
                                        // periode; rebuild biasa diam.
                                        tween: Tween<double>(
                                          begin: 0,
                                          end: bars[i].value <= 0
                                              ? 3
                                              : 4 +
                                                  104 *
                                                      (bars[i].value / max),
                                        ),
                                        duration: SsrMotion.dur(
                                          context,
                                          SsrMotion.standard +
                                              SsrMotion.staggerStep *
                                                  (i < 6 ? i : 6),
                                        ),
                                        curve: SsrMotion.enter,
                                        builder: (context, h, _) =>
                                            AnimatedContainer(
                                          duration: SsrMotion.dur(
                                            context,
                                            SsrMotion.micro,
                                          ),
                                          curve: SsrMotion.enter,
                                          width: 28,
                                          constraints: const BoxConstraints(
                                            maxWidth: 28,
                                          ),
                                          height: h,
                                          decoration: BoxDecoration(
                                            color: bars[i].value <= 0
                                                ? scheme.primary
                                                    .withValues(alpha: 0.18)
                                                : (i == focus
                                                    ? scheme.primary
                                                    : scheme.primary
                                                        .withValues(
                                                            alpha: 0.35)),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 72),
              child: Row(
                children: [
                  for (var i = 0; i < bars.length; i++)
                    Expanded(
                      child: Text(
                        i % step == 0 ? bars[i].label : '',
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: i == focus
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                          fontWeight:
                              i == focus ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _body() {
    // F3: skeleton hanya bila benar-benar belum ada data; bila konten
    // lama ada, tampilkan itu (dengan indikator "Memperbarui…" di
    // _content) walau load latar masih jalan. Error total hanya bila
    // tak ada data sama sekali.
    if (loading && items.isEmpty) {
      return const BerandaSkeleton(key: ValueKey('beranda-loading'));
    }
    if (err != null && items.isEmpty) {
      return ErrorView(
        key: const ValueKey('beranda-error'),
        message: err!,
        onRetry: _load,
      );
    }
    return _content(key: const ValueKey('beranda-content'));
  }

  /// Kartu sapaan monokrom N2/O2 (mockup FigCraft Sendy 18 Des
  /// 2026): eyebrow BERANDA, sapaan besar + nama, sub-sapaan,
  /// hairline, ringkasan hari ini, pill workspace. Tap -> sheet
  /// daftar transaksi hari ini (perilaku lama dipertahankan).
  Widget _greetingCard(
    ThemeData theme,
    ColorScheme scheme,
    ({double inToday, double outToday, List<SaasTransaction> txs}) s,
  ) {
    final dark = theme.brightness == Brightness.dark;
    final fg = dark ? Colors.white : Colors.black;
    final sub = dark ? const Color(0xFF98989D) : const Color(0xFF636366);
    final raw = _greeting();
    final cut = raw.indexOf('! ');
    final head0 = cut > 0 ? raw.substring(0, cut) : raw;
    final subText = cut > 0 ? raw.substring(cut + 2) : '';
    final firstName = (orgName.trim().isEmpty || orgName == '-')
        ? ''
        : orgName.trim().split(RegExp(r'\s+')).first;
    final prettyName = firstName.isEmpty
        ? ''
        : '${firstName[0].toUpperCase()}${firstName.substring(1)}';
    final headline =
        prettyName.isEmpty ? '$head0!' : '$head0, $prettyName';
    return GestureDetector(
      onTap: () =>
          _showTxListSheet(context, tr('beranda_today_tx'), s.txs),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: dark ? const Color(0xFF38383A) : const Color(0xFFD9D9DE),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('nav_beranda').toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 2.2,
                color: sub,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              headline,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            if (subText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(subText, style: TextStyle(fontSize: 13, color: sub)),
            ],
            const SizedBox(height: 16),
            Container(
              height: 1,
              color: dark
                  ? const Color(0xFF38383A)
                  : const Color(0xFFD9D9DE),
            ),
            const SizedBox(height: 16),
            Text(
              "${tr('beranda_today')}: +${amt(s.inToday)} \u00b7 \u2212${amt(s.outToday)}",
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (orgName.isNotEmpty && orgName != '-') ...[
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF2C2C2E)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: dark
                        ? const Color(0xFF38383A)
                        : const Color(0xFFD9D9DE),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: fg,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        orgName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Pastikan agregat turunan sesuai [items]; hitung ulang hanya bila
  /// identitas list berganti (setState tiap _load memberi list baru).
  void _ensureMemo(List<SaasTransaction> items) {
    if (identical(_memoSrc, items)) return;
    _memoSrc = items;
    _memoBuckets = groupDayBuckets(items);
    final calmDates = [
      for (final t in items) DateTime.tryParse(t.date ?? ''),
    ].whereType<DateTime>().toList();
    _memoCalm = calmWeeks(calmDates, DateTime.now());
    _memoToday = _todaySummary(items);
  }

  /// Hitung total masuk/keluar hari ini dari [items].
  ({double inToday, double outToday, List<SaasTransaction> txs})
      _todaySummary(List<SaasTransaction> items) {
    final now = DateTime.now();
    var inT = 0.0;
    var outT = 0.0;
    final txs = <SaasTransaction>[];
    for (final t in items) {
      final d = DateTime.tryParse(t.date ?? '');
      if (d == null) continue;
      if (d.year == now.year && d.month == now.month && d.day == now.day) {
        txs.add(t);
        if (t.type == 'in') inT += t.amount;
        if (t.type == 'out') outT += t.amount;
      }
    }
    return (inToday: inT, outToday: outT, txs: txs);
  }

  /// Sheet rincian Masuk/Keluar hero (#5): query sendiri per tipe
  /// (listMonthPage / listRangePage + filter tipe, limit 500) — JANGAN
  /// pakai items halaman Beranda (100 tx pertama). Bila hasil mentok
  /// di limit, subtitle jujur '500+ transaksi {periode}' (bukan klaim
  /// lengkap).
  Future<void> _showHeroTxSheet(String type) async {
    final prefs = await SharedPreferences.getInstance();
    final orgId = prefs.getString('active_org_id') ?? '';
    if (orgId.isEmpty || !mounted) return;
    final period = _period();
    List<SaasTransaction> rows;
    try {
      rows = period.kind == HomePeriodKind.month
          ? await TransactionService().listMonthPage(
              orgId,
              month,
              type: type,
              limit: 500,
            )
          : await TransactionService().listRangePage(
              orgId,
              period.startYmd,
              period.endYmd,
              type: type,
              limit: 500,
            );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('beranda_err'))),
      );
      return;
    }
    if (!mounted) return;
    final label = _periodLabel();
    final title = period.kind == HomePeriodKind.month
        ? (type == 'in' ? tr('beranda_month_in') : tr('beranda_month_out'))
        : (type == 'in'
                ? tr('beranda_period_in')
                : tr('beranda_period_out'))
            .replaceFirst('{p}', label);
    final subtitle = tr('beranda_tx_line')
        .replaceFirst(
          '{n}',
          rows.length >= 500 ? '500+' : '${rows.length}',
        )
        .replaceFirst('{m}', _periodLower());
    await _showTxListSheet(context, title, rows, subtitle: subtitle);
  }

  /// Sapaan hangat berdasarkan waktu, ganti tiap jam (deterministik).
  String _greeting() {
    final now = DateTime.now();
    final h = now.hour;
    late final List<String> pool;
    if (h >= 5 && h < 11) {
      pool = const [
        "Selamat pagi! Semoga harimu menyenangkan ya.",
        "Pagi! Yuk mulai hari dengan cek keuangan.",
        "Selamat pagi! Hari baru, rezeki baru.",
      ];
    } else if (h >= 11 && h < 15) {
      pool = const [
        "Selamat siang! Jangan lupa istirahat dan makan siang ya.",
        "Siang! Gimana kabar keuanganmu hari ini?",
        "Selamat siang! Sempatkan catat pengeluaran ya.",
      ];
    } else if (h >= 15 && h < 18) {
      pool = const [
        "Selamat sore! Hari yang produktif ya.",
        "Sore! Udah catat pengeluaran hari ini belum?",
        "Selamat sore! Santai dulu, cek keuangan bentar.",
      ];
    } else {
      pool = const [
        "Selamat malam! Waktunya rekap keuangan hari ini.",
        "Malam! Jangan lupa catat pengeluaran terakhir ya.",
        "Selamat malam! Istirahat yang cukup ya.",
      ];
    }
    return pool[(now.day * 24 + h) % pool.length];
  }

  Widget _content({Key? key}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Hero dari agregat RPC (eksak); display dari halaman terbaru.
    final totalIn = figIn;
    final totalOut = figOut;
    final surplus = totalIn - totalOut;
    final denom = totalIn + totalOut;
    final inShare = denom <= 0 ? 0.0 : totalIn / denom;
    final pctOut = totalOut <= 0 ? null : (surplus / totalOut * 100).round();
    _ensureMemo(items);
    final buckets = _memoBuckets!;
    return ListView(
      key: key,
      padding: const EdgeInsets.fromLTRB(
        SsrSpace.lg,
        SsrSpace.lg,
        SsrSpace.lg,
        96,
      ),
      children: [
        // Large Title tab akar: item pertama scroll konten (branch
        // konten saja — loading/error di _body tak membawanya).
        // Padding (0,0,0,8): padding ListView lg (16) sudah memberi
        // inset kiri/atas, jadi teks mendarat di 16dp sejajar kartu.
        Padding(
          padding: const EdgeInsets.only(bottom: SsrSpace.sm),
          child: _greetingCard(theme, scheme, _memoToday!),
        ),
        // F3: indikator refresh latar di atas konten lama (tanpa
        // kunci strings baru — strings.dart di luar cakupan workstream).
        if (refreshing) ...[
          const Row(
            children: [
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 8),
              Text('Memperbarui…'),
            ],
          ),
          const SizedBox(height: SsrSpace.sm),
        ],
        _PeriodPills(onCalendarTap: _pickCustomRange),
        const SizedBox(height: SsrSpace.sm),
        _surplusCard(totalIn, totalOut, surplus, inShare, pctOut),
        const SizedBox(height: SsrSpace.md),
        _periodBarsCard(),
        const SizedBox(height: SsrSpace.md),
        _periodNavigator(),
        const SizedBox(height: SsrSpace.sm),
        const _HomeMenuRow(),
        const SizedBox(height: SsrSpace.md),
        ..._dashSection(),
        const SizedBox(height: SsrSpace.xl),
        if (billsDue.isNotEmpty) ...[
          _BillsSuggest(
            bills: billsDue,
            onRecord: _recordBill,
            onSkip: _skipBill,
          ),
          const SizedBox(height: SsrSpace.xl),
        ],
        PremiumSectionHeader(
          title: tr('beranda_recent'),
          actionLabel: figN > 0
              ? tr('beranda_tx_line')
                  .replaceFirst('{n}', figTruncated ? '500+' : '$figN')
                  .replaceFirst('{m}', _periodLower())
              : null,
          onAction: _openMonthTx,
        ),
        if (figN == 0)
          SizedBox(
            height: 280,
            child: EmptyView(
              icon: AppIcons.transactions,
              illustration: 'assets/illustrations/gen_transaksi.png',
              title: tr('beranda_empty_t'),
              subtitle: tr('beranda_empty_s'),
              actionLabel: tr('beranda_empty_a'),
              onAction: _goCatat,
            ),
          )
        else
          ..._recentSection(buckets),
      ],
    );
  }

  /// Transaksi terakhir Beranda: maks 10 baris total lintas hari
  /// (bukan 7 hari x 5), sisanya lewat tombol Lihat semua ke tab
  /// Transaksi periode ini.
  List<Widget> _recentSection(List<DayBucket> buckets) {
    const cap = 10;
    var shown = 0;
    final total = buckets.fold<int>(0, (s, b) => s + b.items.length);
    final rows = <Widget>[];
    for (final b in buckets) {
      if (shown >= cap) break;
      final take = b.items.take(cap - shown).toList();
      rows.add(
        DayHeader(dateKey: b.key, count: b.items.length, net: dayNet(b.items)),
      );
      for (var i = 0; i < take.length; i++) {
        rows.add(
          DribCard(
            padding: EdgeInsets.zero,
            child: TxRow(
              tx: take[i],
              poster: true,
              walletName: walletNameById[take[i].walletId],
              onTap: () => _openTxDetail(take[i]),
            ),
          ),
        );
        if (i < take.length - 1) {
          rows.add(const SizedBox(height: SsrSpace.sm));
        }
      }
      rows.add(const SizedBox(height: SsrSpace.md));
      shown += take.length;
    }
    if (total > shown) {
      rows.add(
        Center(
          child: TextButton(
            onPressed: _openMonthTx,
            child: Text(tr('r_see_all')),
          ),
        ),
      );
    }
    return rows;
  }

  /// Hero Paper Ledger: satu permukaan terangkat, nominal sebagai fokus.
  /// Data & copy tidak berubah (surplus/defisit, selisih, pctOut, bar share).
  /// Hero gradient sesuai tema kartu saldo (temuan #2, opsi B):
  /// latar gradient navy/ocean/midnight/steel dari [cardTheme],
  /// teks selalu DribTokens.onNavy (kontras aman di semua varian —
  /// keempat gradient gelap, di light maupun dark mode; di dark mode
  /// border + bayangan memisahkan kartu dari latar). Data & copy
  /// tidak berubah (surplus/defisit, selisih, pctOut, bar share).
  /// Sheet rincian Masuk/Keluar kini query sendiri per tipe (#5).
  Widget _surplusCard(
    double totalIn,
    double totalOut,
    double surplus,
    double inShare,
    int? pctOut,
  ) {
    final theme = Theme.of(context);
    final positive = surplus >= 0;
    // Teks terang di atas gradient gelap (bukan warna tema terang).
    const moneyIn = Color(0xFF5FCBB0);
    const moneyOut = Color(0xFFE88A79);
    final share = inShare < 0 ? 0.0 : (inShare > 1 ? 1.0 : inShare);
    return ValueListenableBuilder<String>(
      valueListenable: cardTheme,
      builder: (context, themeId, _) {
        const onGrad = DribTokens.onNavy;
        final onGradDim = onGrad.withValues(alpha: 0.75);
        final onGradFaint = onGrad.withValues(alpha: 0.25);
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          decoration: BoxDecoration(
            gradient: _heroGradient(themeId),
            borderRadius: BorderRadius.circular(SsrRadius.hero),
            border: Border.all(
              color: theme.brightness == Brightness.dark
                  ? Ind.glassBorderD
                  : Ind.glassBorderL,
            ),
            boxShadow: DribTokens.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                (positive ? tr('beranda_surplus') : tr('beranda_defisit'))
                    .toUpperCase(),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: onGradDim,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: widget.onLaporan == null
                    ? null
                    : () => widget.onLaporan!(),
                behavior: widget.onLaporan == null
                    ? null
                    : HitTestBehavior.opaque,
                child: AnimatedAmount(
                  value: surplus,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.2,
                    height: 1.15,
                    color: onGrad,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                tr('beranda_diff').replaceFirst('{m}', _periodLower()),
                textAlign: TextAlign.center,
                style:
                    theme.textTheme.bodySmall?.copyWith(color: onGradDim),
              ),
              const SizedBox(height: 2),
              Text(
                _periodLabel(),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: onGradDim,
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: onGradFaint),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _heroFlowCard(
                      tr('tx_in'),
                      totalIn,
                      AppIcons.arrowDown,
                      moneyIn,
                      labelColor: onGradDim,
                      onTap: () => _showHeroTxSheet('in'),
                    ),
                  ),
                  const SizedBox(width: SsrSpace.sm),
                  Expanded(
                    child: _heroFlowCard(
                      tr('tx_out'),
                      totalOut,
                      AppIcons.arrowUp,
                      moneyOut,
                      labelColor: onGradDim,
                      onTap: () => _showHeroTxSheet('out'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 4,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(color: onGradFaint),
                      ),
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(begin: share, end: share),
                            duration:
                                SsrMotion.dur(context, SsrMotion.standard),
                            curve: SsrMotion.enter,
                            builder: (context, v, _) => FractionallySizedBox(
                              widthFactor: v.clamp(0.0, 1.0),
                              heightFactor: 1,
                              child: const ColoredBox(color: moneyIn),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (pctOut != null) ...[
                const SizedBox(height: 8),
                Text(
                  tr('beranda_vs_out').replaceFirst(
                      '{p}', '${pctOut >= 0 ? '+' : ''}$pctOut'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: onGradDim),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// Kartu masuk/keluar di hero ala poster: tile ikon tint di atas,
  /// label kecil, nominal berwarna tabular. Tap membuka sheet rincian.
  Widget _heroFlowCard(
    String label,
    double value,
    IconData icon,
    Color tint, {
    VoidCallback? onTap,
    Color? labelColor,
  }) {
    final theme = Theme.of(context);
    return SsrPressable(
      onTap: onTap,
      wide: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(SsrRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(SsrRadius.tile),
              ),
              child: Center(child: DuoIcon(icon, size: 16, color: tint)),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                  color:
                      labelColor ?? theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 3),
            AnimatedAmount(
              value: value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: tint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu calm streak: 8 dot minggu, tanpa angka tanpa api.
/// Tab periode ala Ollo: pill Day/Week/Month/Year/Calendar di atas kartu
/// saldo. State via [homePeriod] (prefs 'home_period'); ketuk pill
/// selain Kalender = setHomePeriod (BerandaScreenState mendengar
/// perubahan itu lalu muat ulang). Ketuk Kalender = buka pemilih
/// rentang ([onCalendarTap]); bila rentang aktif, pill menampilkan
/// label rentang singkat ("1–7 Des"), bukan "Kalender".
class _PeriodPills extends StatelessWidget {
  final VoidCallback onCalendarTap;
  const _PeriodPills({required this.onCalendarTap});

  static const _periods = ['day', 'week', 'month', 'year', 'calendar'];

  String _label(
    String p,
    String active,
    ({DateTime start, DateTime end})? custom,
  ) {
    if (p == 'calendar' && active == 'calendar' && custom != null) {
      return shortRangeLabel(
        HomePeriod(
          kind: HomePeriodKind.custom,
          start: custom.start,
          end: custom.end.add(const Duration(days: 1)),
        ),
        tr,
      );
    }
    return switch (p) {
      'day' => tr('hm_period_day'),
      'week' => tr('hm_period_week'),
      'month' => tr('hm_period_month'),
      'year' => tr('hm_period_year'),
      _ => tr('hm_period_calendar'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: homePeriod,
      builder: (context, value, _) =>
          ValueListenableBuilder<({DateTime start, DateTime end})?>(
        valueListenable: homePeriodCustom,
        builder: (context, custom, _) {
          // Kalender dipisah jadi pil sendiri yang selalu bisa diketuk:
          // SsrSegmented tak menembakkan onChanged untuk segmen yang
          // sudah terpilih, jadi ketuk ulang kalender wajib lewat
          // GestureDetector pil ini (aksi lama pill GestureDetector).
          // Warna thumb/FG pil kalender dari token langsung.
          final dark = Theme.of(context).brightness == Brightness.dark;
          // Monokrom N2/O2: pil terpilih putih teks hitam (dark),
          // hitam teks putih (light). Nol aksen hijau di header.
          final thumb = dark ? Colors.white : Colors.black;
          final selFg = dark ? Colors.black : Colors.white;
          final unselFg =
              dark ? const Color(0xFF98989D) : const Color(0xFF636366);
          final calSelected = value == 'calendar';
          final calLabel = _label('calendar', value, custom);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            // IntrinsicWidth: beri baris periode lebar intrinsiknya
            // di dalam scroll horizontal (lebar tak terbatas).
            child: IntrinsicWidth(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF1C1C1E)
                      : const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: dark
                        ? const Color(0xFF38383A)
                        : const Color(0xFFD9D9DE),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SsrSegmented<String>(
                        embedded: true,
                        thumbColor: thumb,
                        selectedFgColor: selFg,
                        unselectedFgColor: unselFg,
                        segmentHeight: 36,
                        segments: [
                          for (final p in _periods)
                            if (p != 'calendar') (p, _label(p, value, custom)),
                        ],
                        selected: calSelected ? null : value,
                        onChanged: (v) => setHomePeriod(v),
                      ),
                      Semantics(
                        button: true,
                        label: calLabel,
                        onTap: onCalendarTap,
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: onCalendarTap,
                          child: Container(
                            height: 36,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: calSelected
                                  ? thumb
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                  SsrRadius.pill),
                            ),
                            child: Text(
                              calLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: calSelected ? selFg : unselFg,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}


/// Sheet daftar transaksi (ringkasan hari ini / pemasukan & pengeluaran
/// bulan ini). Tap item -> detail ala Ollo.
class _TxListSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<SaasTransaction> items;
  final ValueChanged<SaasTransaction> onTapItem;
  const _TxListSheet({
    required this.title,
    this.subtitle,
    required this.items,
    required this.onTapItem,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: DribTokens.cardOf(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(DribTokens.sheetRadius),
        ),
      ),
      // Padding horizontal sheet 0: judul tetap berpadding 20 sendiri,
      // daftar memakai inset tunggal 16 dari padding internal TxRow.
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 28),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: scheme.outlineVariant,
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Flexible(
            child: items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    child: Text(
                      tr('beranda_empty_day'),
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                    ),
                    itemBuilder: (_, i) => TxRow(
                      tx: items[i],
                      onTap: () => onTapItem(items[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Menu 4 ikon pastel ala Ollo di bawah kartu saldo: Anggaran, Berulang,
/// Target, Tagihan. Tap -> layar yang sudah ada (tanpa logika baru).
/// Pemetaan: Anggaran->BudgetsScreen, Berulang->RecurringBillsScreen,
/// Target->GoalsScreen, Tagihan->SubscriptionsScreen (layar tagihan khusus
/// yang ada di repo; tagihan generik = langganan terdeteksi).
class _HomeMenuRow extends StatelessWidget {
  const _HomeMenuRow();

  void _go(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = <({IconData icon, String labelKey, Widget screen})>[
      (
        icon: AppIcons.budget,
        labelKey: 'hm_menu_budget',
        screen: const BudgetsScreen(),
      ),
      (
        icon: AppIcons.bills,
        labelKey: 'hm_menu_recurring',
        screen: const RecurringBillsScreen(),
      ),
      (
        icon: AppIcons.topup,
        labelKey: 'hm_menu_goals',
        screen: const GoalsScreen(),
      ),
      (
        icon: AppIcons.calendar,
        labelKey: 'hm_menu_bills',
        screen: const SubscriptionsScreen(),
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: SsrPressable(
              onTap: () => _go(context, items[i].screen),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                decoration: glassDecoration(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DuoIcon(items[i].icon,
                        size: 24, color: theme.colorScheme.onSurface),
                    const SizedBox(height: 6),
                    Text(
                      tr(items[i].labelKey),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}


class _CalmWeeks extends StatelessWidget {
  final List<bool> weeks;

  const _CalmWeeks({required this.weeks});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('calm_title'), style: theme.textTheme.titleSmall),
          const SizedBox(height: SsrSpace.sm),
          Row(
            children: [
              for (final filled in weeks) ...[
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? scheme.primary : Colors.transparent,
                    border: Border.all(
                      color: filled
                          ? scheme.primary
                          : theme.colorScheme.outline,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: SsrSpace.xs),
          Text(tr('calm_sub'), style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Kartu streak harian: angka besar + satu kalimat jujur sesuai kondisi.
/// Tanpa ikon dekorasi, tanpa klaim. Ketuk tak ke mana (bukan tombol).
/// Grid jalan pintas fitur: 8 tile deep-link ke layar existing.
/// Nol logika baru; label pakai kunci strings yang sudah ada.
class _DashFeatureGrid extends StatelessWidget {
  const _DashFeatureGrid();

  void _go(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tiles = <({IconData icon, String label, Widget screen})>[
      (
        icon: AppIcons.wallet,
        label: tr('o_wallets'),
        screen: const WalletsScreen()
      ),
      (
        icon: AppIcons.bills,
        label: tr('rb_title'),
        screen: const RecurringBillsScreen()
      ),
      (
        icon: AppIcons.calendar,
        label: tr('sub_title'),
        screen: const SubscriptionsScreen()
      ),
      (
        icon: AppIcons.transfer,
        label: tr('bs_title'),
        screen: const BillSplitsScreen()
      ),
      (
        icon: AppIcons.billing,
        label: tr('db_title'),
        screen: const DebtsScreen()
      ),
      (
        icon: AppIcons.topup,
        label: tr('goal_title'),
        screen: const GoalsScreen()
      ),
      (
        icon: AppIcons.scan,
        label: tr('nfc_title'),
        screen: const NfcCardsScreen()
      ),
      (
        icon: AppIcons.tracking,
        label: tr('o_tracking'),
        screen: const NotifSettingsScreen()
      ),
    ];
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('dash_feature'), style: theme.textTheme.titleSmall),
          const SizedBox(height: SsrSpace.sm),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.92,
            children: [
              for (final t in tiles)
                InkWell(
                  onTap: () => _go(context, t.screen),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DuoIcon(t.icon, size: 26),
                      const SizedBox(height: 4),
                      Text(
                        t.label,
                        style: theme.textTheme.bodySmall,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Kartu utang ringkas: total sisa utang vs piutang (prefs-lokal).
/// Kosong = CTA catat. Ketuk = layar Utang.
class _DashDebtCard extends StatelessWidget {
  final List<DebtRecord> debts;
  final VoidCallback onOpen;

  const _DashDebtCard({required this.debts, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = debtTotals(debts);
    return DribCard(
      decoration: glassDecoration(context),
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('dash_debt'), style: theme.textTheme.titleSmall),
            const SizedBox(height: SsrSpace.sm),
            if (debts.isEmpty)
              Text(
                tr('db_new'),
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _cell(
                      context,
                      tr('db_total_debt'),
                      amt(t.debt),
                      theme.colorScheme.error,
                    ),
                  ),
                  Expanded(
                    child: _cell(
                      context,
                      tr('db_total_rec'),
                      amt(t.receivable),
                      theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, String label, String value, Color c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: c,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Kartu status budget dashboard: Top-3 belanja + lampu traffic-light.
/// Tanpa budget = CTA buat. Ketuk = tab Budget.
/// Kartu jatah harian: sisa budget dibagi sisa hari + lampu YNAB.
/// Ketuk = tab Budget.
class _DashAllowanceCard extends StatelessWidget {
  final double remaining;
  final double avgDailyOut;
  final DateTime today;
  final VoidCallback onOpen;

  const _DashAllowanceCard({
    required this.remaining,
    required this.avgDailyOut,
    required this.today,
    required this.onOpen,
  });

  Color _light(BuildContext context, String l) {
    final scheme = Theme.of(context).colorScheme;
    return switch (l) {
      'gold' => AppColors.gold,
      'red' => scheme.error,
      _ => scheme.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = daysLeftInMonth(today);
    final perDay = dailyAllowance(remaining: remaining, daysLeft: days);
    final light = allowanceLight(
      remaining: remaining,
      avgDailyOut: avgDailyOut,
      daysLeft: days,
    );
    return DribCard(
      decoration: glassDecoration(context),
      child: InkWell(
        onTap: onOpen,
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _light(context, light),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: SsrSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('dash_allow'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr('dash_allow_days').replaceFirst('{n}', '$days'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text(
              '${amt(perDay)} · ${tr('dash_allow_per')}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu ringkas kekayaan bersih: angka net + aset vs utang.
/// Ketuk = layar detail.
class _DashNetWorthCard extends StatelessWidget {
  final NetWorth worth;
  final VoidCallback onOpen;

  const _DashNetWorthCard({required this.worth, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DribCard(
      decoration: glassDecoration(context),
      child: InkWell(
        onTap: onOpen,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('nw_title'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${tr('nw_assets')} ${amt(worth.assets)} · '
                    '${tr('nw_debt')} ${amt(worth.debt)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text(
              amt(worth.net),
              style: theme.textTheme.titleSmall?.copyWith(
                color: worth.net < 0 ? theme.colorScheme.error : null,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashBudgetCard extends StatelessWidget {
  final List<Budget> budgets;
  final VoidCallback onOpen;

  const _DashBudgetCard({required this.budgets, required this.onOpen});

  Color _light(BuildContext context, String l) {
    final scheme = Theme.of(context).colorScheme;
    return switch (l) {
      'gold' => AppColors.gold,
      'red' => scheme.error,
      _ => scheme.primary,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = [...budgets]
      ..sort((a, b) => b.spent.compareTo(a.spent));
    final top = rows.take(3).toList();
    return DribCard(
      decoration: glassDecoration(context),
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('dash_budget'), style: theme.textTheme.titleSmall),
            const SizedBox(height: SsrSpace.sm),
            if (top.isEmpty)
              Text(
                tr('dash_make_budget'),
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              for (final b in top) _row(context, b),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Budget b) {
    final theme = Theme.of(context);
    final light = budgetLight(
      spent: b.spent,
      limit: b.limit,
      warnPct: b.warnPct,
    );
    final pct = b.limit <= 0 ? 0 : (b.spent / b.limit * 100).round();
    final frac = b.limit <= 0
        ? 0.0
        : (b.spent / b.limit).clamp(0.0, 1.0).toDouble();
    final c = _light(context, light);
    return Padding(
      padding: const EdgeInsets.only(bottom: SsrSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              ),
              const SizedBox(width: SsrSpace.sm),
              Expanded(
                child: Text(
                  b.category,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Text(
                '${amt(b.spent)}/${amt(b.limit)} · $pct%',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 6,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: theme.colorScheme.outline.withValues(alpha: 0.35),
                    ),
                  ),
                  FractionallySizedBox(
                    widthFactor: frac,
                    heightFactor: 1,
                    alignment: Alignment.centerLeft,
                    child: ColoredBox(color: c),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  final DailyStreak streak;

  const _StreakCard({required this.streak});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = streak;
    final String sub;
    if (s.days <= 0) {
      sub = tr('streak_empty');
    } else if (isMilestone(s.days)) {
      sub = tr('streak_hit').replaceFirst('{m}', '${s.days}');
    } else if (s.graceUsed) {
      sub = tr('streak_grace');
    } else if (s.todayDone) {
      sub = tr('streak_today');
    } else {
      sub = tr('streak_empty');
    }
    final next = nextMilestone(s.days);
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('streak_title'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (isMilestone(s.days))
                StatusChip(
                  label: '${s.days}',
                  tone: StatusTone.accent,
                ),
            ],
          ),
          const SizedBox(height: SsrSpace.xs),
          Text(
            tr('streak_days').replaceFirst('{n}', '${s.days}'),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: SsrSpace.xs),
          Text(sub, style: theme.textTheme.bodySmall),
          if (next != null && s.days > 0 && !isMilestone(s.days)) ...[
            const SizedBox(height: SsrSpace.xs),
            Text(
              tr('streak_next')
                  .replaceFirst('{n}', '${next - s.days}')
                  .replaceFirst('{m}', '$next'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Kartu skor keuangan 0-100: angka besar + delta vs periode lalu +
/// tombol rincian (dialog 4 komponen + bobotnya).
class _HealthCard extends StatelessWidget {
  final HealthBreakdown health;
  final int? delta;

  /// Label pembanding chip ("kemarin" / "minggu lalu" / ...); null =
  /// pakai string lama "vs kemarin".
  final String? deltaVs;

  const _HealthCard({
    required this.health,
    required this.delta,
    this.deltaVs,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = health;
    final d = delta;
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('health_title'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (d != null && d != 0)
                StatusChip(
                  label: deltaVs == null
                      ? tr('health_vs').replaceFirst(
                          '{p}',
                          '${d > 0 ? '+' : ''}$d',
                        )
                      : tr('health_vs_period')
                          .replaceFirst(
                            '{p}',
                            '${d > 0 ? '+' : ''}$d',
                          )
                          .replaceFirst('{q}', deltaVs!),
                  tone: d > 0 ? StatusTone.accent : StatusTone.danger,
                ),
            ],
          ),
          const SizedBox(height: SsrSpace.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${h.total}',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text('/100', style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: SsrSpace.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => _openBreakdown(context, h),
              child: Text(tr('health_detail')),
            ),
          ),
        ],
      ),
    );
  }

  void _openBreakdown(BuildContext context, HealthBreakdown h) {
    // Bobot cerminan computeHealth: 40/30/20/10.
    final rows = [
      (tr('health_c_budget'), h.budget, '40%'),
      (tr('health_c_saving'), h.saving, '30%'),
      (tr('health_c_trend'), h.trend, '20%'),
      (tr('health_c_streak'), h.streak, '10%'),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('health_title')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, score, weight) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text('$label ($weight)')),
                    Text(
                      '$score',
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('close')),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan pace: hanya muncul bila ada waspada/bahaya. Ketuk = buka
/// layar Budget. Merah bila ada bahaya, emas bila waspada saja.
class _PaceBanner extends StatelessWidget {
  final int warn;
  final int danger;
  final VoidCallback onTap;

  const _PaceBanner({
    required this.warn,
    required this.danger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bad = danger > 0;
    final tint = bad ? scheme.error : AppColors.gold;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(SsrSpace.md),
        decoration: glassDecoration(context, radius: SsrRadius.tile).copyWith(
          border: Border.all(color: tint.withValues(alpha: 0.45)),
        ),
        child: Text(
          tr('pace_summary')
              .replaceFirst('{w}', '$warn')
              .replaceFirst('{b}', '$danger'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

/// Nudge satu kategori yang ngebut: chip status + kalimat casual yang
/// tidak menghakimi. Bukan tombol (tak ada onTap).
class _NudgeCard extends StatelessWidget {
  final String cat;
  final BudgetPace pace;

  const _NudgeCard({required this.cat, required this.pace});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bad = pace.state == PaceState.danger;
    final dd = pace.depletedDate!;
    final ymd =
        '${dd.year.toString().padLeft(4, '0')}-'
        '${dd.month.toString().padLeft(2, '0')}-'
        '${dd.day.toString().padLeft(2, '0')}';
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('nudge_title'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              StatusChip(
                label: cat,
                tone: bad ? StatusTone.danger : StatusTone.accent,
              ),
            ],
          ),
          const SizedBox(height: SsrSpace.xs),
          Text(
            tr('nudge_line')
                .replaceFirst('{c}', cat)
                .replaceFirst('{d}', dayLabel(ymd)),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Kartu kilasan minggu lalu: total, banding rata-rata, kategori paling
/// naik, satu saran nominal konkret. Dismiss via tombol tutup.
class _InsightCard extends StatelessWidget {
  final WeeklyInsight insight;
  final VoidCallback onDismiss;

  const _InsightCard({required this.insight, required this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ins = insight;
    final signed =
        '${ins.totalPct >= 0 ? '+' : ''}${ins.totalPct.round()}';
    final String topLine;
    if (ins.topPct != null) {
      topLine = tr('ins_top')
          .replaceFirst('{c}', ins.topCategory)
          .replaceFirst('{p}', '${ins.topPct!.round()}');
    } else {
      topLine = tr('ins_new')
          .replaceFirst('{c}', ins.topCategory)
          .replaceFirst('{m}', amt(ins.topTotal));
    }
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('ins_title'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: tr('close'),
                onPressed: onDismiss,
              ),
            ],
          ),
          Text(
            tr('ins_total').replaceFirst('{m}', amt(ins.lastTotal)),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: SsrSpace.xs),
          Text(
            ins.hasAvg
                ? tr('ins_vs').replaceFirst('{p}', signed)
                : tr('ins_avg').replaceFirst('{a}', amt(ins.avgWeekly)),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: SsrSpace.xs),
          Text(topLine, style: theme.textTheme.bodySmall),
          const SizedBox(height: SsrSpace.xs),
          Text(
            tr('ins_day')
                .replaceFirst(
                  '{d}',
                  tr('wd_${ins.topWeekday}'),
                )
                .replaceFirst('{m}', amt(ins.topDayTotal)),
            style: theme.textTheme.bodySmall,
          ),
          if (ins.anomalies.isNotEmpty) ...[
            const SizedBox(height: SsrSpace.xs),
            Text(
              tr('ins_anom_t'),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.error,
              ),
            ),
            for (final a in ins.anomalies)
              Text(
                tr('ins_anom')
                    .replaceFirst('{c}', a.category)
                    .replaceFirst('{m}', amt(a.amount))
                    .replaceFirst('{a}', amt(a.avg)),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            Text(
              tr('ins_anom_tip').replaceFirst('{n}', '${ins.anomalies.length}'),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: SsrSpace.xs),
          Text(
            tr('ins_tip')
                .replaceFirst('{c}', ins.topCategory)
                .replaceFirst('{w}', amt(ins.saveWeekly))
                .replaceFirst('{m}', amt(ins.saveMonthly)),
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu mimpi: status dana darurat + goal terdekat. Ketuk = buka Goals.
class _DreamCard extends StatelessWidget {
  final EmergencyStatus? emergency;
  final SavingsGoal? goal;
  final double goalAuto;
  final VoidCallback onTap;

  const _DreamCard({
    required this.emergency,
    required this.goal,
    required this.goalAuto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final em = emergency;
    final g = goal;
    final String emLabel;
    final StatusTone emTone;
    if (em == null) {
      emLabel = '';
      emTone = StatusTone.accent;
    } else if (em.level >= 2) {
      emLabel = tr('em_safe');
      emTone = StatusTone.accent;
    } else if (em.level == 1) {
      emLabel = tr('em_progress');
      emTone = StatusTone.accent;
    } else {
      emLabel = tr('em_unsafe');
      emTone = StatusTone.danger;
    }
    return GestureDetector(
      onTap: onTap,
      child: DribCard(
        decoration: glassDecoration(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('goal_title'),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (em != null) StatusChip(label: emLabel, tone: emTone),
              ],
            ),
            if (em != null) ...[
              const SizedBox(height: SsrSpace.xs),
              Text(
                tr('em_range')
                    .replaceFirst('{a}', amt(em.target3))
                    .replaceFirst('{b}', amt(em.target6)),
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (g != null) ...[
              const SizedBox(height: SsrSpace.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      g.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  Text(
                    '${(g.progress(goalAuto) * 100).round()}%',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Baris level ringkas: Lv + judul + bar mini. Ketuk = buka Arcade.
class _LevelRow extends StatelessWidget {
  final int xp;
  final VoidCallback onTap;

  const _LevelRow({required this.xp, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lv = levelFor(xp);
    return GestureDetector(
      onTap: onTap,
      child: DribCard(
        decoration: glassDecoration(context),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('game_level')
                        .replaceFirst('{n}', '$lv')
                        .replaceFirst('{t}', tr('lvl_$lv')),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 6,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color:
                                  scheme.outline.withValues(alpha: 0.35),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: levelProgress(xp),
                            heightFactor: 1,
                            alignment: Alignment.centerLeft,
                            child: ColoredBox(color: scheme.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: SsrSpace.sm),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu saran tagihan rutin: ketuk Catat untuk insert via sheet,
/// Lewati memajukan nextDue satu periode tanpa insert.
class _BillsSuggest extends StatelessWidget {
  final List<RecurringBill> bills;
  final ValueChanged<RecurringBill> onRecord;
  final ValueChanged<RecurringBill> onSkip;

  const _BillsSuggest({
    required this.bills,
    required this.onRecord,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DribCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${tr('rb_due_t')} (${bills.length})',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: SsrSpace.sm),
          for (final b in bills) ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.label, overflow: TextOverflow.ellipsis),
                      Text(
                        '${amt(b.amount)} · ${b.nextDue}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => onSkip(b),
                  child: Text(tr('rb_skip')),
                ),
                FilledButton.tonal(
                  onPressed: () => onRecord(b),
                  child: Text(tr('rb_record')),
                ),
              ],
            ),
            if (b != bills.last) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

/// TASK D (batch 2.78.0+263): seksi Pengingat - tagihan rutin aktif
/// terdekat (maks 5) dari RecurringBill yang sudah dimuat di _load,
/// diurutkan dengan daysUntilDue (due_reminder.dart; logika yang sama
/// dengan billDues). Tap baris / "Lihat semua" -> RecurringBillsScreen.
/// Kosong -> kartu pesan ramah (bukan seksi kosong).
class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.bills, required this.onTap});

  final List<RecurringBill> bills;
  final VoidCallback onTap;

  /// Latar chip pastel - palet yang sama dengan menu 4 ikon Ollo
  /// (tanpa ungu/indigo, konsisten dengan design tokens).
  static const _chipBg = <Color>[
    Color(0xFFFFF3D6),
    Color(0xFFDCE9FF),
    Color(0xFFD9F2E3),
    Color(0xFFFFE8D6),
  ];

  String _daysText(int left) {
    if (left == 0) return tr('due_today');
    if (left > 0) return tr('due_in_days').replaceFirst('{n}', '$left');
    return tr('due_overdue').replaceFirst('{n}', '${-left}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    return DribCard(
      decoration: glassDecoration(context),
      child: bills.isEmpty
          ? _emptyBody(theme)
          : Column(
              children: [
                for (var i = 0; i < bills.length; i++) ...[
                  _billRow(theme, bills[i], now, i),
                  if (i < bills.length - 1) const Divider(height: 1),
                ],
              ],
            ),
    );
  }

  Widget _emptyBody(ThemeData theme) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFDCE9FF),
            borderRadius: BorderRadius.circular(GlassRadius.md),
          ),
          child: const DuoIcon(
            AppIcons.calendar,
            size: 22,
            color: DribTokens.navy,
          ),
        ),
        const SizedBox(width: GlassSpace.sm),
        Expanded(
          child: Text(
            tr('reminder_empty'),
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }

  Widget _billRow(ThemeData theme, RecurringBill bill, DateTime now, int index) {
    final left = daysUntilDue(bill.nextDue, now) ?? 0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _chipBg[index % _chipBg.length],
                borderRadius: BorderRadius.circular(GlassRadius.md),
              ),
              child: const DuoIcon(
                AppIcons.bills,
                size: 22,
                color: DribTokens.navy,
              ),
            ),
            const SizedBox(width: GlassSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bill.label,
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${amt(bill.amount)} · ${_daysText(left)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu "gagal memuat, ketuk untuk coba lagi" (temuan #8): pola
/// ErrorView yang sama (pesan + tombol Coba lagi), versi ringkas yang
/// muat di dalam daftar kartu — bukan ErrorView halaman penuh.
class _LoadFailedCard extends StatelessWidget {
  final VoidCallback onRetry;

  const _LoadFailedCard({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DribCard(
      decoration: glassDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('beranda_err'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onRetry,
              child: Text(tr('retry')),
            ),
          ),
        ],
      ),
    );
  }
}
