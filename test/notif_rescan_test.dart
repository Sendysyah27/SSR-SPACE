import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/notif_track_service.dart';
import 'package:ssr_space/utils/strings.dart';

/// Antrean persisten event tertahan (P1-2) + kunci status rescan (P1-3).
/// Berjalan di CI (`flutter test`); logika murni terkait (match dompet +
/// match package) diverifikasi lokal via `dart` di
/// `test/notif_parse_test.dart` + `test/wallet_match_test.dart`.
///
/// Catatan: `resolveWalletId` TIDAK dites di sini — ia memanggil
/// `WalletService().list()` (Supabase live) dan tidak bisa di-mock tanpa
/// refactor; perilakunya ditutup tes `wallet_match_test.dart` (helper yang
/// dipakai `resolveWalletId`) + tes HP (audit Blu vs BCA §7).
void main() {
  setUp(() {
    NotifTrack.recent.clear();
  });

  test('loadHeldQueue muat antrean ke recent bila recent kosong', () async {
    SharedPreferences.setMockInitialValues({
      NotifTrack.heldQueueKey: jsonEncode([
        {
          'package': 'com.bca',
          'title': 'BCA',
          'content': 'Dana masuk Rp10.000',
          'at': '2026-12-01T10:00:00.000',
          'appLabel': 'BCA',
          'amount': 10000.0,
          'type': 'in',
          'status': 'Dompet belum dipetakan',
          'hash': 'h1',
        },
        {
          'package': 'com.bcadigital.blu',
          'title': 'Blu',
          'content': 'Dana masuk Rp20.000',
          'at': '2026-12-01T09:00:00.000',
          'appLabel': 'Blu',
          'amount': 20000.0,
          'type': 'in',
          'status': 'Dompet belum dipetakan',
          'hash': 'h2',
        },
      ]),
    });
    await NotifTrack.loadHeldQueue();
    expect(NotifTrack.recent.length, 2);
    // Urutan antrean dipertahankan: terbaru dulu.
    expect(NotifTrack.recent.first.package, 'com.bca');
    expect(NotifTrack.recent.first.amount, 10000);
    expect(NotifTrack.recent.first.type, 'in');
    expect(NotifTrack.recent.last.package, 'com.bcadigital.blu');
  });

  test('loadHeldQueue diam bila recent sudah terisi', () async {
    SharedPreferences.setMockInitialValues({
      NotifTrack.heldQueueKey: jsonEncode([
        {
          'package': 'com.bca',
          'title': 'BCA',
          'content': 'Dana masuk Rp10.000',
          'at': '2026-12-01T10:00:00.000',
          'appLabel': 'BCA',
          'amount': 10000.0,
          'type': 'in',
          'status': 'Dompet belum dipetakan',
          'hash': 'h1',
        },
      ]),
    });
    NotifTrack.recent.add(
      CapturedNotif('id.dana', 'DANA', 'DANA', 'Dana masuk Rp5.000'),
    );
    await NotifTrack.loadHeldQueue();
    expect(NotifTrack.recent.length, 1);
    expect(NotifTrack.recent.first.package, 'id.dana');
  });

  test('loadHeldQueue diam bila antrean kosong/rusak', () async {
    SharedPreferences.setMockInitialValues({});
    await NotifTrack.loadHeldQueue();
    expect(NotifTrack.recent, isEmpty);

    SharedPreferences.setMockInitialValues({
      NotifTrack.heldQueueKey: 'bukan-json{{{',
    });
    await NotifTrack.loadHeldQueue();
    expect(NotifTrack.recent, isEmpty);
  });

  test('removeHeldByHash menghapus satu entri dari antrean', () async {
    SharedPreferences.setMockInitialValues({
      NotifTrack.heldQueueKey: jsonEncode([
        {
          'package': 'com.bca',
          'title': 'BCA',
          'content': 'Dana masuk Rp10.000',
          'at': '2026-12-01T10:00:00.000',
          'appLabel': 'BCA',
          'amount': 10000.0,
          'type': 'in',
          'status': 'Dompet belum dipetakan',
          'hash': 'h1',
        },
        {
          'package': 'com.bcadigital.blu',
          'title': 'Blu',
          'content': 'Dana masuk Rp20.000',
          'at': '2026-12-01T09:00:00.000',
          'appLabel': 'Blu',
          'amount': 20000.0,
          'type': 'in',
          'status': 'Dompet belum dipetakan',
          'hash': 'h2',
        },
      ]),
    });
    await NotifTrack.removeHeldByHash('h1');
    final prefs = await SharedPreferences.getInstance();
    final items =
        (jsonDecode(prefs.getString(NotifTrack.heldQueueKey)!) as List)
            .cast<Map<String, dynamic>>();
    expect(items.length, 1);
    expect(items.first['hash'], 'h2');
  });

  test('svc_scan_recent jujur: baru dipindai, bukan tidak ada notif', () {
    expect(tr('svc_scan_recent'), contains('Baru dipindai'));
    expect(tr('svc_scan_recent'), isNot(contains('tidak ada notif')));
  });

  test('nt_wallet_conflict: peringatan dompet dipakai 2 app', () {
    expect(
      tr('nt_wallet_conflict'),
      'Dompet ini dipakai 2 app — pilih dompet berbeda',
    );
  });
}
