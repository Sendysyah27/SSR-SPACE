import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/wallet_art.dart';

/// Satu baris di daftar Dompet: ikon jenis + nama + chip jenis + nominal
/// kanan. `balanceText` wajib sudah diformat lewat amt() (atau teks
/// 'Belum termuat') supaya privacy mode "Samarkan nominal" tetap bekerja.
/// Pasangan pastel ikon per jenis dompet ala frame Dompet mockup:
/// kotak pastel rounded + ikon/glyph brand di tengah.
({Color bg, Color fg}) walletTypePastel(
  String type, [
  BuildContext? context,
]) {
  switch (type) {
    case 'bank':
      return (bg: const Color(0xFFCFF5DA), fg: const Color(0xFF1F7A4D));
    case 'ewallet':
      return (bg: DribTokens.purpleBg, fg: DribTokens.purple);
    case 'savings':
      return (bg: const Color(0xFFD9F5E9), fg: Ind.primaryL);
    case 'investment':
      // fg digelapkan dari #A87B0A (3.36) ke #866208 (4.91) di atas bg
      // pastelnya agar tetap lolos AA bila kelak dipakai sebagai teks.
      return (bg: const Color(0xFFFFF0C2), fg: const Color(0xFF866208));
    default:
      final dark = context != null &&
          Theme.of(context).brightness == Brightness.dark;
      return (bg: dark ? Ind.fillD : Ind.fillL, fg: dark ? Ind.primaryD : DribTokens.primaryStrong);
  }
}

class WalletRow extends StatelessWidget {
  final String name;
  final String type;
  final String typeLabel;
  final String balanceText;
  final VoidCallback? onTap;

  const WalletRow({
    super.key,
    required this.name,
    required this.type,
    required this.typeLabel,
    required this.balanceText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pastel = walletTypePastel(type, context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: SsrSpace.sm),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: pastel.bg,
              borderRadius: BorderRadius.circular(SsrRadius.tile),
            ),
            child: Center(child: WalletArt(type, name: name, brandSize: 40)),
          ),
          const SizedBox(width: SsrSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DribTokens.inkOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  typeLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: DribTokens.secondaryOf(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: SsrSpace.sm),
          Flexible(
            child: Text(
              balanceText,
              textAlign: TextAlign.end,
              style: balanceText == tr('w_notloaded')
                  ? Theme.of(context).textTheme.bodySmall
                  : TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: DribTokens.inkOf(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
            ),
          ),
          // Chevron hanya bila baris memang push detail (onTap ada) —
          // kondisi existing dipertahankan, tanpa navigasi baru.
          if (onTap != null) ...[
            const SizedBox(width: SsrSpace.sm),
            DuoIcon(
              AppIcons.chevron,
              size: 14,
              color: DribTokens.secondaryOf(context),
            ),
          ],
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return row;
    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(SsrRadius.card),
      child: row,
    );
  }
}
