import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/notif_track_service.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/utils/diag_log.dart';

String? foregroundGate({
  required bool isAndroid,
  required bool masterOn,
  required bool hasSession,
}) {
  if (!isAndroid) return tr('fg_notandroid');
  if (!masterOn) return tr('fg_off');
  if (!hasSession) return tr('fg_nologin');
  return null;
}

@pragma('vm:entry-point')
void foregroundStartCallback() {
  DiagLog.write('DIAG fg callback start');
  FlutterForegroundTask.setTaskHandler(_PassiveTaskHandler());
}

/// Service hanya menjaga proses hidup; event notif tetap di stream plugin.
/// Sinyal rescan dikirim dari isolate background ke isolate utama
/// (`onRepeatEvent` → `sendDataToMain('notif_rescan')`); isolate utama
/// yang menjalankan `NotifTrack.rescanOnForeground()` (throttle 60 dtk),
/// karena stream plugin + MethodChannel tidak tersedia di isolate ini.
class _PassiveTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    DiagLog.write('DIAG fg onStart');
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    DiagLog.write('DIAG fg onRepeat');
    try {
      FlutterForegroundTask.sendDataToMain('notif_rescan');
    } catch (e) {
      // best-effort: sinyal gagal = rescan berikutnya dari MainShell.
      DiagLog.write('DIAG fg onRepeat send gagal: $e');
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    DiagLog.write('DIAG fg onDestroy');
  }
}

class ForegroundTrack {
  static bool _inited = false;
  static bool _rescanCallbackRegistered = false;
  static const _serviceId = 256;
  static const _title = 'SSR SPACE aktif';
  static const _text = 'Memantau transaksi masuk';

  /// Callback isolate utama: sinyal dari TaskHandler (background isolate).
  /// Hanya sinyal `'notif_rescan'` yang ditangani; rescan di-throttle
  /// 60 detik di [NotifTrack.rescanOnForeground].
  static void _onTaskData(Object data) {
    if (data == 'notif_rescan') {
      unawaited(NotifTrack.rescanOnForeground());
    }
  }

  static void initOnce() {
    if (_inited || !Platform.isAndroid) return;
    FlutterForegroundTask.initCommunicationPort();
    if (!_rescanCallbackRegistered) {
      FlutterForegroundTask.addTaskDataCallback(_onTaskData);
      _rescanCallbackRegistered = true;
    }
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'ssr_track',
        channelName: 'Pelacakan transaksi',
        channelDescription:
            'Notifikasi saat SSR SPACE memantau transaksi masuk.',
        channelImportance: NotificationChannelImportance.LOW,
        onlyAlertOnce: true,
        showWhen: false,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
      ),
    );
    _inited = true;
  }

  static Future<void> syncFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final gate = foregroundGate(
      isAndroid: Platform.isAndroid,
      masterOn: prefs.getBool('track_master') ?? false,
      hasSession: SupabaseConfig.client.auth.currentSession != null,
    );
    if (gate == null) {
      await start();
    } else {
      debugPrint('foreground skip: $gate');
      await stop();
    }
  }

  static Future<void> start() async {
    if (!Platform.isAndroid) return;
    initOnce();
    if (await FlutterForegroundTask.isRunningService) return;
    final perm = await FlutterForegroundTask.checkNotificationPermission();
    if (perm != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    final res = await FlutterForegroundTask.startService(
      serviceId: _serviceId,
      serviceTypes: const [ForegroundServiceTypes.specialUse],
      notificationTitle: _title,
      notificationText: _text,
      callback: foregroundStartCallback,
    );
    if (res is ServiceRequestFailure) {
      debugPrint('foreground start gagal: ${res.error}');
    }
  }

  static Future<void> stop() async {
    if (!Platform.isAndroid) return;
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (e) {
      // Menenggelamkan error: stop wajib tetap selesai supaya logout /
      // syncFromPrefs tak pernah batal karena plugin bermasalah.
      debugPrint('foreground stop gagal: $e');
    }
  }

  static Future<bool> get isRunning async {
    if (!Platform.isAndroid) return false;
    return FlutterForegroundTask.isRunningService;
  }
}
