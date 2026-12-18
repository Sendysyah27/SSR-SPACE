import 'package:flutter/material.dart';
import 'package:ssr_space/services/category_icons.dart';
import 'package:ssr_space/theme/app_icons.dart';

/// Ikon kategori clay hitam-putih hasil generate (+345): tile abu muda
/// di tema terang, tile charcoal di tema gelap, varian mengikuti
/// brightness. Kategori custom/tak dikenal jatuh ke tile Lainnya (tag).
/// [metaIcon] = kunci ikon kustomisasi user (picker kategori) bila ada;
/// kunci itu menang atas kata kunci nama kategori.
class CategoryClayIcon extends StatelessWidget {
  final String? category;
  final String? metaIcon;
  final double size;

  const CategoryClayIcon({
    super.key,
    required this.category,
    this.metaIcon,
    this.size = 38,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final asset = metaIcon != null
        ? clayAssetForMetaIcon(metaIcon!, dark: dark)
        : clayAssetForCategory(category, dark: dark);
    final radius = size * 0.28;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: dark ? const Color(0xFF2C2C2C) : const Color(0xFFF3F3F3),
          child: Center(
            child: DuoIcon(
              AppIcons.categoryFallback,
              size: size / 2,
              color: dark ? Colors.white : Colors.black,
            ),
          ),
        ),
      ),
    );
  }
}
