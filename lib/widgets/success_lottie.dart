import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/widgets/ssr_motion_widgets.dart';

/// Kilatan sukses NON-BLOKIR (P1-4): centang stroke-draw 240ms +
/// haptic medium, overlay hilang sendiri. Fungsi kembali seketika —
/// alur simpan/pop/reload TIDAK menunggu animasi (dulu Lottie
/// partikel di-await 950ms memblokir). Nama file dipertahankan agar
/// import pemanggil tidak berubah; Lottie tidak dipakai lagi.
void showSuccessFlash(BuildContext context) {
  SsrHaptics.medium();
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => const IgnorePointer(child: Center(child: _FlashCard())),
  );
  overlay.insert(entry);
  // Gambar centang 240ms + tahan sebentar, lalu cabut. Timer lepas
  // dari alur pemanggil; reduce-motion = tampil singkat tanpa gerak.
  final hold = SsrMotion.reduced(context)
      ? const Duration(milliseconds: 450)
      : const Duration(milliseconds: 620);
  Timer(hold, () {
    if (entry.mounted) entry.remove();
  });
}

class _FlashCard extends StatelessWidget {
  const _FlashCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 104,
      height: 104,
      padding: const EdgeInsets.all(SsrSpace.lg),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(SsrRadius.card),
        border: Border.all(color: scheme.outline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SsrSuccessCheck(color: scheme.primary),
    );
  }
}
