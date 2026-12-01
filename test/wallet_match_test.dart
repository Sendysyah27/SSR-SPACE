import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/wallet_match.dart';

/// Helper wallet_match murni (tanpa flutter): persis → contains → alias,
/// alias myBCA→bca dihapus, alias blu = ['blu'] saja.
void main() {
  const wallets = [
    (id: 'w-bca', name: 'BCA'),
    (id: 'w-blu', name: 'Blu'),
    (id: 'w-mybca', name: 'myBCA'),
    (id: 'w-blue', name: 'Blue Bca'),
    (id: 'w-mandiri', name: 'Livin Mandiri'),
  ];

  test('nama persis menang atas contains', () {
    expect(matchWalletName('BCA', wallets), 'w-bca');
    expect(matchWalletName('Blu', wallets), 'w-blu');
    expect(matchWalletName('myBCA', wallets), 'w-mybca');
    // Case-insensitive.
    expect(matchWalletName('bca', wallets), 'w-bca');
    expect(matchWalletName('BLU', wallets), 'w-blu');
  });

  test('contains bila tak ada nama persis', () {
    const only = [
      (id: 'w-blue', name: 'Blue Bca'),
    ];
    expect(matchWalletName('BCA', only), 'w-blue');
    expect(matchWalletName('Blu', only), 'w-blue');
  });

  test('myBCA tidak menumpang dompet BCA (alias bca dihapus)', () {
    const only = [
      (id: 'w-blue', name: 'Blue Bca'),
    ];
    expect(matchWalletName('myBCA', only), isNull);
    const bcaOnly = [
      (id: 'w-bca', name: 'BCA'),
    ];
    expect(matchWalletName('myBCA', bcaOnly), isNull);
  });

  test('alias: Livin Mandiri -> dompet Mandiri, GoPay -> Gojek', () {
    const only = [
      (id: 'w-m', name: 'Mandiri'),
      (id: 'w-g', name: 'Gojek'),
    ];
    expect(matchWalletName('Livin Mandiri', only), 'w-m');
    expect(matchWalletName('GoPay', only), 'w-g');
  });

  test('alias blu hanya blu, bukan bca digital', () {
    const only = [
      (id: 'w-bd', name: 'BCA Digital'),
    ];
    // 'bca digital' mengandung 'blu'? Tidak. 'blu' sebagai alias pun
    // tidak cocok ke 'BCA Digital' — Blu tidak boleh menumpang dompet
    // bernama BCA Digital.
    expect(matchWalletName('Blu', only), isNull);
  });

  test('tidak cocok -> null; label kosong -> null', () {
    expect(matchWalletName('DANA', wallets), isNull);
    expect(matchWalletName('', wallets), isNull);
    expect(matchWalletName('BCA', []), isNull);
  });

  test('konflik: satu dompet diklaim BCA dan Blu', () {
    const only = [
      (id: 'w-blue', name: 'Blue Bca'),
    ];
    const labels = ['myBCA', 'BCA', 'Livin Mandiri', 'Blu'];
    expect(walletClaimConflict('BCA', only, labels), true);
    expect(walletClaimConflict('Blu', only, labels), true);
    // myBCA tidak cocok ke dompet itu sama sekali -> bukan konflik.
    expect(walletClaimConflict('myBCA', only, labels), false);
  });

  test('tidak konflik bila tiap label punya dompet sendiri', () {
    const labels = ['myBCA', 'BCA', 'Livin Mandiri', 'Blu'];
    expect(walletClaimConflict('BCA', wallets, labels), false);
    expect(walletClaimConflict('Blu', wallets, labels), false);
    expect(walletClaimConflict('myBCA', wallets, labels), false);
  });

  test('tidak konflik bila label tak cocok dompet mana pun', () {
    const labels = ['myBCA', 'BCA', 'Livin Mandiri', 'Blu'];
    expect(walletClaimConflict('DANA', wallets, labels), false);
  });

  test('tabel alias: myBCA tanpa alias bca, blu tanpa bca digital', () {
    expect(walletAliases['mybca'], isNull);
    expect(walletAliases['blu'], ['blu']);
    expect(walletAliases['livin mandiri'], ['mandiri']);
  });
}
