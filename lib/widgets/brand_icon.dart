import 'package:flutter/material.dart';
import 'package:ssr_space/services/brand_icon.dart';
import 'package:ssr_space/theme/app_theme.dart';

/// Ikon brand hasil generate (tile logo bank/e-wallet/merchant),
/// sudut membulat mengikuti tile yang ada. Aset hilang -> [fallback]
/// (ikon kategori/tipe lama), tidak pernah kotak kosong.
class BrandIcon extends StatelessWidget {
  final String id;
  final double size;
  final Widget fallback;

  const BrandIcon({
    super.key,
    required this.id,
    required this.size,
    required this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(SsrRadius.tile),
      // Monokrom total +347: logo brand dirender grayscale di semua
      // permukaan (Dompet stack sudah B/W +345, kini TxRow/WalletArt).
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.299, 0.587, 0.114, 0, 0,
          0.299, 0.587, 0.114, 0, 0,
          0.299, 0.587, 0.114, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: Image.asset(
          brandIconAsset(id),
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) => SizedBox(
            width: size,
            height: size,
            child: Center(child: fallback),
          ),
        ),
      ),
    );
  }
}
