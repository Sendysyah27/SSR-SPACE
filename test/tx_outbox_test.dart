import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/services/tx_outbox.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// P0-2 Offline tulis: antrean FIFO, gabung edit/hapus pending,
/// idempoten retry, gagal permanen tertandai, overlay + delta lokal.
TxOutboxOp op(
  TxOpKind kind,
  String txId, {
  Map<String, dynamic> payload = const {},
  Map<String, dynamic>? snapshot,
  String orgId = 'org1',
}) =>
    TxOutboxOp(
      opId: 'op-$txId-${kind.name}',
      kind: kind,
      orgId: orgId,
      txId: txId,
      payload: payload,
      snapshot: snapshot,
      createdAtMs: 1,
    );

Map<String, dynamic> createPayload({
  String type = 'out',
  double amount = 15000,
  String date = '2026-12-18',
}) =>
    {
      'org_id': 'org1',
      'type': type,
      'amount': amount,
      'wallet_id': 'w1',
      'category': 'Makanan',
      'note': 'Kopi',
      'date': date,
      'created_at': '2026-12-18T00:20:00',
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('coalesceOps', () {
    test('create + update = satu create payload terbaru', () {
      var ops = coalesceOps([], op(TxOpKind.create, 't1', payload: createPayload()));
      ops = coalesceOps(
        ops,
        op(TxOpKind.update, 't1', payload: {'amount': 20000.0, 'note': 'Kopi susu'}),
      );
      expect(ops.length, 1);
      expect(ops.single.kind, TxOpKind.create);
      expect(ops.single.payload['amount'], 20000);
      expect(ops.single.payload['note'], 'Kopi susu');
      expect(ops.single.payload['category'], 'Makanan');
    });

    test('create + delete = batal total, antrean bersih', () {
      var ops = coalesceOps([], op(TxOpKind.create, 't1', payload: createPayload()));
      ops = coalesceOps(ops, op(TxOpKind.delete, 't1'));
      expect(ops, isEmpty);
    });

    test('update + delete = delete, snapshot asli dipertahankan', () {
      final snap = createPayload();
      var ops = coalesceOps(
        [],
        op(TxOpKind.update, 't1', payload: {'amount': 1.0}, snapshot: snap),
      );
      ops = coalesceOps(ops, op(TxOpKind.delete, 't1'));
      expect(ops.single.kind, TxOpKind.delete);
      expect(ops.single.snapshot, snap);
    });

    test('urutan FIFO antar transaksi dipertahankan', () {
      var ops = coalesceOps([], op(TxOpKind.create, 't1', payload: createPayload()));
      ops = coalesceOps(ops, op(TxOpKind.create, 't2', payload: createPayload()));
      ops = coalesceOps(ops, op(TxOpKind.update, 't1', payload: {'amount': 9.0}));
      expect(ops.map((o) => o.txId), ['t1', 't2']);
    });
  });

  group('runFlush', () {
    test('FIFO: executor dipanggil sesuai urutan antrean', () async {
      final seen = <String>[];
      final ops = [
        op(TxOpKind.create, 't1', payload: createPayload()),
        op(TxOpKind.create, 't2', payload: createPayload()),
        op(TxOpKind.delete, 't3'),
      ];
      final r = await runFlush(ops, (o) async => seen.add(o.txId));
      expect(seen, ['t1', 't2', 't3']);
      expect(r.ops, isEmpty);
      expect(r.stoppedForRetry, isFalse);
    });

    test('error jaringan menghentikan flush, sisa urutan utuh', () async {
      final ops = [
        op(TxOpKind.create, 't1', payload: createPayload()),
        op(TxOpKind.create, 't2', payload: createPayload()),
      ];
      final r = await runFlush(ops, (o) async {
        if (o.txId == 't1') throw const SocketException('offline');
      });
      expect(r.stoppedForRetry, isTrue);
      expect(r.ops.map((o) => o.txId), ['t1', 't2']);
      expect(r.ops.first.attempts, 1);
      expect(r.ops.first.failed, isFalse);
    });

    test('gagal permanen ditandai, operasi berikut tetap jalan', () async {
      final ops = [
        op(TxOpKind.create, 't1', payload: createPayload()),
        op(TxOpKind.create, 't2', payload: createPayload()),
      ];
      final r = await runFlush(ops, (o) async {
        if (o.txId == 't1') {
          throw const PostgrestException(
            message: 'wallet gone',
            code: '23503',
          );
        }
      });
      expect(r.ops.length, 1);
      expect(r.ops.single.txId, 't1');
      expect(r.ops.single.failed, isTrue);
      expect(r.ops.single.error, contains('wallet gone'));
    });

    test('retry idempoten: executor sukses sesudah gagal jaringan '
        'tidak menggandakan operasi', () async {
      var ops = [op(TxOpKind.create, 't1', payload: createPayload())];
      var calls = 0;
      Future<void> flaky(TxOutboxOp o) async {
        calls++;
        if (calls == 1) throw const SocketException('timeout');
      }

      var r = await runFlush(ops, flaky);
      ops = r.ops;
      expect(ops.length, 1);
      r = await runFlush(ops, flaky);
      expect(r.ops, isEmpty);
      expect(calls, 2);
    });
  });

  group('classifySyncError', () {
    test('jaringan + sesi kedaluwarsa = retry, penolakan server = permanen',
        () {
      expect(
        classifySyncError(const SocketException('x')),
        SyncOutcome.retryLater,
      );
      expect(
        classifySyncError(
          const PostgrestException(message: 'jwt', code: 'PGRST301'),
        ),
        SyncOutcome.retryLater,
      );
      expect(
        classifySyncError(
          const PostgrestException(message: 'rls', code: '42501'),
        ),
        SyncOutcome.permanentFail,
      );
    });
  });

  group('overlay + delta', () {
    SaasTransaction serverTx(String id, double amount) => SaasTransaction(
          id: id,
          orgId: 'org1',
          type: 'out',
          amount: amount,
          walletId: 'w1',
          category: 'Makanan',
          date: '2026-12-18',
          createdAt: '2026-12-18T00:10:00',
        );

    test('create pending tampil, delete pending menyembunyikan, '
        'update pending mengubah', () {
      final ops = [
        op(TxOpKind.create, 't9', payload: createPayload(amount: 7000)),
        op(TxOpKind.delete, 't1'),
        op(TxOpKind.update, 't2', payload: {'amount': 99000.0}),
      ];
      final out = applyOutboxOverlay(
        [serverTx('t1', 1000), serverTx('t2', 2000)],
        ops,
        month: '2026-12',
      );
      expect(out.map((t) => t.id), containsAll(['t9', 't2']));
      expect(out.map((t) => t.id), isNot(contains('t1')));
      expect(out.firstWhere((t) => t.id == 't2').amount, 99000);
    });

    test('create bulan lain tidak masuk daftar bulan ini', () {
      final ops = [
        op(TxOpKind.create, 't9', payload: createPayload(date: '2026-11-30')),
      ];
      expect(applyOutboxOverlay([], ops, month: '2026-12'), isEmpty);
    });

    test('delta dompet + agregat bulan dari create pending', () {
      final ops = [
        op(TxOpKind.create, 't9', payload: createPayload(amount: 15000)),
        op(
          TxOpKind.create,
          't10',
          payload: createPayload(type: 'in', amount: 100000),
        ),
      ];
      expect(pendingWalletDelta(ops)['w1'], 85000);
      final mix = pendingMixDelta(ops, '2026-12');
      expect(mix.totalDelta, 2);
      expect(mix.rows.length, 2);
    });
  });

  group('persistensi', () {
    test('antrean selamat round-trip JSON prefs', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final original = op(
        TxOpKind.create,
        't1',
        payload: createPayload(),
        snapshot: createPayload(amount: 1),
      );
      await prefs.setString('tx_outbox_v1', '[${_jsonOf(original)}]');
      final raw = prefs.getString('tx_outbox_v1')!;
      expect(raw, contains('"tx_id":"t1"'));
      final back = TxOutboxOp.tryFromJson(original.toJson());
      expect(back?.txId, 't1');
      expect(back?.payload['amount'], 15000);
      expect(back?.snapshot?['amount'], 1);
    });
  });
}

String _jsonOf(TxOutboxOp o) =>
    '{"op_id":"${o.opId}","kind":"create","org_id":"org1","tx_id":"t1",'
    '"payload":{},"snapshot":null,"created_at_ms":1,"attempts":0,'
    '"failed":false,"error":null}';
