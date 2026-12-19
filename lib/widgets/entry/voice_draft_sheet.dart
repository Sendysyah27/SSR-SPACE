import 'package:flutter/material.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/widgets/category_clay_icon.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/datetime.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/ai_energy.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';
import 'package:ssr_space/widgets/entry/voice_listening_sheet.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_save.dart';

/// Hasil urai suara menjadi draft transaksi (nominal dalam IDR).
/// Adapter tipis di atas [QuickInput]: tak bikin model duplikat, hanya
/// menambah judul + waktu untuk layar review.
class VoiceDraft {
  final double amount;
  final String type; // 'in' | 'out'
  final String? category;
  final String? walletName;
  final String title;
  final String note;
  final DateTime dateTime;

  /// Sumber hasil urai suara: 'ai' (model AI) atau 'device'
  /// (pengenal on-device). Ditampilkan di draft agar user tahu
  /// jalur mana yang menghasilkan draft ini.
  final String source;

  const VoiceDraft({
    required this.amount,
    required this.type,
    this.category,
    this.walletName,
    required this.title,
    this.note = '',
    required this.dateTime,
    this.source = 'device',
  });
}

/// Alur suara gaya SSR: listening -> draft review -> simpan.
/// true bila tersimpan (pemanggil boleh muat ulang).
Future<bool> openSsrVoiceFlow(BuildContext context) async {
  // +339 satu sheet berkesinambungan: suara -> proses -> draft
  // glass morph di sheet yang sama, tanpa tutup-buka.
  final result = await showVoiceFlowSheet(context);
  if (result == null || !context.mounted) return false;
  final (action, draft) = result;
  if (action == 'edit' && draft != null) {
    await showSsrEntrySheet(
      context,
      initialPrefill: SsrEntryPrefill(
        amountIdr: draft.amount,
        type: draft.type,
        category: draft.category,
        walletName: draft.walletName,
        title: draft.title,
        note: draft.note,
        dateTime: draft.dateTime,
      ),
    );
    return true;
  }
  return action == 'saved';
}

/// Layar "Draft Siap" gaya SSR: ringkasan hasil tangkapan suara +
/// tombol Edit (buka entry sheet prefilled) & Simpan (jalur simpan tunggal).
/// true bila tersimpan.
Future<bool> showVoiceDraftSheet(BuildContext context, VoiceDraft draft) async {
  var saved = false;
  var edited = false;
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    showDragHandle: false,
    builder: (sheetCtx) => VoiceDraftBody(
      draft: draft,
      onSaved: () {
        saved = true;
        Navigator.of(sheetCtx).pop();
      },
      onEdit: () {
        edited = true;
        Navigator.of(sheetCtx).pop();
      },
    ),
  );
  if (edited && context.mounted) {
    await showSsrEntrySheet(
      context,
      initialPrefill: SsrEntryPrefill(
        amountIdr: draft.amount,
        type: draft.type,
        category: draft.category,
        walletName: draft.walletName,
        title: draft.title,
        note: draft.note,
        dateTime: draft.dateTime,
      ),
    );
    return true;
  }
  return saved;
}

/// Isi draft glass (+339): dipakai sheet draft mandiri DAN fase
/// draft di sheet suara gabungan. Logika simpan tidak berubah.
class VoiceDraftBody extends StatefulWidget {
  final VoiceDraft draft;
  final VoidCallback onSaved;
  final VoidCallback onEdit;
  const VoiceDraftBody({
    super.key,
    required this.draft,
    required this.onSaved,
    required this.onEdit,
  });

  @override
  State<VoiceDraftBody> createState() => _VoiceDraftBodyState();
}

class _VoiceDraftBodyState extends State<VoiceDraftBody> {
  List<Wallet> _wallets = const [];
  bool _saving = false;
  String? _err;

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
      if (mounted) setState(() => _wallets = ws);
    } catch (_) {}
  }

  String? _resolveWalletId() {
    if (_wallets.isEmpty) return null;
    final wn = widget.draft.walletName?.trim().toLowerCase();
    if (wn != null && wn.isNotEmpty) {
      for (final w in _wallets) {
        if (w.name.toLowerCase() == wn) return w.id;
      }
    }
    return _wallets.first.id;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _err = null;
    });
    final orgId = await activeOrgId();
    String? err;
    if (orgId.isEmpty) {
      err = tr('vc_error');
    } else {
      final d = widget.draft;
      err = await persistSsrTx(
        orgId: orgId,
        type: d.type,
        amountIdr: d.amount,
        walletId: _resolveWalletId(),
        category: d.category,
        title: d.title,
        note: d.note,
        day: DateTime(d.dateTime.year, d.dateTime.month, d.dateTime.day),
      );
    }
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _err = err;
      });
      return;
    }
    widget.onSaved();
  }

  Widget _circle(IconData icon, Color color) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.15),
      ),
      alignment: Alignment.center,
      child: SsrIcon(icon, size: 26, color: color),
    );
  }

  Widget _row(ColorScheme scheme, String label, String value,
      {bool strong = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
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
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                color: scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.13),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SsrIcon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _catChip(String? category, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.13),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CategoryClayIcon(category: category, size: 20),
          const SizedBox(width: 6),
          Text(
            category ?? '-',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final d = widget.draft;
    final catColor = scheme.onSurface;
    final dt = d.dateTime;
    final ymd =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    final walletColor = scheme.primary;
    final rows = <(String, String, bool)>[
      (tr('voice_d_title'), d.title.isEmpty ? '-' : d.title, true),
      (tr('voice_d_datetime'), txWhenLabel(ymd, dt.toIso8601String()), false),
      (tr('voice_d_wallet'), d.walletName ?? '-', false),
      (tr('voice_d_category'), d.category ?? '-', false),
      (tr('voice_d_subcategory'), '-', false),
      (tr('voice_d_type'), d.type == 'in' ? tr('tx_in') : tr('tx_out'), false),
      (tr('voice_d_note'), d.note.isEmpty ? '-' : d.note, false),
      (
        tr('voice_source'),
        d.source == 'ai'
            ? tr('voice_source_ai')
            : tr('voice_source_device'),
        false,
      ),
    ];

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
          const SizedBox(height: 14),
          AiStaggerIn(
            index: 0,
            child: Text(
              tr('voice_draft_title'),
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 16),
          Flexible(
            child: SingleChildScrollView(
              child: AiGlassCard(
                child: Column(
                  children: [
                    // Orb suara menyusut jadi header draft: lingkaran
                    // dompet -> kategori masuk berjenjang.
                    AiStaggerIn(
                      index: 1,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _circle(AppIcons.wallet, walletColor),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 20,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          CategoryClayIcon(category: d.category, size: 56),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AiStaggerIn(
                      index: 2,
                      child: Text(
                        amt(d.amount),
                        style: TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    AiStaggerIn(
                      index: 3,
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _chip(
                            AppIcons.wallet,
                            d.walletName ?? '-',
                            walletColor,
                          ),
                          _catChip(d.category, catColor),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < rows.length; i++)
                      AiStaggerIn(
                        index: 3 + i,
                        child: _row(
                          scheme,
                          rows[i].$1,
                          rows[i].$2,
                          strong: rows[i].$3,
                        ),
                      ),
                  ],
                ),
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
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor:
                        scheme.primary.withValues(alpha: 0.08),
                    side: BorderSide(
                      color: scheme.primary.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SsrRadius.button),
                    ),
                  ),
                  onPressed: _saving ? null : widget.onEdit,
                  child: Text(
                    tr('voice_d_edit'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(SsrRadius.button),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          tr('voice_d_save'),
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
