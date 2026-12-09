import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:notification_listener_service/notification_listener_service.dart';
import 'package:notification_listener_service/notification_event.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ssr_space/services/error_reporter.dart';
import 'package:ssr_space/utils/diag_log.dart';
import 'package:ssr_space/services/auto_saved_notify.dart';
import 'package:ssr_space/services/budget_alert_notify.dart';
import 'package:ssr_space/services/notif_parse.dart';
import 'package:ssr_space/services/today_widget.dart';
import 'package:ssr_space/services/transfer_detect.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/services/plan_limits.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/pg_trigger_codes.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/wallet_match.dart';
import 'package:ssr_space/services/wallet_service.dart';

/// Channel mentah plugin: API `isServiceConnected` / `reconnectService` /
/// `forceRequestRebind` / `getActiveNotifications` TIDAK diekspose ke Dart API
/// pub.dev, hanya ke MethodChannel.
const MethodChannel nlsChannel = MethodChannel(
  'x-slayer/notifications_channel',
);

/// Status scan dari kode error MethodChannel: jangan palsu jadi
/// “tidak ada notif” bila service memang mati.
String scanErrorStatus(String code, {String? message}) {
  if (code == 'ServiceUnavailable') {
    return tr('svc_scan_unavail');
  }
  if (code == 'REBIND_ERROR' || code == 'RECONNECT_ERROR') {
    return tr('svc_rebind');
  }
  if (code == 'API_LEVEL') {
    return tr('svc_apilevel');
  }
  return tr('svc_scanfail').replaceFirst('{m}', message ?? code);
}

/// Pilih waktu notif: `postTime` plugin bila valid, selain itu `fallback`.
DateTime eventTime(int timestampMs, {DateTime? fallback}) {
  if (timestampMs > 0) {
    return DateTime.fromMillisecondsSinceEpoch(timestampMs);
  }
  return fallback ?? DateTime.now();
}

/// Label baris status di UI Pelacakan otomatis.
String connectionLabel({
  required bool permissionGranted,
  required bool serviceConnected,
}) {
  if (!permissionGranted) return tr('svc_noperm');
  if (!serviceConnected) {
    return tr('svc_disconnected');
  }
  return tr('svc_connected');
}

/// Status baris recent saat insert transaksi ditolak server.
/// RATE_LIMITED = trigger rate limit auto-insert (migration_11).
/// QUOTA_EXCEEDED = trigger kuota paket (migration_17).
String saveErrorStatus(PostgrestException err) {
  if (pgIsRateLimited(err)) {
    return tr('svc_rate');
  }
  if (pgIsQuotaExceeded(err)) {
    return tr('q_auto')
        .replaceFirst('{n}', '${PlanLimits.freeAutoPerMonth}');
  }
  // Mode bendahara: tulis member ditolak RLS — status jujur, tanpa retry.
  if (err.code == '42501') return tr('sp_only_treasurer');
  if (err.code == '23505') return tr('svc_dup');
  return tr('svc_savefail').replaceFirst('{c}', err.code ?? 'error');
}

class CapturedNotif {
  final String package;
  final String? appLabel;
  final String title;
  final String content;
  final DateTime at;
  final double? amount;
  String? type;
  String? status;
  CapturedNotif(
    this.package,
    this.appLabel,
    this.title,
    this.content, {
    DateTime? at,
  }) : at = at ?? DateTime.now(),
       amount = parseNotifAmount('$title $content'),
       type = classifyNotif('$title $content');
}

class NotifTrack {
  static bool _started = false;
  static StreamSubscription<ServiceNotificationEvent>? _sub;
  static final List<CapturedNotif> recent = [];
  static const ownPackage = 'com.ssr.space.ssr_space';

  /// Throttle rescan shade: terakhir kali [refreshActive] benar-benar
  /// memindai (bukan saat dilewati throttle).
  static DateTime? _lastScan;

  /// Throttle [rescanOnForeground]: terakhir kali rescan latar dipanggil.
  static DateTime? _lastRescan;

  /// Watchdog koneksi listener: tick 2 menit, hidup selama proses hidup.
  static Timer? _watchdog;

  /// Percobaan resubscribe beruntun sesudah stream error/done.
  /// Maks 3, lalu serahkan ke watchdog + laporkan.
  static int _streamRetries = 0;
  static const int _maxStreamRetries = 3;

  /// Antrean persisten event tertahan (SharedPreferences JSON).
  /// Kunci + cap sama dengan cap `recent` (20).
  static const heldQueueKey = 'notif_held_queue';
  static const int _heldCap = 20;

  /// Rantai tulis antrean: serialisasi read-modify-write SharedPreferences
  /// supaya event beruntun tidak saling menimpa antrean.
  static Future<void> _heldWriteChain = Future.value();

  static Future<bool> permissionGranted() async {
    if (!Platform.isAndroid) return false;
    try {
      return await NotificationListenerService.isPermissionGranted();
    } catch (_) {
      return false;
    }
  }

  /// Service NotificationListener benar-benar bound? (bukan sekadar izin OS)
  static Future<bool> isServiceConnected() async {
    if (!Platform.isAndroid) return false;
    try {
      final ok = await nlsChannel.invokeMethod('isServiceConnected');
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Paksa rebind + toggle component agar system bind ulang listener.
  static Future<void> reconnectService() async {
    if (!Platform.isAndroid) return;
    try {
      await nlsChannel.invokeMethod('forceRequestRebind');
    } catch (err) {
      debugPrint('rebind: $err');
    }
    try {
      await nlsChannel.invokeMethod('reconnectService');
    } catch (err) {
      debugPrint('reconnect: $err');
    }
  }

  static Future<void> requestPermission() async {
    try {
      await NotificationListenerService.requestPermission();
    } catch (_) {}
    await ensureListening(force: true);
  }

  /// (Re)subscribe stream. Aman dipanggil ulang, subscription lama dibatalkan
  /// bila handle sudah basi (mis. setelah grant izin / resume).
  /// Stream yang putus dijadwalkan resubscribe (5 dtk, maks 3 beruntun),
  /// lalu diserahkan ke watchdog 2 menit. Watchdog dimulai dari sini
  /// bila `track_master` ON + sesi aktif.
  static Future<void> ensureListening({bool force = false}) async {
    if (!Platform.isAndroid) return;
    if (_started && !force) return;
    try {
      await _sub?.cancel();
    } catch (_) {}
    _sub = null;
    _started = false;
    try {
      _sub = NotificationListenerService.notificationsStream.listen(
        _onEvent,
        onError: (Object err) {
          _started = false;
          _scheduleStreamRetry(err);
        },
        onDone: () {
          _started = false;
          _scheduleStreamRetry(null);
        },
      );
      _started = true;
      _streamRetries = 0;
      DiagLog.write('DIAG notif ensureListening ok');
      unawaited(_ensureNativeConnected());
      unawaited(_maybeStartWatchdog());
    } catch (err) {
      DiagLog.write('DIAG notif ensureListening gagal: $err');
      debugPrint('track listen gagal: $err');
      _started = false;
    }
  }

  /// Retry resubscribe 5 detik sesudah stream error/done, maks 3 beruntun.
  /// Sesudah itu serahkan ke watchdog berkala + laporkan (tanpa isi notif).
  static void _scheduleStreamRetry(Object? err) {
    if (_streamRetries >= _maxStreamRetries) {
      unawaited(
        ErrorReporter.capture(
          err ?? StateError('notif stream closed'),
          StackTrace.current,
          context: 'notif_watchdog',
        ),
      );
      return;
    }
    _streamRetries++;
    Future.delayed(const Duration(seconds: 5), () {
      if (!_started) unawaited(ensureListening(force: true));
    });
  }

  /// Mulai watchdog 2 menit bila `track_master` ON + sesi aktif.
  /// Guard static: timer yang sama tidak dibuat dua kali.
  static Future<void> _maybeStartWatchdog() async {
    if (_watchdog != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('track_master') ?? false)) return;
      if (SupabaseConfig.client.auth.currentSession == null) return;
    } catch (_) {
      // best-effort: gagal baca prefs/sesi = jangan mulai watchdog.
      return;
    }
    _watchdog = Timer.periodic(
      const Duration(minutes: 2),
      (_) => unawaited(_watchdogTick()),
    );
  }

  /// Satu tick watchdog: service putus → rebind + resubscribe; service
  /// nyambung tapi stream mati → resubscribe. Master OFF / sesi habis →
  /// watchdog berhenti sendiri (dibangkitkan lagi oleh `ensureListening`
  /// berikutnya saat MainShell init/resume).
  static Future<void> _watchdogTick() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('track_master') ?? false)) {
        _stopWatchdog();
        return;
      }
      if (SupabaseConfig.client.auth.currentSession == null) {
        _stopWatchdog();
        return;
      }
      if (!await isServiceConnected()) {
        await reconnectService();
        await ensureListening(force: true);
      } else if (!_started) {
        await ensureListening(force: true);
      }
    } catch (err, st) {
      // best-effort: watchdog tidak boleh crash; laporkan ringkas.
      unawaited(ErrorReporter.capture(err, st, context: 'notif_watchdog'));
    }
  }

  static void _stopWatchdog() {
    _watchdog?.cancel();
    _watchdog = null;
  }

  /// Izin boleh aktif tapi service unbound (OEM kill) → stream + scan mati.
  static Future<void> _ensureNativeConnected() async {
    try {
      if (!await permissionGranted()) return;
      if (await isServiceConnected()) return;
      await reconnectService();
    } catch (err) {
      debugPrint('ensure native: $err');
    }
  }

  static bool get isListening => _started;

  /// Scan notifikasi yang masih aktif di shade. Return status singkat
  /// untuk UI, bedakan "service mati" vs "shade kosong".
  /// Throttle internal 60 detik: dipanggil beruntun (mis. tiap resume)
  /// mengembalikan [tr] `svc_scan_recent` tanpa memindai ulang.
  /// Status hasil menyebut jumlah tersimpan vs ditahan rate-limit/kuota
  /// bila bisa dibedakan dari status tiap item.
  static Future<String> refreshActive() async {
    if (!Platform.isAndroid) return tr('svc_notandroid');
    if (!await permissionGranted()) return tr('svc_noperm');
    final now = DateTime.now();
    if (_lastScan != null &&
        now.difference(_lastScan!) < const Duration(seconds: 60)) {
      return tr('svc_scan_recent');
    }

    if (!await isServiceConnected()) {
      await reconnectService();
      for (var i = 0; i < 3; i++) {
        await Future.delayed(const Duration(milliseconds: 700));
        if (await isServiceConnected()) break;
      }
      if (!await isServiceConnected()) {
        // reconnectService gagal 3x: laporkan tanpa isi notifikasi.
        unawaited(
          ErrorReporter.capture(
            StateError('reconnectService gagal 3x: ServiceUnavailable'),
            StackTrace.current,
            context: 'notif_refresh',
          ),
        );
        return scanErrorStatus('ServiceUnavailable');
      }
    }

    try {
      final dynamic raw = await nlsChannel.invokeMethod(
        'getActiveNotifications',
      );
      if (raw is! List) return tr('svc_scan_fail');
      _lastScan = now;
      var seen = 0;
      var saved = 0;
      var heldRate = 0;
      var heldQuota = 0;
      final rateStatus = tr('svc_rate');
      final quotaStatus = tr('q_auto').replaceFirst(
        '{n}',
        '${PlanLimits.freeAutoPerMonth}',
      );
      for (final item in raw) {
        if (item is! Map) continue;
        seen++;
        final n = await _onEvent(_eventFromActiveMap(item));
        if (n == null) continue;
        if (n.status == tr('st_saved')) {
          saved++;
        } else if (n.status == rateStatus) {
          heldRate++;
        } else if (n.status == quotaStatus) {
          heldQuota++;
        }
      }
      if (seen == 0 && !await isServiceConnected()) {
        return scanErrorStatus('ServiceUnavailable');
      }
      if (seen == 0) return tr('svc_scan_active_none');
      final found = tr('svc_scan_found').replaceFirst('{n}', '$seen');
      if (heldRate == 0 && heldQuota == 0) return found;
      final parts = <String>['${tr('st_saved')}: $saved'];
      if (heldRate > 0) parts.add('$rateStatus ($heldRate)');
      if (heldQuota > 0) parts.add('$quotaStatus ($heldQuota)');
      return '$found • ${parts.join(' • ')}';
    } on PlatformException catch (err) {
      if (!await isServiceConnected()) {
        unawaited(
          ErrorReporter.capture(
            StateError('refreshActive ServiceUnavailable: ${err.code}'),
            StackTrace.current,
            context: 'notif_refresh',
          ),
        );
        return scanErrorStatus('ServiceUnavailable');
      }
      return scanErrorStatus(err.code, message: err.message);
    } catch (err) {
      debugPrint('refreshActive: $err');
      if (!await isServiceConnected()) {
        return scanErrorStatus('ServiceUnavailable');
      }
      return tr('svc_scan_fail');
    }
  }

  /// Rescan shade saat app kembali foreground (dipanggil MainShell +
  /// sinyal isolate foreground). Diam-diam, tanpa UI.
  /// Throttle 60 detik ([_lastRescan]); [refreshActive] sendiri juga
  /// di-throttle 60 detik, jadi pemanggilan beruntun aman.
  static Future<void> rescanOnForeground() async {
    final now = DateTime.now();
    if (_lastRescan != null &&
        now.difference(_lastRescan!) < const Duration(seconds: 60)) {
      return;
    }
    _lastRescan = now;
    await loadHeldQueue();
    await refreshActive();
  }

  /// Map hasil `getActiveNotificationData` (Java) → event Dart.
  /// Jangan pakai `ServiceNotificationEvent.fromMap` plugin: field
  /// `haveExtraPicture` tidak diisi native → TypeError non-nullable bool.
  static ServiceNotificationEvent _eventFromActiveMap(
    Map<dynamic, dynamic> raw,
  ) {
    String s(Object? v) => v?.toString() ?? '';
    return ServiceNotificationEvent(
      id: (raw['id'] as num?)?.toInt() ?? -1,
      title: s(raw['title']),
      canReply: false,
      haveExtraPicture: false,
      hasRemoved: false,
      packageName: s(raw['packageName']),
      content: s(raw['content']),
      onGoing: raw['onGoing'] == true,
      timestamp: (raw['postTime'] as num?)?.toInt() ?? 0,
      appIcon: null,
      extrasPicture: null,
      largeIcon: null,
    );
  }

  static void _remember(CapturedNotif n) {
    recent.removeWhere(
      (e) =>
          e.package == n.package &&
          e.title == n.title &&
          e.content == n.content,
    );
    recent.insert(0, n);
    if (recent.length > 20) recent.removeLast();
    // Event tertahan juga disimpan persisten (fire-and-forget) supaya
    // tidak hilang bila proses mati sebelum user memetakan dompet /
    // menekan Simpan manual. Dedup server tidak diubah.
    if (_isHeldStatus(n.status)) unawaited(_enqueueHeld(n));
  }

  /// Status yang berarti "tertahan, coba lagi nanti" (bukan final).
  static bool _isHeldStatus(String? s) {
    if (s == null || s.isEmpty) return false;
    if (s == tr('st_need_wallet') ||
        s == tr('st_unread') ||
        s == tr('st_nologin') ||
        s == tr('st_noorg') ||
        s == tr('st_pending_settle') ||
        s == tr('svc_rate')) {
      return true;
    }
    final quota = tr(
      'q_auto',
    ).replaceFirst('{n}', '${PlanLimits.freeAutoPerMonth}');
    return s == quota;
  }

  static Map<String, dynamic> _heldJson(CapturedNotif n) => {
    'package': n.package,
    'title': n.title,
    'content': n.content,
    'at': n.at.toIso8601String(),
    'appLabel': n.appLabel,
    'amount': n.amount,
    'type': n.type,
    'status': n.status,
    'hash': notifHash(n.package, n.title, n.content, at: n.at),
  };

  static CapturedNotif? _heldFromJson(Map<String, dynamic> m) {
    try {
      final storedLabel = m['appLabel'] as String?;
      final n = CapturedNotif(
        (m['package'] ?? '').toString(),
        (storedLabel == null || storedLabel.isEmpty) ? null : storedLabel,
        (m['title'] ?? '').toString(),
        (m['content'] ?? '').toString(),
        at: DateTime.tryParse((m['at'] ?? '').toString()) ?? DateTime.now(),
      );
      n.type = m['type'] as String? ?? n.type;
      n.status = m['status'] as String?;
      return n;
    } catch (_) {
      // best-effort: satu entri rusak jangan menggagalkan antrean.
      return null;
    }
  }

  static List<Map<String, dynamic>> _decodeHeld(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>().map((m) {
        return m.map((k, v) => MapEntry(k.toString(), v));
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Simpan event tertahan ke antrean persisten (cap 20, terbaru dulu).
  /// Rantai tulis diserialisasi supaya event beruntun tidak saling timpa.
  static Future<void> _enqueueHeld(CapturedNotif n) {
    _heldWriteChain = _heldWriteChain.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final items = _decodeHeld(prefs.getString(heldQueueKey));
        final entry = _heldJson(n);
        items.removeWhere((m) => m['hash'] == entry['hash']);
        items.insert(0, entry);
        if (items.length > _heldCap) items.removeRange(_heldCap, items.length);
        await prefs.setString(heldQueueKey, jsonEncode(items));
      } catch (_) {
        // best-effort: antrean gagal tulis = perilaku lama (RAM saja).
        debugPrint('held queue enqueue gagal');
      }
    });
    return _heldWriteChain;
  }

  /// Hapus satu entri antrean bila insert akhirnya berhasil (cocok hash).
  /// Dipanggil fire-and-forget dari `_onEvent` (tersimpan/duplikat) dan
  /// [forceSave]. Jangan ubah perilaku dedup server.
  static Future<void> removeHeldByHash(String hash) {
    _heldWriteChain = _heldWriteChain.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final items = _decodeHeld(prefs.getString(heldQueueKey));
        final before = items.length;
        items.removeWhere((m) => m['hash'] == hash);
        if (items.length != before) {
          await prefs.setString(heldQueueKey, jsonEncode(items));
        }
      } catch (_) {
        debugPrint('held queue remove gagal');
      }
    });
    return _heldWriteChain;
  }

  /// Muat antrean persisten ke [recent] bila `recent` kosong (mis. proses
  /// sempat mati). Dipanggil [rescanOnForeground] + layar settings `_load`.
  /// Tidak menyentuh server; tombol Simpan manual tetap dari `recent`.
  static Future<void> loadHeldQueue() async {
    if (recent.isNotEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final items = _decodeHeld(prefs.getString(heldQueueKey));
      for (final m in items) {
        final n = _heldFromJson(m);
        if (n != null) recent.add(n);
      }
      if (recent.length > 20) recent.removeRange(20, recent.length);
    } catch (_) {
      // best-effort: antrean rusak = recent tetap kosong.
      debugPrint('held queue load gagal');
    }
  }

  /// Pref key: wallet yang menerima transaksi dari app ini.
  static String walletPrefKey(String label) => 'track_wallet_$label';

  /// Pref key: kategori belanja (opsional), bukan nama app.
  static String catPrefKey(String label) => 'track_cat_$label';

  /// NICE-TO-HAVE #N7: memo memori hasil resolveWalletId (org+label -> id).
  /// Cache-miss sebelumnya = query full wallets tiap notifikasi masuk.
  /// TTL 60 detik: rename dompet paling lambat 60 dtk terasa di auto-match;
  /// mapping eksplisit via prefs selalu diutamakan (tanpa memo).
  static final Map<String, ({String? id, DateTime at})> _walletMemo = {};

  static Future<String?> resolveWalletId(
    String orgId,
    String label,
    SharedPreferences prefs,
  ) async {
    // 1) Mapping eksplisit selalu menang (pilihan sadar user di dropdown).
    final mapped = prefs.getString(walletPrefKey(label));
    if (mapped != null && mapped.isNotEmpty) return mapped;
    final key = orgId + String.fromCharCode(124) + label.toLowerCase();
    final hit = _walletMemo[key];
    if (hit != null &&
        DateTime.now().difference(hit.at) < const Duration(seconds: 60)) {
      return hit.id;
    }
    String? found;
    try {
      final wallets = await WalletService().list(orgId);
      // 2) Satu sumber kebenaran: lib/services/wallet_match.dart
      // (persis → contains → alias; alias myBCA→bca DIHAPUS,
      // alias blu = ['blu'] saja).
      final refs = wallets
          .map((w) => (id: w.id, name: w.name))
          .toList();
      found = matchWalletName(label, refs);
      // 3) Satu dompet diklaim 2+ label (mis. "Blue Bca" untuk BCA dan
      //    Blu) → TAHAN insert daripada salah dompet: kembalikan null
      //    supaya _onEvent memberi st_need_wallet + layar menampilkan
      //    peringatan "Dompet ini dipakai 2 app".
      if (found != null &&
          walletClaimConflict(
            label,
            refs,
            watchedApps.map((a) => a.label).toList(),
          )) {
        found = null;
      }
    } catch (_) {}
    _walletMemo[key] = (id: found, at: DateTime.now());
    return found;
  }

  /// Auto-gabung transfer: bila tx baru berpasangan out+in auto+auto
  /// (nominal sama, dompet beda, <=10 mnt), ubah kaki OUT jadi `transfer`
  /// dan hapus kaki IN. Fail-open: gagal/ragu -> null (dua baris + badge
  /// seperti biasa). Tak pernah melempar.
  static Future<TransferPair?> _tryAutoMerge(String orgId, String newId) async {
    try {
      final since =
          DateTime.now().toUtc().subtract(const Duration(minutes: 30));
      final txs = await TransactionService().listSince(orgId, since);
      final pair = pickAutoMerge(detectTransferPairs(txs), newId);
      if (pair == null) return null;
      final destId = pair.inTx.walletId ?? pair.inTx.toWalletId;
      if (destId == null || destId.isEmpty) return null;
      final base = (pair.outTx.note ?? '').trim();
      final mark = tr('nt_automerge');
      await TransactionService().update(
        id: pair.outTx.id,
        orgId: orgId,
        type: 'transfer',
        amount: pair.outTx.amount,
        walletId: pair.outTx.walletId,
        toWalletId: destId,
        category: pair.outTx.category,
        note: base.isEmpty ? mark : '$base • $mark',
        date: pair.outTx.date,
      );
      await TransactionService().delete(pair.inTx.id, orgId);
      return pair;
    } catch (err, st) {
      ErrorReporter.capture(err, st, context: 'auto_merge');
      return null;
    }
  }

  /// Satu event notifikasi (live maupun rescan shade). Mengembalikan
  /// [CapturedNotif] yang diproses (untuk hitung tersimpan vs ditahan di
  /// [refreshActive]), atau null bila event diabaikan sebelum diproses.
  static Future<CapturedNotif?> _onEvent(ServiceNotificationEvent e) async {
    DiagLog.write('DIAG notif event');
    try {
      if (e.hasRemoved) return null;
      final pkg = e.packageName.trim();
      if (pkg.isEmpty || pkg == ownPackage) return null;
      final title = e.title.trim();
      final content = e.content.trim();
      if (title.isEmpty && content.isEmpty) return null;
      final n = CapturedNotif(
        pkg,
        matchWatchedApp(pkg),
        title,
        content,
        at: eventTime(e.timestamp),
      );
      if (n.appLabel == null) {
        n.status = tr('st_notwatched');
        _remember(n);
        return n;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool('track_master') ?? false)) {
        n.status = tr('st_masteroff');
        _remember(n);
        return n;
      }
      if (!(prefs.getBool('track_${n.appLabel}') ?? true)) {
        n.status = tr('st_toggleoff').replaceFirst('{a}', n.appLabel ?? '');
        _remember(n);
        return n;
      }
      if (SupabaseConfig.client.auth.currentSession == null) {
        n.status = tr('st_nologin');
        _remember(n);
        return n;
      }
      final orgId = prefs.getString('active_org_id') ?? '';
      if (orgId.isEmpty) {
        n.status = tr('st_noorg');
        _remember(n);
        return n;
      }
      if (n.amount == null || n.amount! <= 0 || n.type == null) {
        n.status = tr('st_unread');
        _remember(n);
        return n;
      }
      if (isPromoNotif(title: title, content: content)) {
        // Penawaran promo (bonus penawaran/klaim voucher): nominalnya
        // bukan mutasi. Jangan insert; user bisa Simpan manual bila ragu.
        n.status = tr('st_promo_offer');
        _remember(n);
        return n;
      }
      if (amountTooSmall(n.amount)) {
        // Nominal di bawah ambang auto (mis. Rp1 verifikasi/test):
        // jangan insert otomatis; Simpan manual tetap terbuka.
        n.status = tr('st_too_small');
        _remember(n);
        return n;
      }
      if (isMerchantQrisPending(
        appLabel: n.appLabel!,
        title: title,
        content: content,
        type: n.type,
      )) {
        // QRIS merchant (GoPay): dana belum cair ke saldo saat notif
        // datang. Jangan insert (saldo jangan membengkak duluan);
        // user ketuk Simpan manual di recent saat dana benar masuk.
        n.status = tr('st_pending_settle');
        _remember(n);
        return n;
      }
      try {
        // Gate kuota server (migration_17) + fallback lokal bila RPC
        // belum ada (user belum jalan migration_17) atau offline.
        if (!await canAutoTrackServer(orgId)) {
          n.status = tr('q_auto')
              .replaceFirst('{n}', '${PlanLimits.freeAutoPerMonth}');
          _remember(n);
          return n;
        }
      } catch (_) {
        debugPrint('track: cek kuota gagal, lanjut');
      }
      final walletId = await resolveWalletId(orgId, n.appLabel!, prefs);
      if (walletId == null) {
        // Guard tanpa-dompet: jangan insert — transaksi null-wallet tidak
        // masuk saldo dompet dan bikin Home vs Dompet selisih diam-diam.
        // User petakan dompet di Pelacakan otomatis lalu Simpan manual
        // (forceSave tetap mengizinkan simpan sadar tanpa dompet).
        n.status = tr('st_need_wallet');
        _remember(n);
        return n;
      }
      final category = prefs.getString(catPrefKey(n.appLabel!))?.trim();
      try {
        final txId = await TransactionService().add(
          orgId: orgId,
          type: n.type!,
          amount: n.amount!,
          walletId: walletId,
          category: (category == null || category.isEmpty) ? null : category,
          note: tr('nt_auto_from').replaceFirst('{a}', n.appLabel ?? ''),
          date: ymd(n.at),
          sourcePackage: pkg,
          sourceHash: notifHash(pkg, title, content, at: n.at),
        );
        n.status = tr('st_saved');
        // Alert budget baru (bila tembus): idempoten, fail-silent.
        unawaited(BudgetAlertNotify.check(orgId));
        // Snapshot + refresh widget home: fail-silent.
        unawaited(refreshBudgetWidgetSnapshot(orgId).catchError((_) {}));
        final pair = await _tryAutoMerge(orgId, txId);
        if (pair != null) {
          final outLabel =
              matchWatchedApp(pair.outTx.sourcePackage ?? '') ??
                  n.appLabel ??
                  pkg;
          await AutoSavedNotify.showSaved(
            txId: pair.outTx.id,
            type: 'transfer',
            amount: pair.amount,
            app: outLabel,
            appTo: matchWatchedApp(pair.inTx.sourcePackage ?? ''),
          );
        } else {
          await AutoSavedNotify.showSaved(
            txId: txId,
            type: n.type!,
            amount: n.amount!,
            app: n.appLabel ?? pkg,
          );
        }
      } on PostgrestException catch (err) {
        ErrorReporter.capture(
          err,
          StackTrace.current,
          context: 'notif_pipeline',
        );
        n.status = saveErrorStatus(err);
      }
      // Berhasil tersimpan (atau ternyata duplikat = sudah tercatat):
      // hapus dari antrean tertahan bila sempat masuk ke sana.
      if (n.status == tr('st_saved') || n.status == tr('svc_dup')) {
        unawaited(
          removeHeldByHash(notifHash(pkg, title, content, at: n.at)),
        );
      }
      _remember(n);
      return n;
    } catch (err, st) {
      ErrorReporter.capture(err, st, context: 'notif_pipeline');
      DiagLog.error('DIAG notif_pipeline', err, st);
      debugPrint('track: $err');
      return null;
    }
  }

  /// Simpan paksa. `forceType` dipakai bila classifier tidak yakin
  /// (type null), user pilih Masuk/Keluar di UI.
  static Future<String> forceSave(CapturedNotif n, {String? forceType}) async {
    final prefs = await SharedPreferences.getInstance();
    final orgId = prefs.getString('active_org_id') ?? '';
    if (orgId.isEmpty) return tr('st_noorg');
    if (SupabaseConfig.client.auth.currentSession == null) {
      return tr('st_nologin');
    }
    final type = forceType ?? n.type;
    if (n.amount == null || n.amount! <= 0 || type == null) {
      return tr('st_unread');
    }
    final label = n.appLabel ?? n.package;
    final walletId = await resolveWalletId(orgId, label, prefs);
    final category = prefs.getString(catPrefKey(label))?.trim();
    try {
      final txId = await TransactionService().add(
        orgId: orgId,
        type: type,
        amount: n.amount!,
        walletId: walletId,
        category: (category == null || category.isEmpty) ? null : category,
        note: tr('nt_auto_from').replaceFirst('{a}', label),
        date: ymd(n.at),
        sourcePackage: n.package,
        sourceHash: notifHash(n.package, n.title, n.content, at: n.at),
      );
      n.type = type;
      n.status = tr('st_saved');
      // Berhasil disimpan manual: hapus dari antrean tertahan.
      unawaited(
        removeHeldByHash(notifHash(n.package, n.title, n.content, at: n.at)),
      );
      unawaited(BudgetAlertNotify.check(orgId));
      // Snapshot + refresh widget home: fail-silent.
      unawaited(refreshBudgetWidgetSnapshot(orgId).catchError((_) {}));
      await AutoSavedNotify.showSaved(
        txId: txId,
        type: type,
        amount: n.amount!,
        app: label,
      );
      return tr('st_saved');
    } on PostgrestException catch (err) {
      ErrorReporter.capture(err, StackTrace.current, context: 'notif_force');
      final msg = saveErrorStatus(err);
      n.status = msg;
      return msg;
    } catch (err, st) {
      ErrorReporter.capture(err, st, context: 'notif_force');
      return tr('svc_savefail').replaceFirst('{c}', 'error');
    }
  }
}
