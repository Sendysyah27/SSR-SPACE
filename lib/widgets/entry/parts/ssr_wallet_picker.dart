import 'package:flutter/material.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/wallet_usage.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/currency.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';
import 'package:ssr_space/widgets/wallet_art.dart';

/// Urutan picker dompet: most-used di atas, lalu abjad.
/// Nama dompet tidak pernah diubah sistem.
List<Wallet> sortSsrWallets(List<Wallet> wallets) {
  final names = <String, String>{for (final w in wallets) w.id: w.name};
  final byId = <String, Wallet>{for (final w in wallets) w.id: w};
  return [
    for (final id in sortIdsByUse(walletUseCounts.value, names))
      if (byId[id] != null) byId[id]!,
  ];
}

/// Subjudul baris dompet: mata uang + saldo (mask-aware untuk IDR).
String ssrWalletBalanceLabel(Wallet w, Map<String, double> balances) {
  final bal = balances[w.id];
  if (bal == null) return w.currency;
  if (w.currency == 'IDR') return '${w.currency} · ${amt(bal)}';
  return '${w.currency} · ${formatMoney(bal, w.currency)}';
}

/// Baris dompet premium: brand gambar + nama persis data + saldo +
/// centang gambar bila terpilih. Dipakai di sheet dan picker.
class SsrWalletRow extends StatelessWidget {
  final Wallet? wallet;
  final String label;
  final String placeholder;
  final Map<String, double> balances;
  final bool selected;
  final bool error;
  final bool showLabel;
  final VoidCallback onTap;

  const SsrWalletRow({
    super.key,
    required this.wallet,
    required this.label,
    required this.placeholder,
    required this.balances,
    this.selected = false,
    this.error = false,
    this.showLabel = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final w = wallet;
    return Material(
      color: dark ? Ind.fillD : Ind.fillL,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: error
                  ? scheme.error
                  : selected
                      ? scheme.onSurface
                      : Colors.transparent,
              width: selected || error ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              if (w != null) ...[
                WalletArt(w.type, name: w.name, size: 40),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showLabel)
                      Text(
                        label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      w?.name ?? placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: w == null
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                    if (w != null)
                      Text(
                        ssrWalletBalanceLabel(w, balances),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                          fontFeatures: const [
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (selected)
                const SsrEntryIcon(
                  'check',
                  size: 22,
                  forceWhite: false,
                )
              else
                const SsrEntryIcon('chevron', size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Panel picker dompet (most-used lalu abjad, saldo, centang gambar).
Future<String?> showSsrWalletPicker(
  BuildContext context, {
  required List<Wallet> wallets,
  required Map<String, double> balances,
  required String? selectedId,
}) {
  final ordered = sortSsrWallets(wallets);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('entry_pick_wallet'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            tr('entry_pick_wallet_sub'),
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const SsrEntryIcon('close', size: 20),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: ordered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final w = ordered[i];
                    return SsrWalletRow(
                      wallet: w,
                      label: w.currency,
                      placeholder: w.name,
                      balances: balances,
                      selected: w.id == selectedId,
                      showLabel: false,
                      onTap: () => Navigator.pop(ctx, w.id),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
