import 'package:flutter/material.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/theme/tokens.dart';
import 'package:ssr_space/utils/datetime.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/strings.dart';

/// Header seksi per hari di luar kartu grup (Task 7): teks footnote
/// sekunder + cacah tabular, tanpa wadah pil. Bila [net] terisi, teks
/// kanan menjadi net harian bertanda (varian poster Beranda).
class DayHeader extends StatelessWidget {
  final String dateKey;
  final int count;
  final double? net;
  const DayHeader({
    super.key,
    required this.dateKey,
    required this.count,
    this.net,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final secondary = DribTokens.secondaryOf(context);
    final title = dateKey == 'no-date' ? tr('day_no_date') : dayLabel(dateKey);
    final String sub;
    final Color subColor;
    if (net == null) {
      sub = tr('day_count').replaceFirst('{n}', '$count');
      subColor = secondary;
    } else if (net! > 0) {
      sub = '+${amt(net!)}';
      subColor = scheme.primary;
    } else if (net! < 0) {
      sub = '\u2212${amt(-net!)}';
      subColor = scheme.error;
    } else {
      sub = amt(0);
      subColor = secondary;
    }
    final style = theme.textTheme.bodySmall?.copyWith(
      color: secondary,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GlassSpace.xs,
        GlassSpace.md,
        GlassSpace.xs,
        GlassSpace.sm,
      ),
      child: Row(
        children: [
          Expanded(child: Text(title, style: style)),
          Text(
            sub,
            style: style?.copyWith(
              color: subColor,
              fontWeight: FontWeight.w400,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
