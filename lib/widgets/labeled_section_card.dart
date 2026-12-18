import 'package:flutter/material.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/widgets/section_card.dart';

/// Seksi berlabel gaya grup iOS: label di luar kartu (bodySmall
/// sekunder, ikon opsional 14 primer), kartu grup datar di bawahnya.
/// [margin] luar menghormati pemakai existing.
///
/// Separator antar baris TIDAK di-interleave otomatis di widget ini
/// (keputusan Task 3, inventaris 26 call site: 8 di antaranya form
/// campuran di mana hairline antar kontrol merusak). Baris yang
/// memang daftar memakai wrapper Divider eksplisit di call site
/// (Divider indent 16, thickness 0.5, warna separator per tema) —
/// dipakai screen Task 7–12.
class LabeledSectionCard extends StatelessWidget {
  final String label;
  final IconData? icon;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final BoxDecoration? decoration;

  /// Override warna ikon + label seksi (Profil monokrom). Null =
  /// perilaku lama persis untuk pemakai lain.
  final Color? iconColor;
  final Color? labelColor;

  const LabeledSectionCard({
    super.key,
    required this.label,
    this.icon,
    required this.children,
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.decoration,
    this.iconColor,
    this.labelColor,
  });

  @override
  Widget build(BuildContext context) {
    final ic = icon;
    final labelStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: labelColor);
    final header = ic == null
        ? Text(
            label,
            style: labelStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          )
        : Row(
            children: [
              DuoIcon(
                ic,
                size: 14,
                color: iconColor ?? DribTokens.primaryOf(context),
              ),
              const SizedBox(width: SsrSpace.xs),
              Expanded(
                child: Text(
                  label,
                  style: labelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: SsrSpace.sm),
          SectionCard(
            color: color,
            borderColor: borderColor,
            decoration: decoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

/// Varian kartu dari [LabeledSectionCard] (Batch 5 — Pengaturan).
/// API sama persis (label/icon/children/margin); label kini di luar
/// kartu solid [DribTokens.cardOf] berborder separator, tanpa
/// bayangan. Isi kartu tetap dibungkus override tema existing
/// (teks [DribTokens.inkOf], input sekunder) supaya kontrol terbaca
/// di kedua mode. Separator antar baris: wrapper eksplisit di call
/// site, sama seperti [LabeledSectionCard].
class GlassLabeledCard extends StatelessWidget {
  final String label;
  final IconData? icon;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final BoxDecoration? decoration;

  const GlassLabeledCard({
    super.key,
    required this.label,
    this.icon,
    required this.children,
    this.margin = EdgeInsets.zero,
    this.decoration,
  });

  @override
  Widget build(BuildContext context) {
    final ic = icon;
    final base = Theme.of(context);
    final labelColor = DribTokens.secondaryOf(context);
    final labelStyle = base.textTheme.bodySmall?.copyWith(color: labelColor);
    final header = ic == null
        ? Text(
            label,
            style: labelStyle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          )
        : Row(
            children: [
              DuoIcon(ic, size: 14, color: DribTokens.primaryOf(context)),
              const SizedBox(width: SsrSpace.xs),
              Expanded(
                child: Text(
                  label,
                  style: labelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
    return Padding(
      padding: margin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: SsrSpace.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration:
                decoration ??
                BoxDecoration(
                  color: DribTokens.cardOf(context),
                  borderRadius: BorderRadius.circular(SsrRadius.card),
                  border: Border.all(
                    color: DribTokens.borderOf(context),
                    width: 0.5,
                  ),
                ),
            child: Theme(
              data: base.copyWith(
                textTheme: base.textTheme.apply(
                  bodyColor: DribTokens.inkOf(context),
                  displayColor: DribTokens.inkOf(context),
                ),
                iconTheme: base.iconTheme.copyWith(
                  color: DribTokens.inkOf(context),
                ),
                dividerTheme: DividerThemeData(
                  color: DribTokens.borderOf(context),
                ),
                inputDecorationTheme: base.inputDecorationTheme.copyWith(
                  labelStyle: TextStyle(color: labelColor, fontSize: 13),
                  hintStyle: TextStyle(color: labelColor, fontSize: 13),
                  floatingLabelStyle: TextStyle(
                    color: labelColor,
                    fontSize: 13,
                  ),
                  prefixIconColor: DribTokens.secondaryOf(context),
                  suffixIconColor: DribTokens.secondaryOf(context),
                ),
              ),
              child: DefaultTextStyle(
                style: TextStyle(color: DribTokens.inkOf(context)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: children,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
