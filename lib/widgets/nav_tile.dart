import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/widgets/status_chip.dart';

/// Baris menu gaya grup iOS: tile ikon primer alpha + judul 16/w400
/// + subjudul 13/w400 sekunder + chevron 14 sekunder. Chip status
/// existing tetap di trailing sebelum chevron.
class NavTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final StatusChip? chip;
  final VoidCallback? onTap;

  const NavTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.chip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = chip;
    final s = subtitle;
    // Material transparan: ListTile melukis ink splash di Material
    // terdekat — tanpa ini, DribCard (DecoratedBox berwarna) di atasnya
    // menyembunyikan splash + assertion debug Flutter gagal di test.
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _NavIconTile(icon),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: DribTokens.inkOf(context),
          ),
        ),
        subtitle: s != null
            ? Text(
                s,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: DribTokens.secondaryOf(context),
                ),
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (c != null) ...[c, const SizedBox(width: SsrSpace.sm)],
            DuoIcon(
              AppIcons.chevron,
              size: 14,
              color: DribTokens.secondaryOf(context),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

/// Tile ikon 32x32 radius 8: latar primer alpha per tema (terang
/// 0.12 dari `primaryL`, gelap 0.18 dari `primaryD`), glyph 18
/// `primaryOf`. Dipakai hub Profil + sheet mode input via [NavTile].
class _NavIconTile extends StatelessWidget {
  final IconData icon;
  const _NavIconTile(this.icon);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = (dark ? Ind.primaryD : Ind.primaryL).withValues(
      alpha: dark ? 0.18 : 0.12,
    );
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SsrRadius.chip),
      ),
      child: DuoIcon(icon, color: DribTokens.primaryOf(context), size: 18),
    );
  }
}

/// Tombol kembali 44 chevron kiri Material berwarna `primaryOf`.
/// Tanpa [onPressed]: aksi default `Navigator.maybePop` (pop halaman
/// push, no-op di akar). [tooltip] diteruskan apa adanya (null =
/// tanpa tooltip).
class SsrBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? tooltip;

  const SsrBackButton({super.key, this.onPressed, this.tooltip});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.chevron_left, color: DribTokens.primaryOf(context)),
      iconSize: 24,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      tooltip: tooltip,
      onPressed: onPressed ?? () => Navigator.of(context).maybePop(),
    );
  }
}
