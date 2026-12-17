import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/screens/auth/welcome_screen.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/session_service.dart';

/// P0-3 Pintu masuk: guest lokal, migrasi anti-dobel, sambutan 1 layar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('guest: dompet Kas otomatis, catat tersimpan lokal + saldo', () async {
    final store = await GuestStore.open();
    expect(store.wallets().single.name, 'Kas');
    await store.add(
      type: 'out',
      amount: 15000,
      walletId: 'guest-kas',
      category: 'Makanan',
      note: 'Kopi',
      date: '2026-12-17',
    );
    await store.add(type: 'in', amount: 100000, walletId: 'guest-kas');
    final reopened = await GuestStore.open();
    expect(reopened.transactions().length, 2);
    expect(reopened.totalBalance, 85000);
  });

  test('guest: edit + hapus lokal', () async {
    final store = await GuestStore.open();
    final id = await store.add(type: 'out', amount: 10000, walletId: 'guest-kas');
    await store.update(id: id, type: 'out', amount: 12000, walletId: 'guest-kas');
    expect(store.transactions().single.amount, 12000);
    await store.delete(id);
    expect(store.transactions(), isEmpty);
  });

  test('migrasi: pending anti-dobel + bersih sesudah tuntas', () async {
    final store = await GuestStore.open();
    final a = await store.add(type: 'out', amount: 5000, walletId: 'guest-kas');
    await store.add(type: 'out', amount: 7000, walletId: 'guest-kas');
    expect(store.pendingMigration().length, 2);
    await store.markMigrated(a);
    expect(store.pendingMigration().length, 1);
    expect(store.pendingMigration().single.amount, 7000);
    await setGuestMode(true);
    await setGuestMigrationPending(true);
    await store.clearAfterMigration();
    expect(store.transactions(), isEmpty);
    expect(await guestModeActive(), isFalse);
    expect(await guestMigrationPending(), isFalse);
  });

  testWidgets('welcome: 1 layar, Mulai catat mati sebelum setuju',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: WelcomeScreen(session: SessionService.inMemory())),
    );
    expect(find.text('Mulai catat'), findsOneWidget);
    expect(find.textContaining('Sudah punya akun'), findsOneWidget);
    // Ketuk Mulai catat sebelum centang: tetap di welcome.
    await tester.tap(find.text('Mulai catat'));
    await tester.pump();
    expect(find.text('Mulai catat'), findsOneWidget);
    expect(await guestModeActive(), isFalse);
    // Centang persetujuan lalu mulai -> masuk mode tamu.
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Mulai catat'));
    await tester.pumpAndSettle();
    expect(await guestModeActive(), isTrue);
    expect(find.text('Mode tamu'), findsOneWidget);
    expect(find.text('Belum ada catatan'), findsOneWidget);
  });
}
