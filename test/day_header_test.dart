import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/day_header.dart';

Future<void> _pump(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('DayHeader net negatif bertanda minus', (tester) async {
    await _pump(
      tester,
      const DayHeader(dateKey: '2026-12-16', count: 3, net: -300000),
    );
    expect(find.textContaining('300.000'), findsOneWidget);
    expect(find.textContaining('\u2212'), findsOneWidget);
  });

  testWidgets('DayHeader net positif bertanda plus', (tester) async {
    await _pump(
      tester,
      const DayHeader(dateKey: '2026-12-16', count: 3, net: 4652000),
    );
    expect(find.textContaining('4.652.000'), findsOneWidget);
    expect(find.textContaining('+'), findsWidgets);
  });

  testWidgets('DayHeader net tersamar saat mask menyala', (tester) async {
    maskAmounts.value = true;
    addTearDown(() => maskAmounts.value = false);
    await _pump(
      tester,
      const DayHeader(dateKey: '2026-12-16', count: 3, net: -300000),
    );
    expect(find.textContaining('300.000'), findsNothing);
  });

  testWidgets('DayHeader net nol tanpa tanda dan tanpa cacah', (tester) async {
    await _pump(
      tester,
      const DayHeader(dateKey: '2026-12-16', count: 3, net: 0),
    );
    final countText = tr('day_count').replaceFirst('{n}', '3');
    expect(find.text(countText), findsNothing);
    expect(find.textContaining('\u2212'), findsNothing);
  });

  testWidgets('DayHeader tanpa net tetap tampilkan cacah', (tester) async {
    await _pump(tester, const DayHeader(dateKey: '2026-12-16', count: 3));
    final countText = tr('day_count').replaceFirst('{n}', '3');
    expect(find.text(countText), findsOneWidget);
  });
}
