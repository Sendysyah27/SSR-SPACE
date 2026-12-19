import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';

/// Dialog konfirmasi sheet: kartu radius 24, ikon gambar di
/// lingkaran, Batal netral + aksi utama. Tap di luar = Batal.
Future<bool> _confirmDialog(
  BuildContext context, {
  required String icon,
  required bool iconRed,
  required String title,
  required String body,
  String? detail,
  required String actionLabel,
  required bool destructive,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final dark = scheme.brightness == Brightness.dark;
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 24,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: destructive
                        ? scheme.error.withValues(alpha: 0.12)
                        : (dark ? Ind.fillD : Ind.fillL),
                  ),
                  child: Center(
                    child: SsrEntryIcon(icon, size: 28, red: iconRed),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (detail != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: dark ? Ind.fillD : Ind.fillL,
                  ),
                  child: Text(
                    detail,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Material(
                      color: dark ? Ind.fillD : Ind.fillL,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(ctx, false),
                        child: SizedBox(
                          height: 50,
                          child: Center(
                            child: Text(
                              tr('cancel'),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Material(
                      color: destructive
                          ? const Color(0xFFC0392B)
                          : scheme.onSurface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(ctx, true),
                        child: SizedBox(
                          height: 50,
                          child: Center(
                            child: Text(
                              actionLabel,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: destructive
                                    ? Colors.white
                                    : scheme.surface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return ok ?? false;
}

/// Konfirmasi hapus: menyebut nama, nominal, dompet secara eksplisit.
Future<bool> showSsrDeleteConfirm(
  BuildContext context, {
  required String name,
  required String amountLabel,
  required String walletName,
}) {
  return _confirmDialog(
    context,
    icon: 'trash',
    iconRed: true,
    title: tr('entry_delete_title'),
    body: tr('entry_delete_body')
        .replaceFirst('{a}', name)
        .replaceFirst('{b}', amountLabel)
        .replaceFirst('{c}', walletName),
    actionLabel: tr('tx_delete'),
    destructive: true,
  );
}

/// Peringatan ganti mata uang dengan angka sebelum/sesudah.
Future<bool> showSsrFxConfirm(
  BuildContext context, {
  required String beforeLabel,
  required String afterLabel,
}) {
  return _confirmDialog(
    context,
    icon: 'warning',
    iconRed: false,
    title: tr('entry_fx_title'),
    body: tr('entry_fx_body'),
    detail: '$beforeLabel → $afterLabel',
    actionLabel: tr('entry_fx_keep'),
    destructive: false,
  );
}

/// Kurs hilang: peringatan eksplisit, nominal tidak dianggap IDR.
/// Hanya Batal (tidak ada jalan menafsir ulang diam-diam).
Future<void> showSsrFxMissing(
  BuildContext context, {
  required String currencyCode,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final dark = scheme.brightness == Brightness.dark;
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 24,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dark ? Ind.fillD : Ind.fillL,
                  ),
                  child: const Center(
                    child: SsrEntryIcon('warning', size: 28),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                tr('entry_fx_title'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('entry_fx_missing_body')
                    .replaceFirst('{a}', currencyCode),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Material(
                color: scheme.onSurface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(ctx),
                  child: SizedBox(
                    height: 50,
                    child: Center(
                      child: Text(
                        tr('cancel'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: scheme.surface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Banner error/peringatan di bawah tab: ikon peringatan gambar +
/// teks. Error merah semantik; peringatan netral (bukan blokir).
class SsrEntryBanner extends StatelessWidget {
  final String message;
  final bool isError;

  const SsrEntryBanner({
    super.key,
    required this.message,
    this.isError = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: isError
            ? scheme.error.withValues(alpha: dark ? 0.18 : 0.10)
            : (dark ? Ind.fillD : Ind.fillL),
        border: Border.all(
          color: isError
              ? scheme.error.withValues(alpha: 0.35)
              : scheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          SsrEntryIcon('warning', size: 20, red: isError),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isError ? scheme.error : scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
