import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/widgets/wallet_card_stack.dart';

// Batch +346 (Gas Sendy 18 Des 2026 dari 5 screenshot +345):
// Reports robot/transfer clay + donut/bar/export hitam-putih, Saving
// goals jar clay + aksen hitam-putih, Wallets animasi klik angkat,
// Quick Actions 5 ikon clay + label tak terpotong, bottom nav clay,
// perf scroll (builder seksi, memo hitung, cacheWidth, boundary).
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('13 aset clay +346 ada semua', () {
    for (final name in [
      'clay_mang_robot',
      'clay_transfer',
      'clay_saving_jar',
      'clay_quick_add',
      'clay_quick_scan',
      'clay_quick_ocr',
      'clay_quick_voice',
      'clay_quick_chat',
      'clay_nav_home',
      'clay_nav_tx',
      'clay_nav_add',
      'clay_nav_budget',
      'clay_nav_reports',
    ]) {
      expect(
        File('assets/illustrations/$name.png').existsSync(),
        isTrue,
        reason: '$name.png hilang',
      );
    }
  });

  test('nav + quick clay terpasang, nol warna aksi lama', () {
    final src = read('lib/screens/shell/main_shell.dart');
    for (final asset in [
      'clay_nav_home',
      'clay_nav_tx',
      'clay_nav_add',
      'clay_nav_budget',
      'clay_nav_reports',
      'clay_quick_add',
      'clay_quick_scan',
      'clay_quick_ocr',
      'clay_quick_voice',
      'clay_quick_chat',
    ]) {
      expect(src.contains(asset), isTrue, reason: '$asset belum terpasang');
    }
    for (final banned in [
      '0xFF0E4B44',
      '0xFF22B07D',
      '0xFFC07A1A',
      '0xFFFF9F43',
      '0xFF00A19A',
      'Ind.primaryD',
      'Ind.primaryL',
    ]) {
      expect(src.contains(banned), isFalse, reason: '$banned masih di shell');
    }
    // Label quick memakai kolom Expanded (tak terpotong tepi kiri).
    expect(src.contains('Expanded(child: _staggerItem'), isTrue);
    expect(src.contains('cacheWidth: 126'), isTrue);
    expect(src.contains('cacheWidth: 78'), isTrue);
    expect(src.contains('cacheWidth: 144'), isTrue);
  });

  test('reports clay + hitam-putih, tile lavender/emoji dibuang', () {
    final src = read('lib/screens/laporan/reports_screen.dart');
    expect(src.contains('clay_mang_robot.png'), isTrue);
    expect(src.contains('clay_transfer.png'), isTrue);
    expect(src.contains('clay_nav_reports.png'), isTrue);
    for (final banned in [
      'purpleBg',
      'DribTokens.purple',
      '0xFFE3EEFD',
      'catPastelFor',
      'DribTokens.success',
      'gen_laporan.png',
    ]) {
      expect(src.contains(banned), isFalse, reason: '$banned masih di reports');
    }
    final strings = read('lib/utils/strings.dart');
    expect(strings.contains('🤖 Insight Mang AI'), isFalse);
    expect(strings.contains('🤖 Mang AI Insight'), isFalse);
  });

  test('saving goals jar clay + tema monokrom lokal', () {
    final src = read('lib/screens/lainnya/goals_screen.dart');
    expect(src.contains('clay_saving_jar.png'), isTrue);
    expect(src.contains('gen_target.png'), isFalse);
    expect(src.contains('_monoTheme'), isTrue);
    expect(src.contains('AppColors.gold'), isFalse);
    final budget = read('lib/screens/budget/budgets_screen.dart');
    expect(budget.contains('clay_saving_jar.png'), isTrue);
    expect(budget.contains('gen_target.png'), isFalse);
  });

  test('perf guard: builder seksi, memo, cacheWidth, boundary', () {
    final beranda = read('lib/screens/beranda/beranda_screen.dart');
    expect(beranda.contains('ListView.builder'), isTrue);
    final budget = read('lib/screens/budget/budgets_screen.dart');
    expect(budget.contains('ListView.builder'), isTrue);
    final reports = read('lib/screens/laporan/reports_screen.dart');
    expect(reports.contains('_flowMemo'), isTrue);
    expect(reports.contains('RepaintBoundary'), isTrue);
    final slivers = read('lib/widgets/tx_day_slivers.dart');
    expect(slivers.contains('_bucketMemo'), isTrue);
    expect(read('lib/widgets/state_views.dart').contains('cacheWidth: 450'),
        isTrue);
    expect(read('lib/widgets/brand_icon.dart').contains('cacheWidth'), isTrue);
    expect(
        read('lib/widgets/wallet_card_stack.dart')
            .contains('RepaintBoundary'),
        isTrue);
  });

  testWidgets('wallet: ketuk strip angkat dulu, navigasi <=180ms',
      (tester) async {
    Wallet? tapped;
    final items = [
      Wallet(id: '1', orgId: 'o', name: 'BCA', type: 'bank'),
      Wallet(id: '2', orgId: 'o', name: 'DANA', type: 'ewallet'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalletCardStack(
            items: items,
            typeLabelOf: (t) => t,
            balanceTextOf: (id) => 'Rp ${id}00.000',
            onTap: (w) => tapped = w,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('BCA'));
    await tester.pump();
    // Animasi angkat berjalan, navigasi belum (delay terukur 150ms).
    expect(tapped, isNull);
    await tester.pump(const Duration(milliseconds: 180));
    expect(tapped?.id, '1');
  });

  testWidgets('wallet: scroll daftar tak terhalang animasi kartu',
      (tester) async {
    final items = [
      for (var i = 0; i < 8; i++)
        Wallet(id: '$i', orgId: 'o', name: 'Dompet $i', type: 'bank'),
    ];
    final controller = ScrollController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: controller,
            children: [
              WalletCardStack(
                items: items,
                typeLabelOf: (t) => t,
                balanceTextOf: (id) => 'Rp $id',
                onTap: (_) {},
              ),
              const SizedBox(height: 400),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    expect(controller.offset, greaterThan(0));
  });
}
