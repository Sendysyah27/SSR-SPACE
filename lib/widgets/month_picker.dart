import 'package:flutter/material.dart';
import 'package:ssr_space/services/month.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/utils/strings.dart';

class MonthPicker extends StatelessWidget {
  final String month;
  final ValueChanged<String> onChanged;
  const MonthPicker({super.key, required this.month, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final isCurrent = month == currentMonth();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: tr('mp_prev'),
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          icon: const DuoIcon(AppIcons.monthPrev),
          onPressed: () => onChanged(prevMonth(month)),
        ),
        Text(monthLabel(month), style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: tr('mp_next'),
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          icon: const DuoIcon(AppIcons.monthNext),
          onPressed: isCurrent ? null : () => onChanged(nextMonth(month)),
        ),
      ],
    );
  }
}
