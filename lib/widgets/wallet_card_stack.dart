import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/services/brand_icon.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';

/// Tumpukan kartu dompet vertikal overlap (+345): tiap dompet satu
/// kartu debit hitam-putih; strip atas tiap kartu (nama + tipe + logo
/// lingkaran pojok kanan atas) terlihat dan cukup tinggi untuk diketuk,
/// kartu terbawah/front tampil penuh dengan saldo. Ketuk kartu mana pun
/// = detail (perilaku lama). Gelap = kartu hitam logo putih, terang =
/// kartu putih logo hitam; logo brand existing dimonokromkan
/// (grayscale, di gelap + invert) agar ciri khas tetap terbaca.
/// Tanpa logo brand: inisial di lingkaran hitam-putih.
class WalletCardStack extends StatelessWidget {
  final List<Wallet> items;
  final String Function(String type) typeLabelOf;
  final String Function(String walletId) balanceTextOf;
  final void Function(Wallet wallet) onTap;

  const WalletCardStack({
    super.key,
    required this.items,
    required this.typeLabelOf,
    required this.balanceTextOf,
    required this.onTap,
  });

  static const double cardHeight = 196;
  static const double stripHeight = 68;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final totalHeight = stripHeight * (items.length - 1) + cardHeight;
    return SizedBox(
      height: totalHeight,
      child: Stack(
        children: [
          for (var i = 0; i < items.length; i++)
            Positioned(
              top: stripHeight * i,
              left: 0,
              right: 0,
              height: cardHeight,
              // RepaintBoundary: shadow + ColorFiltered logo tiap kartu
              // tak ikut repaint saat scroll/animasi kartu lain (+346).
              child: RepaintBoundary(
                child: _WalletDebitCard(
                  wallet: items[i],
                  typeLabel: typeLabelOf(items[i].type),
                  balanceText: balanceTextOf(items[i].id),
                  front: i == items.length - 1,
                  onTap: () => onTap(items[i]),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kartu dompet dengan animasi klik (+346): tekan = skala 0,985 +
/// turun 2px, lepas = terangkat (skala 1,015, naik 6px, bayangan
/// menguat) lalu navigasi detail sesudah maks 150ms. Hanya transform
/// + bayangan (compositor), tap recognizer tak menghalangi scroll,
/// strip atas tetap area ketuk yang sama. Reduce-motion = langsung.
class _WalletDebitCard extends StatefulWidget {
  final Wallet wallet;
  final String typeLabel;
  final String balanceText;
  final bool front;
  final VoidCallback onTap;

  const _WalletDebitCard({
    required this.wallet,
    required this.typeLabel,
    required this.balanceText,
    required this.front,
    required this.onTap,
  });

  @override
  State<_WalletDebitCard> createState() => _WalletDebitCardState();
}

class _WalletDebitCardState extends State<_WalletDebitCard> {
  bool _pressed = false;
  bool _lifted = false;
  Timer? _navTimer;

  @override
  void dispose() {
    _navTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    SsrHaptics.light();
    if (SsrMotion.reduced(context)) {
      widget.onTap();
      return;
    }
    setState(() {
      _pressed = false;
      _lifted = true;
    });
    _navTimer?.cancel();
    _navTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() => _lifted = false);
      widget.onTap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wallet = widget.wallet;
    final typeLabel = widget.typeLabel;
    final balanceText = widget.balanceText;
    final front = widget.front;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? const Color(0xFF050505) : Colors.white;
    final fg = dark ? Colors.white : Colors.black;
    final dim = fg.withValues(alpha: 0.62);
    final hairline = fg.withValues(alpha: dark ? 0.30 : 0.16);
    final scale = _pressed ? 0.985 : (_lifted ? 1.015 : 1.0);
    final dy = _pressed ? 2.0 : (_lifted ? -6.0 : 0.0);
    return Semantics(
      button: true,
      label: wallet.name,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: _handleTap,
        child: AnimatedContainer(
          duration: SsrMotion.dur(
            context,
            const Duration(milliseconds: 150),
          ),
          curve: SsrMotion.enter,
          transform: Matrix4.translationValues(0, dy, 0)
            ..multiply(Matrix4.diagonal3Values(scale, scale, 1)),
          transformAlignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: hairline),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: _lifted
                      ? (dark ? 0.60 : 0.24)
                      : (dark ? 0.45 : 0.14),
                ),
                blurRadius: _lifted ? 22 : 14,
                offset: Offset(0, _lifted ? 2 : -4),
              ),
            ],
          ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              if (front)
                Positioned(
                  right: 0,
                  bottom: 0,
                  width: 280,
                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/illustrations/debit_wave.png',
                      fit: BoxFit.cover,
                      cacheWidth: 560,
                      color: fg.withValues(alpha: 0.45),
                      colorBlendMode: BlendMode.srcIn,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Strip atas: selalu terlihat di tumpukan.
                    SizedBox(
                      height: WalletCardStack.stripHeight - 14,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  wallet.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Fraunces',
                                    fontSize: 19,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.4,
                                    height: 1.15,
                                    color: fg,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  typeLabel.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 2.4,
                                    color: dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          _MonoLogo(name: wallet.name, dark: dark, fg: fg),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      balanceText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Fraunces',
                        fontSize: 27,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          'SSR SPACE',
                          style: TextStyle(
                            fontFamily: 'Fraunces',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                            color: dim,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'DEBIT',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 3.2,
                            color: dim,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

/// Logo dompet di lingkaran pojok kanan atas, hitam-putih ikut tema:
/// terang grayscale (logo hitam di kartu putih), gelap grayscale +
/// invert (logo putih di kartu hitam). Fallback inisial.
class _MonoLogo extends StatelessWidget {
  final String name;
  final bool dark;
  final Color fg;
  const _MonoLogo({required this.name, required this.dark, required this.fg});

  // Matriks grayscale (luminansi Rec.601).
  static const _gray = <double>[
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0.299, 0.587, 0.114, 0, 0,
    0, 0, 0, 1, 0,
  ];
  // Grayscale + invert: 255 - luminansi.
  static const _grayInvert = <double>[
    -0.299, -0.587, -0.114, 0, 255,
    -0.299, -0.587, -0.114, 0, 255,
    -0.299, -0.587, -0.114, 0, 255,
    0, 0, 0, 1, 0,
  ];

  @override
  Widget build(BuildContext context) {
    final brandId = detectBrandIcon([name]);
    final initial = name.trim().isEmpty
        ? '?'
        : name.trim()[0].toUpperCase();
    final fallback = Center(
      child: Text(
        initial,
        style: TextStyle(
          fontFamily: 'Fraunces',
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: fg.withValues(alpha: dark ? 0.30 : 0.18)),
      ),
      child: ClipOval(
        child: brandId == null
            ? fallback
            : ColorFiltered(
                colorFilter: ColorFilter.matrix(dark ? _grayInvert : _gray),
                child: Image.asset(
                  brandIconAsset(brandId),
                  width: 46,
                  height: 46,
                  fit: BoxFit.cover,
                  cacheWidth: 138,
                  errorBuilder: (_, _, _) => fallback,
                ),
              ),
      ),
    );
  }
}
