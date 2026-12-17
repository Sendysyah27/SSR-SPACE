import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/bill_split.dart';
import 'package:ssr_space/services/debt_store.dart';
import 'package:ssr_space/services/debt_track.dart';
import 'package:ssr_space/services/entity_sync.dart';
import 'package:ssr_space/services/entity_sync_logic.dart';
import 'package:ssr_space/services/goal_store.dart';
import 'package:ssr_space/services/recurring_bills.dart';
import 'package:ssr_space/services/savings_goal.dart';
import 'package:ssr_space/services/split_store.dart';

SavingsGoal goal(String id, String name) =>
    SavingsGoal(id: id, name: name, target: 100000, since: '2026-12-18');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'active_org_id': 'org-1'});
  });

  test('simpan lokal menandai antre kotor (offline tetap tersimpan)', () async {
    await saveGoals([goal('g1', 'Dana darurat')]);
    final loaded = await loadGoals();
    expect(loaded.length, 1);
    expect(isUuid(loaded.single.id), isTrue);
    // Supabase tak terkonfigurasi di test = offline: antrean bertahan.
    await EntitySync.syncNow();
    expect(EntitySync.pendingCount, 1);
    expect((await loadGoals()).length, 1);
  });

  test('scope per-workspace: ganti workspace daftar terpisah', () async {
    await saveGoals([goal('g1', 'Milik org-1')]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_org_id', 'org-2');
    expect(await loadGoals(), isEmpty);
    await saveGoals([goal('g2', 'Milik org-2')]);
    await prefs.setString('active_org_id', 'org-1');
    final back = await loadGoals();
    expect(back.length, 1);
    expect(back.single.name, 'Milik org-1');
  });

  test('warisan kunci lama diadopsi workspace pertama, id jadi uuid', () async {
    SharedPreferences.setMockInitialValues({
      'active_org_id': 'org-1',
      'savings_goals': jsonEncode([goal('g999', 'Warisan').toJson()]),
      'debts': jsonEncode([
        const DebtRecord(
          id: '1730000000000',
          kind: debtKindDebt,
          name: 'Budi',
          total: 50000,
          date: '2026-12-01',
          note: '',
          payments: [],
        ).toJson(),
      ]),
    });
    final goals = await loadGoals();
    expect(goals.single.name, 'Warisan');
    expect(isUuid(goals.single.id), isTrue);
    final debts = await loadDebts();
    expect(isUuid(debts.single.id), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('savings_goals'), isNull);
    expect(prefs.getString('savings_goals@org-1'), isNotNull);
    // Workspace lain tidak ikut mengadopsi.
    await prefs.setString('active_org_id', 'org-2');
    expect(await loadGoals(), isEmpty);
  });

  test('mode tamu lokal saja, pindah ke akun sesudah migrasi', () async {
    SharedPreferences.setMockInitialValues({'guest_mode': true});
    await saveGoals([goal('g1', 'Target tamu')]);
    await saveSplits([
      const SplitBill(
        id: 's1',
        title: 'Makan',
        txId: '',
        total: 90000,
        payerId: 'me',
        shares: [SplitShare(userId: 'me', amount: 90000)],
        settled: {},
      ),
    ]);
    expect(await EntitySync.guestEntityCount(), 2);
    expect(EntitySync.pendingCount, 0);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('guest_mode', false);
    await prefs.setString('active_org_id', 'org-9');
    expect(await loadGoals(), isEmpty);
    final moved = await EntitySync.copyGuestToOrg('org-9');
    expect(moved, 2);
    expect((await loadGoals()).single.name, 'Target tamu');
    expect((await loadSplits()).length, 1);
    expect(await EntitySync.guestEntityCount(), 0);
    // Sudah di akun = antre naik cloud.
    await EntitySync.syncNow();
    expect(EntitySync.pendingCount, 2);
  });

  test('tagihan + riwayat: billId ternormalisasi konsisten', () async {
    await saveBills([
      const RecurringBill(
        id: '1730000000000',
        label: 'Listrik',
        amount: 200000,
        category: 'Tagihan',
        walletId: 'w1',
        period: 'monthly',
        anchorDay: 5,
        nextDue: '2027-01-05',
        active: true,
      ),
    ]);
    await savePayments([
      const PaymentEntry(
        billId: '1730000000000',
        date: '2026-12-05',
        amount: 200000,
        paidAt: '2026-12-05T10:00:00',
      ),
    ]);
    final bills = await loadBills();
    final pays = await loadPayments();
    expect(isUuid(bills.single.id), isTrue);
    expect(pays.single.billId, bills.single.id);
    expect(historyFor(pays, bills.single.id).length, 1);
  });

  test('hapus lokal jadi tombstone antre, daftar kosong', () async {
    await saveDebts([
      const DebtRecord(
        id: 'd1',
        kind: debtKindReceivable,
        name: 'Ani',
        total: 75000,
        date: '2026-12-01',
        note: '',
        payments: [],
      ),
    ]);
    await saveDebts(const []);
    expect(await loadDebts(), isEmpty);
    await EntitySync.syncNow();
    expect(EntitySync.pendingCount, 1);
  });
}
