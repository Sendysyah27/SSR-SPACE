import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/widgets/double_back_guard.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  group('+364 portrait permanen', () {
    test('Flutter mengunci portraitUp di main', () {
      final s = read('lib/main.dart');
      expect(s, contains('setPreferredOrientations'));
      expect(s, contains('DeviceOrientation.portraitUp'));
      expect(s, isNot(contains('landscapeLeft')));
      expect(s, isNot(contains('portraitDown')));
    });

    test('CI mengunci screenOrientation portrait semua activity', () {
      final s = read('.github/workflows/apk.yml');
      expect(s, contains('android:screenOrientation="portrait"'));
      expect(s, contains('portrait lock ok'));
    });

    test('tidak ada kode yang membuka kunci orientasi', () {
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is File && f.path.endsWith('.dart')) {
          final s = f.readAsStringSync();
          if (f.path.endsWith('main.dart')) continue;
          expect(s, isNot(contains('setPreferredOrientations')),
              reason: f.path);
        }
      }
    });
  });

  group('+364 double-back root', () {
    Future<void> pressBack(WidgetTester tester) async {
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pump();
    }

    testWidgets('back pertama tidak keluar, pesan muncul; kedua cepat keluar',
        (tester) async {
      var exits = 0;
      final now = DateTime(2026, 12, 20, 15, 30);
      await tester.pumpWidget(
        MaterialApp(
          home: DoubleBackGuard(
            onExit: () => exits++,
            now: () => now,
            child: const Scaffold(body: Text('root')),
          ),
        ),
      );
      await pressBack(tester);
      expect(exits, 0);
      expect(find.byType(SnackBar), findsOneWidget);
      await pressBack(tester);
      expect(exits, 1);
    });

    testWidgets('back kedua lewat jendela 2 detik tidak keluar',
        (tester) async {
      var exits = 0;
      var now = DateTime(2026, 12, 20, 15, 30);
      await tester.pumpWidget(
        MaterialApp(
          home: DoubleBackGuard(
            onExit: () => exits++,
            now: () => now,
            child: const Scaffold(body: Text('root')),
          ),
        ),
      );
      await pressBack(tester);
      now = now.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 3));
      await pressBack(tester);
      expect(exits, 0);
      // Back berikutnya dalam jendela baru tetap bisa keluar.
      await pressBack(tester);
      expect(exits, 1);
    });

    test('guard hanya di MainShell, overlay catat tetap sekali back', () {
      expect(read('lib/screens/shell/main_shell.dart'),
          contains('DoubleBackGuard'));
      final catat = read('lib/screens/catat/catat_only_screen.dart');
      expect(catat, isNot(contains('DoubleBackGuard')));
      expect(catat, contains('SystemNavigator.pop'));
    });
  });

  group('+364 reminder', () {
    test('CI mendaftarkan ScheduledNotificationReceiver (P0)', () {
      final s = read('.github/workflows/apk.yml');
      expect(
          s,
          contains(
              'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver'));
      expect(s, contains('android.intent.action.MY_PACKAGE_REPLACED'));
      expect(s, contains('android.intent.action.QUICKBOOT_POWERON'));
    });

    test('tidak ada exact alarm tersisa di jalur pengingat', () {
      for (final path in [
        'lib/services/reminder_service.dart',
        'lib/services/due_notify.dart',
        'lib/services/save30_notify.dart',
      ]) {
        final s = read(path);
        expect(s, isNot(contains('AndroidScheduleMode.exactAllowWhileIdle')), reason: path);
        expect(s, contains('inexactAllowWhileIdle'), reason: path);
      }
      expect(read('lib/services/reminder_service.dart'),
          isNot(contains('requestExactAlarmsPermission')));
    });

    test('startup membersihkan alarm saat pengaturan mati', () {
      final s = read('lib/main.dart');
      expect(s, contains('ReminderService.cancel()'));
      expect(s, contains('ReminderService.cancelWeekly()'));
    });

    test('default baru: mati, jam 20.00; pilihan lama tidak ditimpa',
        () async {
      SharedPreferences.setMockInitialValues({});
      await loadAppSettings(await SharedPreferences.getInstance());
      expect(reminderEnabled.value, isFalse);
      expect(reminderHour.value, 20);
      expect(reminderMinute.value, 0);
      expect(weeklyEnabled.value, isFalse);

      SharedPreferences.setMockInitialValues({
        'reminder_enabled': true,
        'reminder_hour': 7,
        'reminder_minute': 30,
      });
      await loadAppSettings(await SharedPreferences.getInstance());
      expect(reminderEnabled.value, isTrue);
      expect(reminderHour.value, 7);
      expect(reminderMinute.value, 30);
    });
  });

  group('+364 keamanan lock/fingerprint', () {
    test('back di lock tidak mem-pop, keluar app', () {
      final s = read('lib/screens/auth/lock_screen.dart');
      expect(s, contains('PopScope'));
      expect(s, contains('canPop: false'));
      expect(s, contains('SystemNavigator.pop'));
      expect(s, contains('pushAndRemoveUntil'));
      expect(s, isNot(contains('Navigator.pushReplacement')));
    });

    test('setPin verifikasi read-back, hash constant-time', () {
      final s = read('lib/services/session_service.dart');
      expect(s, contains('pin_storage_unavailable'));
      expect(s, contains('_constTimeEq'));
    });

    test('biometrik tetap biometricOnly + stickyAuth', () {
      final s = read('lib/services/biometric_auth.dart');
      expect(s, contains('biometricOnly: true'));
      expect(s, contains('stickyAuth: true'));
    });
  });
}
