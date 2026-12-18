import "dart:math" as math;

import "package:flutter/material.dart";
import "package:ssr_space/theme/app_icons.dart";
import "package:ssr_space/utils/strings.dart";

/// Keadaan visual pindai NFC: mengikuti sesi baca yang sudah ada di
/// NfcCardsScreen, tanpa menyentuh logika NFC.
enum NfcScanState { idle, waiting, success, failed }

/// Hero kartu e-money FULL DATAR sepasang tema (+348).
///
/// Terang = kartu putih, gelap = kartu hitam; kucing berkacamata sama
/// dengan Beranda/ikon app. Aset hasil generate yang sudah dibersihkan
/// dari teks contoh (nomor/nama/tanggal palsu dihapus dari gambar);
/// saldo + nomor kartu asli dirender dinamis di atasnya.
///
/// Menunggu kartu: ring bentuk kartu berdenyut keluar, kartu melayang
/// halus, garis scan menyapu vertikal di atas kartu. Sukses: denyut
/// berhenti, ring solid + lencana centang. Gagal/timeout: berhenti +
/// lencana silang rust. Reduce-motion: diam total, tanpa loop. Satu
/// [AnimationController], tanpa BackdropFilter.
class NfcScanHero extends StatefulWidget {
  final NfcScanState state;

  /// Saldo asli hasil cek terakhir (sudah terformat), null bila belum
  /// pernah ada kartu terbaca.
  final String? balanceText;

  /// Label kartu asli, mis. "•••• 1234 · Mandiri". Null bila belum ada.
  final String? cardLabel;

  const NfcScanHero({
    super.key,
    required this.state,
    this.balanceText,
    this.cardLabel,
  });

  @override
  State<NfcScanHero> createState() => NfcScanHeroState();
}

class NfcScanHeroState extends State<NfcScanHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _reduced = false;

  bool get animating => controller.isAnimating;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(NfcScanHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _sync();
  }

  void _sync() {
    if (widget.state == NfcScanState.waiting && !_reduced) {
      if (!controller.isAnimating) controller.repeat();
    } else {
      controller.stop();
      controller.value = 0;
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final waiting = widget.state == NfcScanState.waiting;
    final success = widget.state == NfcScanState.success;
    final failed = widget.state == NfcScanState.failed;
    // Teks di atas kartu: hitam di kartu putih, putih di kartu hitam.
    final ink = dark ? Colors.white : Colors.black;
    return LayoutBuilder(
      key: const ValueKey("nfc-scan-hero"),
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cardH = w / 1.55;
        return SizedBox(
          height: cardH + 28,
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final t = controller.value;
              final floatY = (waiting && !_reduced)
                  ? math.sin(t * math.pi * 2) * -3
                  : 0.0;
              final sweep = t < 0.5 ? t * 2 : 2 - 2 * t;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (waiting && !_reduced)
                    for (var i = 0; i < 3; i++)
                      _ring(scheme, t, i, w, cardH),
                  if (success || failed)
                    Container(
                      key: const ValueKey("nfc-scan-ring-solid"),
                      width: w + 14,
                      height: cardH + 14,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: success ? scheme.primary : scheme.error,
                          width: 2.5,
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(0, floatY),
                    child: Container(
                      width: w,
                      height: cardH,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: ink.withValues(alpha: dark ? 0.35 : 0.18),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              dark
                                  ? "assets/illustrations/emoney_card_flat_dark.png"
                                  : "assets/illustrations/emoney_card_flat_light.png",
                              fit: BoxFit.cover,
                              cacheWidth: 1024,
                            ),
                            Positioned(
                              left: w * 0.075,
                              right: w * 0.075,
                              top: cardH * 0.50,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tr("nfc_balance").toUpperCase(),
                                    style: TextStyle(
                                      color: ink.withValues(alpha: 0.55),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.balanceText ?? "—",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ink,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.cardLabel ?? "•••• ••••",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: ink.withValues(alpha: 0.7),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (waiting && !_reduced)
                              Positioned(
                                left: w * 0.04,
                                right: w * 0.04,
                                top: cardH * (0.08 + sweep * 0.84),
                                child: Container(
                                  key: const ValueKey("nfc-scan-line"),
                                  height: 2,
                                  decoration: BoxDecoration(
                                    color: ink.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (success || failed)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        key: const ValueKey("nfc-scan-badge"),
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: success ? scheme.primary : scheme.error,
                        ),
                        child: DuoIcon(
                          success ? AppIcons.check : AppIcons.close,
                          size: 20,
                          color: success ? scheme.onPrimary : Colors.white,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _ring(ColorScheme scheme, double t, int i, double w, double cardH) {
    final phase = (t + i / 3) % 1.0;
    final grow = phase * 26;
    return Container(
      key: ValueKey("nfc-scan-ring-$i"),
      width: w + grow,
      height: cardH + grow,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18 + grow / 2),
        border: Border.all(
          color: scheme.primary.withValues(alpha: (1 - phase) * 0.38),
          width: 2,
        ),
      ),
    );
  }
}
