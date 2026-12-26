import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/currency.dart';
import 'package:ssr_space/services/due_notify.dart';
import 'package:ssr_space/services/error_reporter.dart';
import 'package:ssr_space/services/foreground_track.dart';
import 'package:ssr_space/services/ai_memory_sync.dart';
import 'package:ssr_space/services/heartbeat_service.dart';
import 'package:ssr_space/services/pin_link_verify.dart';
import 'package:ssr_space/services/reminder_service.dart';
import 'package:ssr_space/services/save30_notify.dart';
import 'package:ssr_space/services/save30_store.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/session_service.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/screens/auth/splash_screen.dart';
import 'package:ssr_space/screens/catat/catat_only_screen.dart';
import 'package:ssr_space/services/catat_link.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/utils/diag_log.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // +364: orientasi dikunci portrait permanen (keputusan Sendy).
  // Manifest CI juga screenOrientation=portrait di semua activity app
  // agar tidak ada flash landscape saat cold start.
  await SystemChrome.setPreferredOrientations(
      const [DeviceOrientation.portraitUp]);
  FlutterError.onError = (details) {
    DiagLog.error('DIAG FlutterError', details.exception, details.stack);
  };
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    DiagLog.error('DIAG uncaught-async', error, stack);
    return true;
  };
  DiagLog.write('DIAG main start');
  ErrorReporter.init();
  // DIAG-FIX FC: ErrorReporter.init() menimpa FlutterError.onError &
  // platformDispatcher.onError yang dipasang di atas (dead code) -> crash
  // Dart tak pernah tercatat di log lokal. Rangkai ulang: catat DIAG lalu
  // teruskan ke handler ErrorReporter (perilaku upload tidak berubah).
  final erFlutterOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    DiagLog.error('DIAG FlutterError', details.exception, details.stack);
    erFlutterOnError?.call(details);
  };
  final erDispatcherOnError =
      WidgetsBinding.instance.platformDispatcher.onError;
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    DiagLog.error('DIAG uncaught-async', error, stack);
    final h = erDispatcherOnError;
    if (h != null) return h(error, stack);
    return true;
  };
  DiagLog.write('DIAG ErrorReporter init ok');
  // Init inti dibungkus: kegagalan plugin native (mis. Pigeon di-strip R8)
  // TIDAK boleh jadi layar putih tanpa jejak — tampilkan pesan jujur.
  // NICE-TO-HAVE #N6: dua init independen jalan PARALEL (bukan sekuensial);
  // atribusi error tetap dipisah via _guardedInit (penting untuk diagnosa).
  late final dynamic prefs;
  try {
    final inits = await Future.wait<dynamic>([
      _guardedInit<void>(
          SupabaseConfig.init(), 'SupabaseConfig.init', 'DIAG Supabase init'),
      _guardedInit<SharedPreferences>(SharedPreferences.getInstance(),
          'SharedPreferences.getInstance', 'DIAG SharedPreferences'),
    ]);
    prefs = inits[1] as SharedPreferences;
  } catch (_) {
    // _guardedInit sudah log + capture spesifik; di sini cukup boot gagal.
    _bootFailed();
    return;
  }
  ForegroundTrack.initOnce();
  PinLinkVerify.initOnce();
  // Optimasi startup: task independen jalan paralel (bukan sekuensial).
  await Future.wait([
    loadMaskAmounts(prefs),
    loadAppSettings(prefs),
    loadAppCategories(prefs),
    refreshCategoryMeta(),
    CurrencyService.loadCache(prefs),
  ]);
  try {
    unawaited(CurrencyService.refresh());
  } catch (e) {
    debugPrint('kurs refresh gagal: $e');
  }
  try {
    // Startup = silent reschedule (tanpa dialog izin; dialog izin hanya
    // dari toggle settings — minta izin sebelum Activity siap = FC 2.13.1).
    // +364: cabang OFF ikut dibersihkan — alarm sisa dari toggle lama
    // tidak boleh hidup padahal pengaturan mati.
    await ReminderService.init();
    if (reminderEnabled.value) {
      await ReminderService.scheduleDaily(
        reminderHour.value.clamp(0, 23),
        reminderMinute.value.clamp(0, 59),
      );
    } else {
      await ReminderService.cancel();
    }
    if (weeklyEnabled.value) {
      await ReminderService.scheduleWeekly(
        weeklyWeekday.value.clamp(1, 7),
        weeklyHour.value.clamp(0, 23),
        weeklyMinute.value.clamp(0, 59),
      );
    } else {
      await ReminderService.cancelWeekly();
    }
  } catch (e) {
    debugPrint('jadwal ulang pengingat gagal: $e');
  }
  // Pengingat jatuh tempo utang/tagihan (H-3 & H-1): hitung ulang
  // tiap start, fail-silent seperti pengingat di atas.
  try {
    await DueNotify.reschedule();
  } catch (e) {
    debugPrint('jadwal ulang jatuh tempo gagal: $e');
  }
  // Pengingat harian tantangan hemat (silent, fail-silent).
  try {
    final a = await loadSave30Active();
    await Save30Notify.reschedule(
      active: a != null,
      startYmd: a?.startYmd ?? '',
    );
  } catch (e) {
    debugPrint('jadwal ulang save30 gagal: $e');
  }
  // Heartbeat anti-pause (max 1/hari, fail-silent): aktivitas API harian
  // menjaga project free-tier tetap hidup walau semua cron diam.
  unawaited(touchHeartbeatDaily());
  // Sinkron memori Mang AI antar HP (+369): pasang pemicu perubahan/
  // login + satu sync awal, fail-open, tidak memblokir startup.
  initAiMemorySync();
  // NICE-TO-HAVE #N2: backfill kode TX tertinggal (best-effort).
  unawaited(_backfillTxCodes());
  DiagLog.write('DIAG sebelum SessionService');
  final app = SsrSpaceApp(session: SessionService(prefs));
  DiagLog.write('DIAG runApp dipanggil');
  runZonedGuarded(
    () => runApp(app),
    (err, stack) {
      DiagLog.error('DIAG zone', err, stack);
      ErrorReporter.capture(err, stack, context: 'zone');
    },
  );
}

/// Backfill kode transaksi yang kosong (NICE-TO-HAVE #N2).
/// Best-effort: gagal = log saja; transaksi tetap tersimpan tanpa kode.
/// (Konvensi error AGENTS.md aturan 10: swallow best-effort + alasan + debugPrint.)
Future<void> _backfillTxCodes() async {
  try {
    final orgId = await activeOrgId();
    if (orgId.isEmpty) return;
    await TransactionService().backfillMissingCodes(orgId);
  } catch (e) {
    debugPrint('[backfill] kode TX gagal: $e');
  }
}

/// Bungkus satu init agar bisa jalan di Future.wait paralel dengan atribusi
/// error sendiri: tulis DiagLog + capture ErrorReporter konteks spesifik,
/// lalu rethrow supaya pemanggil bisa _bootFailed().
Future<T> _guardedInit<T>(Future<T> f, String context, String diagTag) {
  return f.then(
    (v) {
      DiagLog.write('$diagTag ok');
      return v;
    },
    onError: (Object e, StackTrace st) {
      DiagLog.error('$diagTag gagal', e, st);
      ErrorReporter.capture(e, st, context: context);
      throw e;
    },
  );
}

/// Startup minimal saat init inti gagal (mis. plugin native hilang karena
/// R8). Tampilkan pesan jujur + versi, bukan layar putih tanpa petunjuk.
void _bootFailed() {
  runZonedGuarded(
    () => runApp(const _StartupErrorApp()),
    (err, stack) {
      DiagLog.error('DIAG bootFailed zone', err, stack);
      ErrorReporter.capture(err, stack, context: 'bootFailed');
    },
  );
}

class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp();
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(SsrSpace.xxl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tr('boot_fail_title'),
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: SsrSpace.md),
                  Text(
                    tr('boot_fail_body'),
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SsrSpaceApp extends StatelessWidget {
  final SessionService session;
  const SsrSpaceApp({super.key, required this.session});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: themeEffective,
      builder: (_, eff, ___) {
        return ValueListenableBuilder<String>(
          valueListenable: localeCode,
          builder: (_, __, ___) => ValueListenableBuilder<String>(
            valueListenable: currencyCode,
            builder: (_, __, ___) => ValueListenableBuilder<double>(
              valueListenable: fontScale,
              builder: (_, scale, ___) => ValueListenableBuilder<String>(
                valueListenable: appFontFamily,
                builder: (_, __, ___) => MaterialApp(
                  title: 'SSR SPACE',
                  theme: AppTheme.light(),
                  darkTheme: AppTheme.dark(),
                  themeMode:
                      eff == 'gelap' ? ThemeMode.dark : ThemeMode.light,
                  // +353: rute awal CatatActivity (catat tanpa PIN,
                  // melayang di atas launcher) melewati splash/PIN
                  // HANYA untuk dua rute catat exact; selain itu
                  // alur normal splash -> lock tetap berlaku.
                  initialRoute: '/',
                  home: catatActionFromRoute(WidgetsBinding.instance
                              .platformDispatcher.defaultRouteName) ==
                          null
                      ? SplashScreen(session: session)
                      : CatatOnlyScreen(
                          action: catatActionFromRoute(WidgetsBinding
                              .instance
                              .platformDispatcher
                              .defaultRouteName)!),
                  debugShowCheckedModeBanner: false,
                  builder: (ctx, child) => MediaQuery(
                    data: MediaQuery.of(ctx)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child ?? const SizedBox.shrink(),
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
