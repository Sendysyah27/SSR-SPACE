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
    );
  }
}
