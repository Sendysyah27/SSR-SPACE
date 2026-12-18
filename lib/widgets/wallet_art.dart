import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ssr_space/services/brand_icon.dart';
import 'package:ssr_space/services/wallet_brand.dart';
import 'package:ssr_space/widgets/brand_icon.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';

/// Ikon dompet per tipe dari SVG redrawn (P2 wallet-svg-pack).
/// Gaya garis 1.5px, warna via colorFilter (file tanpa warna hardcode).
/// Tipe tak dikenal -> cash. File hilang -> lingkaran fallback.
String walletSvgPath(String type) {
  switch (type) {
    case 'bank':
      return 'assets/illustrations/wallet_bank.svg';
    case 'ewallet':
      return 'assets/illustrations/wallet_ewallet.svg';
    default:
      return 'assets/illustrations/wallet_cash.svg';
  }
}

class WalletArt extends StatelessWidget {
  final String type;
  final double size;

  /// Nama dompet: bila cocok brand, tampil logo brand asli
  /// (fallback badge monogram lama bila aset gagal dimuat).
  final String? name;

  /// Ukuran logo brand; null = sama dengan [size]. Tile dompet 46
  /// meneruskan 40 agar logo mengisi tile, badge poster tetap kecil.
  final double? brandSize;

  const WalletArt(this.type,
      {super.key, this.size = 22, this.name, this.brandSize});

  @override
  Widget build(BuildContext context) {
    final brandId = detectBrandIcon([name]);
    final brand = brandForWallet(name);
    if (brandId != null) {
      return BrandIcon(
        id: brandId,
        size: brandSize ?? size,
        fallback: brand != null
            ? _BrandBadge(brand: brand, size: brandSize ?? size)
            : const SizedBox.shrink(),
      );
    }
    if (brand != null) return _BrandBadge(brand: brand, size: size);
    final scheme = Theme.of(context).colorScheme;
    return SvgPicture.asset(
      walletSvgPath(type),
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(scheme.primary, BlendMode.srcIn),
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: scheme.outline,
        ),
        child: DuoIcon(
          AppIcons.walletCash,
          size: size * 0.7,
          color: scheme.primary,
        ),
      ),
    );
  }
}

/// Badge monogram brand: kotak warna brand + 1-4 huruf putih tebal.
class _BrandBadge extends StatelessWidget {
  final WalletBrand brand;
  final double size;

  const _BrandBadge({required this.brand, required this.size});

  @override
  Widget build(BuildContext context) {
    // Monokrom total +347: warna brand dinetralkan ke abu luminansi
    // yang sama; data argb identitas tidak diubah.
    final c = Color(brand.argb);
    final lum = (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255;
    final v = lum.round().clamp(0, 255);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.fromARGB(255, v, v, v),
        borderRadius: BorderRadius.circular(SsrRadius.tile),
      ),
      child: Center(
        child: Text(
          brand.short,
          style: TextStyle(
            color: v > 150 ? Colors.black : Colors.white,
            fontSize: size * (brand.short.length > 2 ? 0.26 : 0.34),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
