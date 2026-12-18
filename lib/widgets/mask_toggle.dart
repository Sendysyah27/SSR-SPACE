import 'package:flutter/material.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/utils/mask.dart';

/// Tombol mata header Beranda: ikon clay hasil generate image AI
/// (tile putih kontras monokrom, terbaca dark + light). Keadaan
/// tersembunyi = ikon redup + garis coret. Perilaku/tooltip sama.
class MaskToggle extends StatelessWidget {
  const MaskToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ValueListenableBuilder<bool>(
      valueListenable: maskAmounts,
      builder: (context, masked, _) => IconButton(
        tooltip: masked ? tr('mt_show') : tr('o_mask'),
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        padding: EdgeInsets.zero,
        icon: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: dark ? const Color(0xFF38383A) : const Color(0xFFD9D9DE),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: masked ? 0.4 : 1,
                  child: Image.asset(
                    'assets/illustrations/clay_eye.png',
                    fit: BoxFit.cover,
                    cacheWidth: 108,
                  ),
                ),
                if (masked)
                  Center(
                    child: Transform.rotate(
                      angle: -0.7,
                      child: Container(
                        width: 30,
                        height: 3,
                        decoration: BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        onPressed: () => setMaskAmounts(!masked),
      ),
    );
  }
}
