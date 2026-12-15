import 'package:flutter/material.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/theme/tokens.dart';
import 'package:ssr_space/utils/datetime.dart';
import 'package:ssr_space/utils/strings.dart';

/// Header seksi per hari di luar kartu grup (Task 7): teks footnote
/// sekunder + cacah tabular, tanpa wadah pil.
class DayHeader extends StatelessWidget {
  final String dateKey;
  final int count;
  const DayHeader({super.key, required this.dateKey, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = dateKey == 'no-date' ? tr('day_no_date') : dayLabel(dateKey);
    final sub = tr('day_count').replaceFirst('{n}', '$count');
    final style = theme.textTheme.bodySmall?.copyWith(
      color: DribTokens.secondaryOf(context),
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          GlassSpace.xs, GlassSpace.md, GlassSpace.xs, GlassSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: style),
          ),
          Text(
            sub,
            style: style?.copyWith(
              fontWeight: FontWeight.w400,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
