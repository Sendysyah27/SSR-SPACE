import "dart:math" as math;

import "package:flutter/material.dart";
import "package:ssr_space/theme/app_icons.dart";

/// Keadaan visual pindai NFC (+347): mengikuti sesi baca yang sudah
/// ada di NfcCardsScreen, tanpa menyentuh logika NFC.
enum NfcScanState { idle, waiting, success, failed }

/// Hero kartu e-money clay hitam-putih + animasi scan.
///
/// Menunggu kartu: ring berdenyut keluar dari kartu, kartu melayang
/// halus, garis scan menyapu vertikal. Sukses: denyut berhenti, ring
/// solid + lencana centang. Gagal/timeout: berhenti + lencana silang
/// rust. Reduce-motion: diam total, tanpa loop. Satu
/// [AnimationController], tanpa BackdropFilter.
class NfcScanHero extends StatefulWidget {
  final NfcScanState state;

  const NfcScanHero({super.key, required this.state});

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
    final scheme = Theme.of(context).colorScheme;
    final waiting = widget.state == NfcScanState.waiting;
    final success = widget.state == NfcScanState.success;
    final failed = widget.state == NfcScanState.failed;
    return SizedBox(
      key: const ValueKey("nfc-scan-hero"),
      height: 208,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.value;
          final floatY = (waiting && !_reduced)
              ? math.sin(t * math.pi * 2) * -6
              : 0.0;
          final sweep = t < 0.5 ? t * 2 : 2 - 2 * t;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (waiting && !_reduced)
                for (var i = 0; i < 3; i++) _ring(scheme, t, i),
              if (success || failed)
                Container(
                  key: const ValueKey("nfc-scan-ring-solid"),
                  width: 196,
                  height: 196,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: success ? scheme.primary : scheme.error,
                      width: 2.5,
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(0, floatY),
                child: Image.asset(
                  "assets/illustrations/clay_emoney_card.png",
                  width: 232,
                  fit: BoxFit.contain,
                  cacheWidth: 384,
                ),
              ),
              if (waiting && !_reduced)
                Positioned(
                  top: 34 + sweep * 138,
                  child: Container(
                    key: const ValueKey("nfc-scan-line"),
                    width: 196,
                    height: 2,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              if (success || failed)
                Align(
                  alignment: const Alignment(0.52, 0.78),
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
  }

  Widget _ring(ColorScheme scheme, double t, int i) {
    final phase = (t + i / 3) % 1.0;
    final size = 128 + phase * 104;
    return Container(
      key: ValueKey("nfc-scan-ring-$i"),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: scheme.primary.withValues(alpha: (1 - phase) * 0.38),
          width: 2,
        ),
      ),
    );
  }
}
