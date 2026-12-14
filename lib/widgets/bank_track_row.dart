import 'package:flutter/material.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';

/// Satu baris pengaturan app bank/dompet di layar "Pelacakan otomatis":
/// switch on/off app + (bila daftar dompet tersedia) dropdown dompet tujuan
/// dan field kategori di bawahnya. Nominal tidak ada di baris ini.
class BankTrackRow extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showMapping;
  final String? walletValue;
  final List<Wallet> wallets;
  final ValueChanged<String?> onWalletChanged;
  final String categoryValue;
  final ValueChanged<String> onCategoryChanged;

  /// True bila dompet hasil auto-match label ini juga cocok untuk app
  /// lain (mis. "Blue Bca" untuk BCA dan Blu): jalur live menahan insert
  /// sampai user memilih dompet berbeda di dropdown.
  final bool walletConflict;

  const BankTrackRow({
    super.key,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    required this.showMapping,
    this.walletValue,
    required this.wallets,
    required this.onWalletChanged,
    required this.categoryValue,
    required this.onCategoryChanged,
    this.walletConflict = false,
  });

  @override
  Widget build(BuildContext context) {
    // Chrome mengikuti tema komponen (switch/input Task 2); fungsi
    // dropdown/kategori/switch tidak berubah sama sekali.
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label, style: textTheme.bodyLarge),
          subtitle: Text(subtitle, style: textTheme.bodySmall),
          value: value,
          onChanged: onChanged,
        ),
        if (walletConflict)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: SsrSpace.xs),
            child: Text(
              tr('nt_wallet_conflict'),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (showMapping)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: SsrSpace.md),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: walletValue,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: tr('bt_wallet'),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(tr('bt_auto')),
                      ),
                      for (final w in wallets)
                        DropdownMenuItem<String?>(
                          value: w.id,
                          child: Text(w.name),
                        ),
                    ],
                    onChanged: onWalletChanged,
                  ),
                ),
                const SizedBox(width: SsrSpace.sm),
                Expanded(
                  child: TextFormField(
                    initialValue: categoryValue,
                    decoration: InputDecoration(
                      labelText: tr('bt_cat'),
                      isDense: true,
                    ),
                    onChanged: onCategoryChanged,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
