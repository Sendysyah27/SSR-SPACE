import 'package:flutter/material.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';

/// Bar progres budget gaya referensi TAHAP 3 (baru, belum dipakai layar).
///
/// Track abu muda + fill biru (navy bila >= 100%) + label persen kanan.
class BudgetProgressBar extends StatelessWidget {
  /// 0.0–1.0+ (boleh > 1 bila jebol).
  final double progress;

  /// Label persen tampil ("75%").
  final String label;

  /// Warna isi opsional (mis. warna status budget). Null = biru utama,
  /// atau navy bila jebol.
  final Color? color;

  const BudgetProgressBar({
    super.key,
    required this.progress,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: clamped,
              minHeight: 8,
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF2C2C2C)
                  : const Color(0xFFECECEC),
              valueColor: AlwaysStoppedAnimation<Color>(
                color ?? DribTokens.primaryOf(context),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: DribTokens.inkOf(context).withValues(alpha: 0.7),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
