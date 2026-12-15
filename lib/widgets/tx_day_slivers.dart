import 'package:flutter/material.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/services/tx_day_group.dart';
import 'package:ssr_space/widgets/day_header.dart';
import 'package:ssr_space/widgets/section_card.dart';

/// Satu grup sliver per hari (Task 7): [DayHeader] di luar kartu,
/// baris-baris hari itu dalam satu kartu grup datar
/// ([sectionCardDecoration]) dengan separator inset 16 antar baris
/// (wrapper Divider eksplisit per mekanisme Task 3, tanpa separator
/// setelah baris terakhir). Virtualisasi tetap lazy per hari.
Widget txDaySliverList({
  required BuildContext context,
  required List<SaasTransaction> items,
  required Widget Function(SaasTransaction tx) buildRow,
}) {
  final buckets = groupDayBuckets(items);
  return SliverMainAxisGroup(
    slivers: [
      for (final b in buckets) ...[
        SliverToBoxAdapter(
          child: DayHeader(dateKey: b.key, count: b.items.length),
        ),
        DecoratedSliver(
          decoration: sectionCardDecoration(context),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final row = buildRow(b.items[i]);
                if (i == 0) return row;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    row,
                  ],
                );
              },
              childCount: b.items.length,
            ),
          ),
        ),
      ],
    ],
  );
}
