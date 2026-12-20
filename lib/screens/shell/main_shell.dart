import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/services/announcement_notify.dart';
import 'package:ssr_space/services/announcement_service.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/auto_saved_notify.dart';
import 'package:ssr_space/services/budget_alert_notify.dart';
import 'package:ssr_space/services/foreground_track.dart';
import 'package:ssr_space/services/notif_track_service.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/realtime_sync.dart';
import 'package:ssr_space/services/share_intake.dart';
import 'package:ssr_space/services/pin_link_verify.dart';
import 'package:ssr_space/services/session_service.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/entity_sync.dart';
import 'package:ssr_space/services/tx_outbox.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/theme/glass.dart';
import 'package:ssr_space/screens/lainnya/ai_chat_screen.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';
import 'package:ssr_space/widgets/tx_detail_sheet.dart';
import 'package:ssr_space/widgets/double_back_guard.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';
import 'package:ssr_space/widgets/entry/voice_draft_sheet.dart';
import 'package:ssr_space/widgets/entry/ocr_scan_sheet.dart';
import 'package:ssr_space/screens/auth/lock_screen.dart';
import 'package:ssr_space/screens/auth/set_password_screen.dart';
import 'package:ssr_space/screens/beranda/beranda_screen.dart';
import 'package:ssr_space/screens/budget/budgets_screen.dart';
import 'package:ssr_space/screens/lainnya/other_screen.dart';
import 'package:ssr_space/screens/laporan/reports_screen.dart';
import 'package:ssr_space/screens/transaksi/transactions_screen.dart';

class MainShell extends StatefulWidget {
  final SessionService session;
  const MainShell({super.key, required this.session});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int index = 0;
  int _prevIndex = 0;
  bool _qaOpen = false;
  final berandaKey = GlobalKey<BerandaScreenState>();
  final budgetKey = GlobalKey<BudgetsScreenState>();
  final reportsKey = GlobalKey<ReportsScreenState>();
  final txKey = GlobalKey<TransactionsScreenState>();
  bool _resumed = true;
  bool _detailOpen = false;

  /// Timer start tertunda kerja latar (lihat initState).
  Timer? _deferredStart;

  /// F4 — reload tab bersyarat: tab yang sudah dimuat + belum kotor +
  /// masih dalam TTL tak dimuat ulang saat dipilih. [index] 0..3.
  /// Tab 0 dianggap sudah dimuat saat start (Beranda _load di initState).
  final _tabLoaded = [true, false, false, false];
  final _tabDirty = [false, false, false, false];
  final _tabLoadedAt = <DateTime?>[DateTime.now(), null, null, null];
  static const _tabTtl = Duration(seconds: 60);

  /// Throttle _reloadAll: paling cepat 1 tembakan per 500 ms; panggilan
  /// di dalam jendela hanya menandai kotor (dimuat saat tab dipilih).
  DateTime? _lastReloadAllAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // force: resubscribe bila stream sempat error / app resume dari background
    NotifTrack.ensureListening(force: true);
    unawaited(ForegroundTrack.syncFromPrefs());
    unawaited(_ensureRealtime());
    netOnline.addListener(_onNetChanged);
    TxOutbox.revision.addListener(_onOutboxChanged);
    EntitySync.remoteRevision.addListener(_onEntityRemote);
    // Kerja latar berat (rescan shade, pengumuman, flush outbox,
    // sinkron entitas cloud) ditunda sesudah Beranda tampil supaya
    // jalur unlock -> Beranda tidak berebut network/CPU dengan
    // sinkronisasi. Perilaku sama, hanya digeser ~0,7 dtk; listener
    // di atas tetap terpasang sejak awal.
    _deferredStart = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      // Rescan shade (throttle 60 dtk di dalam): notifikasi yang
      // masuk saat proses mati langsung diproses saat app dibuka.
      unawaited(NotifTrack.rescanOnForeground());
      // Pengumuman baru: notif sekali per id + badge hub (fail-silent).
      unawaited(_checkAnnouncements());
      // P0-2: antrean offline — flush saat start & online kembali.
      TxOutbox.start();
      // P1-6: sinkron target/utang/tagihan/patungan saat start.
      EntitySync.start();
    });
    // Probe kunci untuk ShareIntake (jalur hangat tak punya SessionService).
    ShareIntake.isLocked = () {
      final s = widget.session;
      return s.hasPin &&
          s.shouldRelock(
            timeout: Duration(minutes: lockTimeoutMinutes.value),
          );
    };
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkRecovery());
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkDetailThenQuick(),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _checkGuestMigration(),
    );
  }

  /// P0-3: tawaran pindah catatan tamu HANYA bila login datang dari
  /// banner guest (flag pending). Login biasa tidak melihat data guest.
  Future<void> _checkGuestMigration() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getBool('pin_offer_pending') ?? false) &&
          !widget.session.hasPin &&
          mounted) {
        await prefs.setBool('pin_offer_pending', false);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('pin_offer'))),
        );
      }
      if (!await guestMigrationPending() || !mounted) return;
      final store = await GuestStore.open();
      final pending = store.pendingMigration();
      final guestEntities = await EntitySync.guestEntityCount();
      if (pending.isEmpty && guestEntities == 0) {
        await setGuestMigrationPending(false);
        return;
      }
      if (!mounted) return;
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('gs_migrate_t')),
          content: Text(
            tr('gs_migrate_s')
                .replaceFirst('{n}', '${pending.length + guestEntities}'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('gs_migrate_no')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('gs_migrate_yes')),
            ),
          ],
        ),
      );
      if (yes != true) {
        // Tunda: flag dimatikan agar tak mengganggu tiap buka app;
        // data guest tetap lokal dan tak tampil di akun ini.
        await setGuestMigrationPending(false);
        return;
      }
      final orgId = await activeOrgId();
      if (orgId.isEmpty) return;
      final existing = await WalletService().list(orgId);
      final byName = {
        for (final w in existing) w.name.toLowerCase(): w.id,
      };
      final map = <String, String>{};
      for (final gw in store.wallets()) {
        map[gw.id] = byName[gw.name.toLowerCase()] ??
            await WalletService()
                .create(orgId, gw.name, gw.type, currency: gw.currency);
      }
      var moved = 0;
      final ordered = [...pending]
        ..sort((a, b) => (a.createdAt ?? '').compareTo(b.createdAt ?? ''));
      for (final t in ordered) {
        await TransactionService().add(
          orgId: orgId,
          type: t.type,
          amount: t.amount,
          walletId: t.walletId == null ? null : map[t.walletId],
          toWalletId: t.toWalletId == null ? null : map[t.toWalletId],
          category: t.category,
          note: t.note,
          date: t.date,
          createdAt: t.createdAt,
          title: t.title,
          tags: t.tags,
          currency: t.currency,
          amountOriginal: t.amountOriginal,
          amountTo: t.amountTo,
          fxRate: t.fxRate,
          feeAmount: t.feeAmount,
        );
        await store.markMigrated(t.id);
        moved++;
      }
      await store.clearAfterMigration();
      // Entitas tamu (target/utang/tagihan/patungan) ikut pindah ke
      // workspace akun lalu naik cloud lewat antrean sinkron.
      moved += await EntitySync.copyGuestToOrg(orgId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('gs_migrated').replaceFirst('{n}', '$moved')),
        ),
      );
      _reloadAll();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('gs_migrate_err'))),
        );
      }
    }
  }

  @override
  void dispose() {
    _deferredStart?.cancel();
    netOnline.removeListener(_onNetChanged);
    TxOutbox.revision.removeListener(_onOutboxChanged);
    EntitySync.remoteRevision.removeListener(_onEntityRemote);
    ShareIntake.isLocked = () => false;
    ShareIntake.detachWarm();
    unawaited(RealtimeSync.stop());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Internet kembali setelah offline: sinkron ulang semua tab.
  void _onNetChanged() {
    if (mounted && netOnline.value) {
      unawaited(TxOutbox.flush());
      _reloadAll();
    }
  }

  /// Pull entitas mengubah data lokal: muat ulang tab.
  void _onEntityRemote() {
    if (mounted) _reloadAll();
  }

  int _outboxWas = 0;
  void _onOutboxChanged() {
    final now = TxOutbox.pendingCount + TxOutbox.failedCount;
    if (_outboxWas > 0 && now == 0 && mounted) _reloadAll();
    _outboxWas = now;
  }

  /// Dialog operasi gagal sinkron: coba lagi / buang per catatan.
  /// Data tidak hilang diam-diam — keputusan selalu di user (P0-2).
  Future<void> _showOutboxFailed() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => ValueListenableBuilder<int>(
        valueListenable: TxOutbox.revision,
        builder: (ctx, _, _) {
          final failed = [
            for (final o in TxOutbox.cached)
              if (o.failed) o,
          ];
          return AlertDialog(
            title: Text(tr('ob_failed_t')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('ob_failed_s')),
                const SizedBox(height: 12),
                for (final o in failed)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${o.kind.name} · ${o.payload['note'] ?? o.payload['category'] ?? o.txId.substring(0, 8)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () => TxOutbox.discard(o.opId),
                        child: Text(tr('ob_discard')),
                      ),
                    ],
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(tr('close')),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  unawaited(TxOutbox.retryFailed());
                },
                child: Text(tr('ob_retry')),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Langganan realtime org aktif; ledakan event → muat ulang semua tab.
  /// Ganti workspace = MainShell baru → resubscribe otomatis.
  Future<void> _ensureRealtime() async {
    if (!mounted) return;
    try {
      final orgId = await activeOrgId();
      if (!mounted || orgId.isEmpty) return;
      await RealtimeSync.ensure(
        orgId,
        onBurst: () {
          if (mounted) _reloadAll();
        },
      );
    } catch (_) {}
  }

  /// Muat ulang semua tab (dipakai burst realtime).
  /// Debounce/throttle 500 ms + tandai semua tab kotor; yang dimuat
  /// ulang seketika hanya tab aktif — tab lain menyusul saat dipilih
  /// (lihat _reloadTab: flag kotor memaksa reload).
  void _reloadAll() {
    for (var i = 0; i < _tabDirty.length; i++) {
      _tabDirty[i] = true;
    }
    final last = _lastReloadAllAt;
    if (last != null &&
        DateTime.now().difference(last) <
            const Duration(milliseconds: 500)) {
      return;
    }
    _lastReloadAllAt = DateTime.now();
    _reloadTab(index, force: true);
  }

  /// Alert budget baru (mis. dicatat perangkat lain). Idempoten.
  Future<void> _checkBudgetAlerts() async {
    try {
      final orgId = await activeOrgId();
      if (!mounted || orgId.isEmpty) return;
      await BudgetAlertNotify.check(orgId);
    } catch (_) {}
  }

  /// Pengumuman baru: notif lokal sekali per id + segarkan angka badge di
  /// hub. Idempoten, fail-silent (RPC belum dimigrasi / offline aman).
  Future<void> _checkAnnouncements() async {
    try {
      await AnnouncementNotify.checkAndNotify();
      await refreshUnreadBadge();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _resumed = true;
      unawaited(_checkRelock());
      NotifTrack.ensureListening(force: true);
      unawaited(ForegroundTrack.syncFromPrefs());
      // Rescan shade (throttle 60 dtk di dalam) — lihat initState.
      unawaited(NotifTrack.rescanOnForeground());
      // Realtime bisa putus saat background: pastikan ulang + muat ulang
      // (reload ini juga fallback bila realtime mati total).
      unawaited(_ensureRealtime());
      // Alert budget baru dari perangkat lain (idempoten, fail-silent).
      unawaited(_checkBudgetAlerts());
      // Pengumuman baru + segarkan badge (idempoten, fail-silent).
      unawaited(_checkAnnouncements());
      unawaited(_checkDetailThenQuick());
      _checkRecovery();
      // Poll budget alerts tiap resume supaya banner/badge segar
      // walau tab Budget sedang tidak aktif.
      budgetKey.currentState?.reload();
      _reloadTab(index);
    } else {
      _resumed = false;
      widget.session.touch();
    }
  }

  /// Kunci ulang saat kembali dari background melewati timeout
  /// (hanya bila PIN terpasang). Sebelumnya shouldRelock tak dipanggil
  /// siapa pun — timeout 5 menit cuma tulisan.
  Future<void> _checkRelock() async {
    if (!mounted) return;
    final session = widget.session;
    if (!session.hasPin) return;
    if (!session.shouldRelock(
      timeout: Duration(minutes: lockTimeoutMinutes.value),
    )) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LockScreen(session: session),
      ),
    );
    session.touch();
    unawaited(_checkDetailThenQuick());
  }

  /// Detail dulu, quick-entry sesudahnya (SERIAL, anti-tumpuk sheet):
  /// _checkDetail mengklaim _detailOpen sinkron di entry; quick-entry
  /// jalan setelah detail selesai (ditutup/tanpa antrean). Tanpa interleave.
  Future<void> _checkDetailThenQuick() async {
    await _checkDetail();
    await _checkQuickEntry();
  }

  /// Konsumsi antrean quick-entry/share (dingin + hangat): buka sheet
  /// bila ada; tersimpan -> muat ulang semua tab. Dilewati bila detail
  /// tersimpan sedang dibuka (hindari tumpuk sheet dengan _checkDetail).
  Future<void> _checkQuickEntry() async {
    if (!mounted || _detailOpen) return;
    // Timeout lewat (relock tertunda) -> biarkan antre; dikonsumsi
    // resume berikutnya sesudah unlock (terkunci tak boleh buka sheet).
    final session = widget.session;
    if (session.hasPin &&
        session.shouldRelock(
          timeout: Duration(minutes: lockTimeoutMinutes.value),
        )) {
      return;
    }
    ShareIntake.attachWarm(context);
    final saved = await ShareIntake.consumeAll(context);
    if (saved && mounted) _reloadAll();
  }

  /// Link lupa-password diketuk saat app sudah masuk (hangat): arahkan ke
  /// layar password baru. Flag di-reset layar itu setelah tersimpan.
  void _checkRecovery() {
    if (!mounted || !passwordRecovery.value) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SetPasswordScreen(session: widget.session),
      ),
    );
  }

  /// Buka detail read-only bila ada ketuk notif tersimpan.  /// Prefs ditulis AutoSavedNotify saat notif tampil maupun diketuk.
  Future<void> _checkDetail() async {
    if (_detailOpen || !_resumed || !mounted) return;
    // Klaim sinkron SEBELUM await pertama: cegah interleave _checkQuickEntry
    // (keduanya dipicu bingkai/resume yang sama). finally mengembalikan.
    _detailOpen = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final txId = prefs.getString(AutoSavedNotify.lastDetailKey);
      if (txId == null || txId.isEmpty || !mounted) return;
      final orgId = await activeOrgId();
      if (orgId.isEmpty || !mounted) return;
      final tx = await TransactionService().getById(orgId, txId);
      await prefs.remove(AutoSavedNotify.lastDetailKey);
      if (!mounted) return;
      if (tx == null) return;
      final go = await showTxDetailSheet(context, tx, orgId);
      if (go == true && mounted) _select(1);
    } catch (_) {
    } finally {
      _detailOpen = false;
    }
  }

  /// FAB '+' tengah: buka sheet "Aksi Cepat" gaya SSR berisi 4 pintasan.
  /// - Tambah Transaksi -> entry sheet SSR.
  /// - Scan Struk -> entry sheet SSR + langsung picu scan struk.
  /// - Asisten Suara -> alur voice gaya SSR (listening -> draft -> simpan).
  /// - Chat AI -> route Mang AI (_openMangAi).
  Future<void> _openQuickActions() async {
    final act = await _showQuickActionsSheet();
    if (act == null || !mounted) return;
    switch (act) {
      case _QuickAction.addTx:
        // Nilai balik showSsrEntrySheet sengaja diabaikan agar aman
        // terhadap signature apapun dari TASK A; muat ulang selalu.
        await showSsrEntrySheet(context);
        if (mounted) _reloadAll();
        break;
      case _QuickAction.scan:
        // Sheet SSR sudah punya tombol kamera; autoScan langsung
        // membuka dialog sumber lalu scan (logika existing _scan).
        await showSsrEntrySheet(context, autoScan: true);
        if (mounted) _reloadAll();
        break;
      case _QuickAction.ocr:
        // Scan OCR on-device (tanpa AI/cloud): kamera/galeri -> parse -> draft.
        if (await openOcrFlow(context) && mounted) _reloadAll();
        break;
      case _QuickAction.voice:
        if (await openSsrVoiceFlow(context) && mounted) _reloadAll();
        break;
      case _QuickAction.chat:
        await _openMangAi();
        break;
    }
  }

  /// Sheet bawah "Aksi Cepat": 5 lingkaran pastel (ikon + label).
  /// Urutan muncul: tengah dulu lalu menyebar (index 2, 1, 3, 0, 4);
  /// satu AnimationController 380ms (scale + fade), tetap ringan.
  Future<_QuickAction?> _showQuickActionsSheet() async {
    SsrHaptics.light();
    setState(() => _qaOpen = true);
    try {
      return await showModalBottomSheet<_QuickAction>(
        context: context,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        showDragHandle: false,
        sheetAnimationStyle: AnimationStyle(
          duration: SsrMotion.dur(context, SsrMotion.sheet),
          reverseDuration:
              SsrMotion.dur(context, SsrMotion.exitOf(SsrMotion.sheet)),
          curve: SsrMotion.enter,
          reverseCurve: SsrMotion.exit,
        ),
      builder: (ctx) => _QaSheet(
        items: [
          _QaItem(_QuickAction.addTx, tr('qa_add_tx'),
              'assets/illustrations/clay_quick_add.png'),
          _QaItem(_QuickAction.scan, tr('qa_scan'),
              'assets/illustrations/clay_quick_scan.png'),
          _QaItem(_QuickAction.ocr, tr('qa_ocr'),
              'assets/illustrations/clay_quick_ocr.png'),
          _QaItem(_QuickAction.voice, tr('qa_voice'),
              'assets/illustrations/clay_quick_voice.png'),
          _QaItem(_QuickAction.chat, tr('qa_chat'),
              'assets/illustrations/clay_quick_chat.png'),
        ],
          onSelect: (act) => Navigator.pop(ctx, act),
        ),
      );
    } finally {
      if (mounted) setState(() => _qaOpen = false);
    }
  }

  /// Profil dibuka sebagai route (bukan tab): avatar kiri-atas Beranda.
  /// Kembali dari Profil = muat ulang tab aktif (pengaturan bisa berubah).
  Future<void> _openProfil() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OtherScreen(session: widget.session),
      ),
    );
    if (mounted) _reloadTab(index, force: true);
  }

  /// Mang AI dibuka sebagai route (bukan tab): dari sheet Aksi Cepat.
  /// Kembali = muat ulang tab aktif.
  Future<void> _openMangAi() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AiChatScreen()),
    );
    if (mounted) _reloadTab(index, force: true);
  }

  void _select(int i) {
    if (i != index) SsrHaptics.selection();
    setState(() {
      _prevIndex = index;
      index = i;
    });
    _reloadTab(i);
  }

  /// Muat ulang tab yang dibuka supaya data baru (otomatis/manual)
  /// langsung tampil tanpa keluar-masuk app.
  ///
  /// Bersyarat (F4): dilewati bila tab sudah dimuat, belum kotor, dan
  /// load terakhir masih dalam TTL 60 dtk — pindah tab saat itu hanya
  /// ganti [index] (IndexedStack sudah menyimpan state tab). [force]
  /// dipakai pemanggil eksplisit (simpan / _reloadAll); kotor juga
  /// memaksa reload segar (Beranda dilewati cache TTL-nya).
  void _reloadTab(int i, {bool force = false}) {
    if (!force) {
      final at = _tabLoadedAt[i];
      final fresh = _tabLoaded[i] &&
          !_tabDirty[i] &&
          at != null &&
          DateTime.now().difference(at) < _tabTtl;
      if (fresh) return;
    }
    final wasDirty = _tabDirty[i];
    _tabDirty[i] = false;
    _tabLoaded[i] = true;
    _tabLoadedAt[i] = DateTime.now();
    if (i == 0) berandaKey.currentState?.reload(force: force || wasDirty);
    if (i == 1) txKey.currentState?.reload();
    if (i == 2) budgetKey.currentState?.reload();
    if (i == 3) reportsKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    // +364: double-back keluar hanya di root shell ini.
    return DoubleBackGuard(
      child: Stack(
      children: [
        const Positioned.fill(child: MeshBackground()),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: netOnline,
                builder: (context, online, _) => online
                    ? const SizedBox.shrink()
                    : _OfflineBar(onRetry: () => _reloadAll()),
              ),
              ValueListenableBuilder<int>(
                valueListenable: TxOutbox.revision,
                builder: (context, _, _) {
                  final failed = TxOutbox.failedCount;
                  final pending = TxOutbox.pendingCount;
                  if (failed == 0 && pending == 0) {
                    return const SizedBox.shrink();
                  }
                  return _OutboxBar(
                    failed: failed,
                    pending: pending,
                    onTap: failed > 0 ? _showOutboxFailed : null,
                  );
                },
              ),
              ValueListenableBuilder<int>(
                valueListenable: EntitySync.revision,
                builder: (context, _, _) {
                  final pending = EntitySync.pendingCount;
                  final failed = EntitySync.lastFailed;
                  if (pending == 0 && !failed) {
                    return const SizedBox.shrink();
                  }
                  return _EntitySyncBar(
                    pending: pending,
                    failed: failed,
                    onTap: () => unawaited(EntitySync.syncNow()),
                  );
                },
              ),
              Expanded(
                child: ValueListenableBuilder<bool>(
                  valueListenable: maskAmounts,
                  builder: (context, masked, child) => SsrTabStack(
                    index: index,
                    direction: index >= _prevIndex ? 1 : -1,
                    children: [
                      BerandaScreen(
                        key: berandaKey,
                        onCatat: () {
                          unawaited(() async {
                            await showSsrEntrySheet(context);
                            if (mounted) _reloadAll();
                          }());
                        },
                        onBudget: () => _select(2),
                        onLaporan: () => _select(3),
                        onProfil: _openProfil,
                        onMangAi: _openMangAi,
                      ),
                  TransactionsScreen(key: txKey, embeddedInShell: true),
                  BudgetsScreen(key: budgetKey, embeddedInShell: true),
                  ReportsScreen(key: reportsKey, embeddedInShell: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: _GlassTabPill(
            index: index,
            qaOpen: _qaOpen,
            onSelect: _select,
            onAdd: _openQuickActions,
          ),
        ),
      ],
      ),
    );
  }
}


/// Pilihan item sheet Aksi Cepat (FAB '+').
enum _QuickAction { addTx, scan, ocr, voice, chat }

/// Item sheet aksi cepat: ikon clay hitam-putih (+346).
class _QaItem {
  final _QuickAction action;
  final String label;
  final String asset;
  const _QaItem(this.action, this.label, this.asset);
}

/// Sheet aksi cepat 5 item dengan stagger animasi (1 AnimationController,
/// 380ms). Urutan muncul: tengah dulu (index 2), lalu 1, 3, 0, 4 menyebar.
/// Ikon clay hitam-putih (+346) di tile abu/charcoal ikut tema; label
/// memakai lebar kolom penuh (Expanded) agar tak terpotong di tepi.
class _QaSheet extends StatefulWidget {
  final List<_QaItem> items;
  final ValueChanged<_QuickAction?> onSelect;
  const _QaSheet({required this.items, required this.onSelect});
  @override
  State<_QaSheet> createState() => _QaSheetState();
}

class _QaSheetState extends State<_QaSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: SsrMotion.standard + SsrMotion.staggerStep * 4,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (SsrMotion.reduced(context)) {
        _controller.value = 1;
      } else {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Urutan stagger: tengah (2) dulu, lalu menyebar (1, 3, 0, 4).
  int _orderIndex(int i) {
    const order = [2, 1, 3, 0, 4];
    return order.indexOf(i);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: DribTokens.cardOf(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(SsrRadius.hero),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 28),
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
          Text(
            tr('qa_sheet_title'),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                Expanded(child: _staggerItem(widget.items[i], i)),
            ],
          ),
        ],
      ),
    );
  }

  /// Satu item clay dengan animasi stagger (scale + fade).
  Widget _staggerItem(_QaItem it, int index) {
    final step = _orderIndex(index) / widget.items.length;
    final start = (step * 0.6).clamp(0.0, 0.6);
    final anim = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, (start + 0.4).clamp(0.0, 1.0),
          curve: SsrMotion.enter),
    );
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: anim,
      builder: (ctx, _) {
        final t = anim.value;
        return Opacity(
          opacity: t,
          child: Transform.scale(
            scale: 0.92 + 0.08 * t,
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => widget.onSelect(it.action),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF2C2C2C)
                              : const Color(0xFFEDEDED),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Center(
                          child: Image.asset(
                            it.asset,
                            width: 42,
                            height: 42,
                            fit: BoxFit.contain,
                            cacheWidth: 126,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        it.label,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.15,
                          color: Theme.of(ctx).colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Strip offline global: data terakhir tersimpan + tombol muat ulang.
/// Muncul bila panggilan jaringan gagal (tanpa plugin konektivitas).
/// Banner antrean sinkron (P0-2): tenang saat menunggu, tegas saat
/// gagal. Hilang sendiri saat antrean bersih.
class _OutboxBar extends StatelessWidget {
  final int failed;
  final int pending;
  final VoidCallback? onTap;
  const _OutboxBar({required this.failed, required this.pending, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFailed = failed > 0;
    final color = isFailed
        ? (theme.brightness == Brightness.dark
            ? AppColors.destructiveTextD
            : AppColors.destructiveTextL)
        : theme.colorScheme.primary;
    final text = isFailed
        ? tr('ob_banner_failed').replaceFirst('{n}', '$failed')
        : tr('ob_banner').replaceFirst('{n}', '$pending');
    return Material(
      color: color.withValues(alpha: 0.12),
      child: InkWell(
        onTap: onTap,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bar tenang sinkron entitas lokal: hanya tampil saat ada antrean
/// atau gagal; data lokal selalu utuh, ketuk = coba lagi.
class _EntitySyncBar extends StatelessWidget {
  final int pending;
  final bool failed;
  final VoidCallback onTap;
  const _EntitySyncBar({
    required this.pending,
    required this.failed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = failed
        ? (theme.brightness == Brightness.dark
            ? AppColors.destructiveTextD
            : AppColors.destructiveTextL)
        : theme.colorScheme.primary;
    final text = failed
        ? tr('es_banner_failed')
        : tr('es_banner').replaceFirst('{n}', '$pending');
    return Material(
      color: color.withValues(alpha: 0.12),
      child: InkWell(
        onTap: onTap,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineBar extends StatelessWidget {
  final VoidCallback onRetry;

  const _OfflineBar({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final destructive =
        Theme.of(context).brightness == Brightness.dark
            ? AppColors.destructiveTextD
            : AppColors.destructiveTextL;
    return Container(
      width: double.infinity,
      color: destructive.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('off_s'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: destructive),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
              child: Text(tr('off_retry')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill tab melayang kaca: permukaan gradasi glassBar ke glassFillSoft
/// dengan border glassBorder dan satu bayangan hero, di atas mesh shell.
/// Chat AI tidak lagi di navbar; dibuka dari sheet "Aksi Cepat" ('+')
/// di slot tengah pill.
class _GlassTabPill extends StatelessWidget {
  final int index;
  final bool qaOpen;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  const _GlassTabPill({
    required this.index,
    this.qaOpen = false,
    required this.onSelect,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Indikator aktif hitam-putih (+346): terang pill hitam, gelap
    // pill putih; nol hijau di nav.
    final ink = dark ? Colors.white : Colors.black;
    final pillRadius = BorderRadius.circular(SsrRadius.pill);
    // Lapisan ripple: bayangan hero di Container transparan luar supaya
    // tidak terpotong Material, Material transparan jadi alas, Ink
    // gradasi kaca di atasnya di bawah splash tab, dan lingkaran '+'
    // lewat Ink di dalam InkWell-nya sendiri.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: pillRadius,
            boxShadow: Ind.heroShadow(dark),
          ),
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: pillRadius),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: dark
                      ? const [Ind.glassBarD, Ind.glassFillSoftD]
                      : const [Ind.glassBarL, Ind.glassFillSoftL],
                ),
                border: Border.all(
                  color: dark ? Ind.glassBorderD : Ind.glassBorderL,
                  width: 0.5,
                ),
                borderRadius: pillRadius,
              ),
              child: SizedBox(
                height: 60,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Indikator pill meluncur di belakang tab aktif:
                    // 4 slot nav sama lebar + slot FAB 56 di tengah.
                    final navW = (constraints.maxWidth - 56) / 4;
                    final lefts = [0.0, navW, navW * 2 + 56, navW * 3 + 56];
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration:
                              SsrMotion.dur(context, SsrMotion.standard),
                          curve: SsrMotion.move,
                          left: lefts[index] + 6,
                          top: 6,
                          width: navW - 12,
                          height: 48,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: ink,
                              borderRadius: pillRadius,
                            ),
                          ),
                        ),
                        Row(
                          children: [
                    _NavBtn(
                      asset: 'assets/illustrations/clay_nav_home.png',
                      label: tr('nav_beranda'),
                      selected: index == 0,
                      onTap: () => onSelect(0),
                    ),
                    _NavBtn(
                      asset: 'assets/illustrations/clay_nav_tx.png',
                      label: tr('nav_transaksi'),
                      selected: index == 1,
                      onTap: () => onSelect(1),
                    ),
                    SizedBox(
                      width: 56,
                      height: 60,
                      child: Center(
                        child: Tooltip(
                          message: tr('qa_sheet_title'),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onAdd,
                            child: AnimatedRotation(
                              turns: qaOpen ? 0.125 : 0,
                              duration: SsrMotion.dur(
                                context,
                                SsrMotion.standard,
                              ),
                              curve: SsrMotion.move,
                              child: Image.asset(
                                'assets/illustrations/clay_nav_add.png',
                                width: 48,
                                height: 48,
                                fit: BoxFit.contain,
                                cacheWidth: 144,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _NavBtn(
                      asset: 'assets/illustrations/clay_nav_budget.png',
                      label: tr('nav_budget'),
                      selected: index == 2,
                      onTap: () => onSelect(2),
                    ),
                            _NavBtn(
                              asset: 'assets/illustrations/clay_nav_reports.png',
                              label: tr('nav_laporan'),
                              selected: index == 3,
                              onTap: () => onSelect(3),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


/// Satu tombol tab: ikon clay hitam-putih 26 + label 10 (+346).
/// Terpilih: pill ink di belakang (AnimatedPositioned shell), ikon
/// penuh + skala 1,08, label kontras pill; lain: ikon opacity 0,55,
/// label sekunder. Nol hijau.
class _NavBtn extends StatelessWidget {
  final String asset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavBtn({
    required this.asset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final labelColor = selected
        ? (dark ? Colors.black : Colors.white)
        : (dark ? Ind.secondaryD : Ind.secondaryL);
    return Expanded(
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 60,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.08 : 1.0,
                duration: SsrMotion.dur(context, SsrMotion.micro),
                curve: SsrMotion.enter,
                child: Opacity(
                  opacity: selected ? 1.0 : 0.55,
                  child: Image.asset(
                    asset,
                    width: 26,
                    height: 26,
                    fit: BoxFit.contain,
                    cacheWidth: 78,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: labelColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
