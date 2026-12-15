import 'package:flutter/material.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/widgets/section_card.dart';

/// Kartu grup datar gaya iOS: dekorasi sama dengan [SectionCard]
/// ([sectionCardDecoration]) lewat warna [DribTokens.cardOf].
/// Padding default existing dipertahankan.
class DribCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final BoxDecoration? decoration;

  const DribCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.decoration,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: margin,
      padding: padding,
      decoration:
          decoration ??
          sectionCardDecoration(context, color: DribTokens.cardOf(context)),
      child: child,
    );
    final tap = onTap;
    if (tap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(DribTokens.cardRadius),
        onTap: tap,
        child: card,
      ),
    );
  }
}
