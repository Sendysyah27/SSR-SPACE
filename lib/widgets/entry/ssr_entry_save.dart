import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/budget_alert_notify.dart';
import 'package:ssr_space/services/currency.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/space_service.dart';
import 'package:ssr_space/services/today_widget.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';
import 'package:ssr_space/services/tx_input_logic.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/services/wallet_usage.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// SATU jalur simpan SSR Entry Sheet (fondasi tahap 1): semua mode
/// (baru/edit termasuk ganti tipe, transfer + fee + beda mata uang,
/// penyesuaian berlabel, tamu) lewat sini. Validasi bentuk form
/// dilakukan pemanggil; di sini validasi data + persist + hook
/// sesudah simpan (budget alert, widget, cache dompet).
/// Null = sukses; non-null = pesan error jujur (sudah lewat tr()).
///
/// Semantik nominal: [amountIdr] kanonis IDR; [currency] +
/// [amountOriginal] nominal asal yang diketik; [fxRate] IDR per unit
/// [currency] (diisi otomatis dari kurs bila null dan kurs ada);
/// [amountTo] nominal diterima tujuan (mata uang tujuan);
/// [feeAmount] biaya admin mata uang dompet asal.
/// Kurs mata uang non-IDR hilang = error eksplisit, tidak pernah
/// disimpan sebagai IDR diam-diam.
/// [adjustmentLabel] non-null = penyesuaian saldo berlabel:
/// kategori dipaksa Penyesuaian + judul label itu.
/// Edit: [editingId] terisi; field baru yang kosong dikosongkan
/// sungguhan di server (clearNewFields), bukan tertinggal lama.
Future<({String? error, String? id})> persistSsrTxWithId({
  required String orgId,
  required String type,
  required double amountIdr,
  String? walletId,
  String? toWalletId,
  String? category,
  String? title,
  List<String>? tags,
  String? note,
  required DateTime day,
  TimeOfDay? time,
  bool useTime = false,
  String? editingId,
  String? currency,
  double? amountOriginal,
  double? amountTo,
  double? fxRate,
  double? feeAmount,
  String? adjustmentLabel,
}) async {
  final cur = (currency ?? 'IDR').trim().toUpperCase();
  var rate = fxRate;
  if (cur != 'IDR') {
    rate ??= CurrencyService.fxRateFor(cur);
    if (rate == null) return (error: tr('tx_err_fx_missing'), id: null);
  } else {
    rate = null;
  }
  if ((feeAmount ?? 0) < 0) return (error: tr('tx_err_fee'), id: null);
  if (amountTo != null && amountTo <= 0) {
    return (error: tr('tx_err_amount_to'), id: null);
  }

  final isAdjustment =
      adjustmentLabel != null && adjustmentLabel.trim().isNotEmpty;
  final effCategory = isAdjustment ? kAdjustmentCategory : category;
  final effTitle = isAdjustment ? adjustmentLabel.trim() : title;
  final effTags = sanitizeTags([
    ...?tags,
    if (isAdjustment) kAdjustmentCategory,
  ]);
  final effCurrency = cur == 'IDR' && amountOriginal == null ? null : cur;
  final when = txWhen(
    day,
    hour: useTime ? time?.hour : null,
    minute: useTime ? time?.minute : null,
  );
  final clear = <String>{
    if (editingId != null) ...[
      if (effTitle == null || effTitle.trim().isEmpty) 'title',
      if (effTags == null) 'tags',
      if (effCurrency == null) 'currency',
      if (amountOriginal == null) 'amount_original',
      if (amountTo == null) 'amount_to',
      if (rate == null) 'fx_rate',
      if (feeAmount == null) 'fee_amount',
    ],
  };
  try {
    if (orgId == guestOrgId) {
      final store = await GuestStore.open();
      String? newId;
      if (editingId != null) {
        await store.update(
          id: editingId,
          type: type,
          amount: amountIdr,
          walletId: walletId,
          toWalletId: type == 'transfer' ? toWalletId : null,
          category: effCategory,
          note: note,
          date: when.date,
          createdAt: when.createdAt,
          title: effTitle,
          tags: effTags,
          currency: effCurrency,
          amountOriginal: amountOriginal,
          amountTo: type == 'transfer' ? amountTo : null,
          fxRate: rate,
          feeAmount: feeAmount,
          clearNewFields: clear,
        );
      } else {
        newId = await store.add(
          type: type,
          amount: amountIdr,
          walletId: walletId,
          toWalletId: type == 'transfer' ? toWalletId : null,
          category: effCategory,
          note: note,
          date: when.date,
          createdAt: when.createdAt,
          title: effTitle,
          tags: effTags,
          currency: effCurrency,
          amountOriginal: amountOriginal,
          amountTo: type == 'transfer' ? amountTo : null,
          fxRate: rate,
          feeAmount: feeAmount,
        );
      }
      return (error: null, id: editingId ?? newId);
    }
    final svc = TransactionService();
    String? savedId = editingId;
    if (editingId != null) {
      await svc.update(
        id: editingId,
        orgId: orgId,
        type: type,
        amount: amountIdr,
        walletId: walletId,
        toWalletId: type == 'transfer' ? toWalletId : null,
        category: effCategory,
        note: note,
        date: when.date,
        createdAt: when.createdAt,
        title: effTitle,
        tags: effTags,
        currency: effCurrency,
        amountOriginal: amountOriginal,
        amountTo: type == 'transfer' ? amountTo : null,
        fxRate: rate,
        feeAmount: feeAmount,
        clearNewFields: clear,
      );
    } else {
      savedId = await svc.add(
        orgId: orgId,
        type: type,
        amount: amountIdr,
        walletId: walletId,
        toWalletId: type == 'transfer' ? toWalletId : null,
        category: effCategory,
        note: note,
        date: when.date,
        createdAt: when.createdAt,
        title: effTitle,
        tags: effTags,
        currency: effCurrency,
        amountOriginal: amountOriginal,
        amountTo: type == 'transfer' ? amountTo : null,
        fxRate: rate,
        feeAmount: feeAmount,
      );
    }
    if (walletId != null) {
      try {
        await noteWalletUsed(walletId);
      } catch (_) {}
    }
    if (type == 'transfer' && toWalletId != null) {
      try {
        await noteWalletUsed(toWalletId);
      } catch (_) {}
    }
    unawaited(BudgetAlertNotify.check(orgId));
    unawaited(refreshBudgetWidgetSnapshot(orgId).catchError((_) {}));
    WalletCache.invalidate();
    return (error: null, id: savedId);
  } catch (e) {
    return (error: ssrTxError(e), id: null);
  }
}


/// Varian lama [persistSsrTxWithId]: null = sukses, non-null = error.
/// Pemanggil yang butuh id transaksi (tautan Patungan) pakai varian
/// WithId; jalur simpan tetap satu.
Future<String?> persistSsrTx({
  required String orgId,
  required String type,
  required double amountIdr,
  String? walletId,
  String? toWalletId,
  String? category,
  String? title,
  List<String>? tags,
  String? note,
  required DateTime day,
  TimeOfDay? time,
  bool useTime = false,
  String? editingId,
  String? currency,
  double? amountOriginal,
  double? amountTo,
  double? fxRate,
  double? feeAmount,
  String? adjustmentLabel,
}) async {
  final r = await persistSsrTxWithId(
    orgId: orgId,
    type: type,
    amountIdr: amountIdr,
    walletId: walletId,
    toWalletId: toWalletId,
    category: category,
    title: title,
    tags: tags,
    note: note,
    day: day,
    time: time,
    useTime: useTime,
    editingId: editingId,
    currency: currency,
    amountOriginal: amountOriginal,
    amountTo: amountTo,
    fxRate: fxRate,
    feeAmount: feeAmount,
    adjustmentLabel: adjustmentLabel,
  );
  return r.error;
}

/// Hapus lewat jalur yang sama + refresh budget/widget/cache
/// sesudahnya (dulu hapus tidak me-refresh apa pun).
/// Null = sukses; non-null = pesan error jujur.
Future<String?> deleteSsrTx({
  required String orgId,
  required String txId,
}) async {
  try {
    if (orgId == guestOrgId) {
      await (await GuestStore.open()).delete(txId);
      return null;
    }
    await TransactionService().delete(txId, orgId);
    unawaited(BudgetAlertNotify.check(orgId));
    unawaited(refreshBudgetWidgetSnapshot(orgId).catchError((_) {}));
    WalletCache.invalidate();
    return null;
  } catch (e) {
    return ssrTxError(e);
  }
}

/// Pesan error jujur (bukan teknis) untuk hasil [persistSsrTx].
String ssrTxError(Object e) {
  if (e is SpaceException) return e.message;
  if (e is PostgrestException) {
    switch (e.code) {
      case '42501':
        return tr('tx_err_42501');
      case '23503':
        return tr('tx_err_23503');
      case '23514':
        return tr('tx_err_23514');
      case '23505':
        return tr('tx_err_23505');
      case 'TX_GONE':
        return tr('tx_err_gone');
    }
  }
  return tr('tx_err_generic').replaceFirst('{a}', tr('tx_act_save'));
}
