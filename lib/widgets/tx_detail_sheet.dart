import 'package:flutter/material.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/datetime.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/premium/glass_sheet.dart';
import 'package:ssr_space/widgets/premium/premium_button.dart';
import 'package:ssr_space/widgets/drib_card.dart';
import 'package:ssr_space/services/receipt_scan_parse.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_dialogs.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_save.dart';

/// Detail transaksi read-only dari ketuk notif tersimpan.
/// Kembalikan true bila user pilih Lihat di Transaksi.
Future<bool?> showTxDetailSheet(
  BuildContext context,
  SaasTransaction tx,
  String orgId,
) {
  return showGlassSheet<bool>(
    context: context,
    useSafeArea: true,
    builder: (_) =>
        GlassSheetScaffold(child: _TxDetailSheet(tx: tx, orgId: orgId)),
  );
}

class _TxDetailSheet extends StatelessWidget {
  final SaasTransaction tx;
  final String orgId;

  const _TxDetailSheet({required this.tx, required this.orgId});

  Future<Map<String, String>> _names() async {
    try {
      final ws = await WalletService().list(orgId);
      return {for (final w in ws) w.id: w.name};
    } catch (_) {
      return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    final dir = tx.type == 'in'
        ? tr('tx_in')
        : tx.type == 'transfer'
            ? tr('tx_transfer')
            : tr('tx_out');
    return FutureBuilder<Map<String, String>>(
        future: _names(),
        builder: (context, snap) {
          final names = snap.data ?? {};
          final wallet = names[tx.walletId] ?? '…';
          final toWallet = tx.toWalletId == null
              ? null
              : (names[tx.toWalletId] ?? '…');
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              SsrSpace.lg,
              SsrSpace.sm,
              SsrSpace.lg,
              SsrSpace.xl,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr('td_title'),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: SsrSpace.sm),
                DribCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '$dir ${amt(tx.amount)}',
                        style: DribTokens.bigNumber(
                            size: 26,
                            color: Theme.of(context).colorScheme.onSurface),
                      ),
                      const SizedBox(height: SsrSpace.sm),
                      _row(context, tr('td_wallet'), wallet),
                      if (toWallet != null)
                        _row(context, tr('td_towallet'), toWallet),
                      _row(
                        context,
                        tr('tx_f_cat'),
                        (tx.category?.isEmpty ?? true)
                            ? '-'
                            : tx.category!,
                      ),
                      _receiptNoteRow(context, tx),
                      _row(
                        context,
                        tr('tx_f_date'),
                        txWhenLabel(tx.date, tx.createdAt),
                      ),
                      if (tx.code != null && tx.code!.isNotEmpty)
                        _row(context, 'TX', tx.code!),
                    ],
                  ),
                ),
                const SizedBox(height: SsrSpace.md),
                PremiumButton(
                  label: tr('td_view'),
                  onPressed: () => Navigator.pop(context, true),
                  gradient: LinearGradient(
                    colors: [
                      DribTokens.primaryOf(context),
                      DribTokens.primaryOf(context),
                    ],
                  ),
                  foreground: Theme.of(context).colorScheme.onPrimary,
                ),
                const SizedBox(height: SsrSpace.sm),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(tr('td_close')),
                ),
              ],
            ),
          );
        },
      );
  }

  Widget _receiptNoteRow(BuildContext context, SaasTransaction tx) {
    final theme = Theme.of(context);
    final note = (tx.note?.isEmpty ?? true) ? '-' : tx.note!;
    final receipt = isReceiptDetailNote(tx.note);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(tr('tx_f_note'), style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: Text(
              note,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontFamily: receipt ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
/// Detail transaksi ala referensi (adaptasi konsep, tanpa brand):
/// header amount besar + lingkaran panah pastel + "IDR · Expense",
/// rows Title/Category/Wallet/Date/Time/Note (label kiri, nilai kanan),
/// tombol hapus (pink soft) + Edit (gelap).
///
/// Kembalikan true bila ada perubahan (edit tersimpan / dihapus) agar
/// pemanggil bisa muat ulang. Fungsi lama [showTxDetailSheet] (jalur
/// notif) tidak diubah.
Future<bool> showSsrTxDetailSheet(
  BuildContext context,
  SaasTransaction tx,
) async {
  var changed = false;
  var doEdit = false;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    builder: (_) => _SsrTxDetailSheet(
      tx: tx,
      onChanged: () => changed = true,
      onEdit: () => doEdit = true,
    ),
  );
  if (doEdit && context.mounted) {
    final saved = await showSsrEntrySheet(context, editing: tx);
    return saved || changed;
  }
  return changed;
}

class _SsrTxDetailSheet extends StatefulWidget {
  final SaasTransaction tx;
  final VoidCallback onChanged;
  final VoidCallback onEdit;

  const _SsrTxDetailSheet({
    required this.tx,
    required this.onChanged,
    required this.onEdit,
  });

  @override
  State<_SsrTxDetailSheet> createState() => _SsrTxDetailSheetState();
}

class _SsrTxDetailSheetState extends State<_SsrTxDetailSheet> {
  bool _deleting = false;
  String? _err;
  Map<String, String> _walletNames = const {};

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    try {
      final orgId = await activeOrgId();
      if (orgId.isEmpty || !mounted) return;
      final ws = await WalletService().list(orgId);
      if (mounted) {
        setState(() => _walletNames = {for (final w in ws) w.id: w.name});
      }
    } catch (_) {}
  }

  SaasTransaction get tx => widget.tx;

  bool get isIncome => tx.type == 'in';
  bool get isTransfer => tx.type == 'transfer';

  Color _amountColor(ColorScheme scheme) {
    if (isIncome) return scheme.primary;
    if (isTransfer) return scheme.onSurface;
    return scheme.error;
  }

  String _signedAmount() {
    final nominal = amt(tx.amount);
    if (isIncome) return '+$nominal';
    if (isTransfer) return nominal;
    return '-$nominal';
  }

  String _typeLabel() {
    if (isIncome) return tr('txd_idr_in');
    if (isTransfer) return tr('txd_idr_transfer');
    return tr('txd_idr_out');
  }

  /// Judul: kolom title; data lama format bakar diurai hanya pola
  /// yakin (parseLegacyNote); fallback kategori.
  String _title() {
    final t = tx.title?.trim() ?? '';
    if (t.isNotEmpty) return t;
    final legacy = parseLegacyNote(tx.note).title;
    if (legacy != null && legacy.isNotEmpty) return legacy;
    final cat = tx.category?.trim() ?? '';
    if (cat.isNotEmpty) return cat;
    return '-';
  }

  List<String> _tags() =>
      tx.tags ?? parseLegacyNote(tx.note).tags;

  Future<void> _delete() async {
    if (_deleting) return;
    final ok = await showSsrDeleteConfirm(
      context,
      name: _title(),
      amountLabel: amt(tx.amount),
      walletName: _walletNames[tx.walletId] ?? '-',
    );
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _deleting = true;
      _err = null;
    });
    try {
      var orgId = await activeOrgId();
      if (orgId.isEmpty && await guestModeActive()) orgId = guestOrgId;
      if (orgId.isEmpty) throw Exception(tr('entry_no_org'));
      final err = await deleteSsrTx(orgId: orgId, txId: tx.id);
      if (err != null) throw Exception(err);
      if (!mounted) return;
      widget.onChanged();
      Navigator.of(context).pop();
      showSsrDeletedUndo(messenger, orgId: orgId, tx: tx);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _err = e.toString();
      });
    }
  }

  Widget _row(ColorScheme scheme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: scheme.brightness == Brightness.dark
                    ? scheme.onSurfaceVariant
                    : DribTokens.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final amountColor = _amountColor(scheme);
    final arrowIcon = isIncome ? AppIcons.txIn : AppIcons.txOut;
    final walletName = _walletNames[tx.walletId] ?? '…';
    final dateStr = dayLabel(tx.date);
    final timeStr = txTime(tx.createdAt);

    return Container(
      decoration: BoxDecoration(
        color: DribTokens.cardOf(context),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(DribTokens.sheetRadius),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              color: Theme.of(context).bottomSheetTheme.dragHandleColor ??
                  scheme.outlineVariant,
            ),
          ),
          const SizedBox(height: 16),
          // Kotak pastel panah arah
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: amountColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: DuoIcon(arrowIcon, size: 26, color: amountColor),
          ),
          const SizedBox(height: 12),
          Text(
            _title(),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          // Amount besar
          Text(
            _signedAmount(),
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: amountColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _typeLabel(),
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: DribTokens.borderOf(context)),
          const SizedBox(height: 8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _row(scheme, tr('txd_title'), _title()),
                  _row(
                    scheme,
                    tr('txd_category'),
                    (tx.category?.isEmpty ?? true) ? '-' : tx.category!,
                  ),
                  _row(scheme, tr('tx_f_wallet'), walletName),
                  if (tx.toWalletId != null)
                    _row(
                      scheme,
                      tr('td_towallet'),
                      _walletNames[tx.toWalletId] ?? '…',
                    ),
                  if (_tags().isNotEmpty)
                    _row(scheme, tr('txd_tags'), _tags().join(', ')),
                  if (tx.amountOriginal != null && tx.currency != null)
                    _row(
                      scheme,
                      tr('txd_original'),
                      '${tx.amountOriginal} ${tx.currency}',
                    ),
                  if (tx.amountTo != null)
                    _row(scheme, tr('txd_amount_to'), '${tx.amountTo}'),
                  if ((tx.feeAmount ?? 0) > 0)
                    _row(scheme, tr('txd_fee'), '${tx.feeAmount}'),
                  _row(scheme, tr('tx_f_date'), dateStr.isEmpty ? '-' : dateStr),
                  _row(scheme, tr('txd_time'), timeStr.isEmpty ? '-' : timeStr),
                  _row(
                    scheme,
                    tr('tx_f_note'),
                    (tx.note?.isEmpty ?? true) ? '-' : tx.note!,
                  ),
                ],
              ),
            ),
          ),
          if (_err != null) ...[
            const SizedBox(height: 8),
            Text(
              _err!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: scheme.error),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).brightness ==
                            Brightness.dark
                        ? Ind.fillD
                        : Ind.fillL,
                    foregroundColor: scheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SsrRadius.button),
                    ),
                  ),
                  onPressed: _deleting
                      ? null
                      : () {
                          widget.onEdit();
                          Navigator.of(context).pop();
                        },
                  child: Text(
                    tr('txd_edit'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).brightness ==
                            Brightness.dark
                        ? AppColors.chipWarnBgDark
                        : AppColors.chipWarnBg,
                    foregroundColor: scheme.error,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SsrRadius.button),
                    ),
                  ),
                  onPressed: _deleting ? null : _delete,
                  child: _deleting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          tr('tx_delete'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
