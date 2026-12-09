import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/notif_parse.dart';

void main() {
  test('parse nominal Rp pertama', () {
    expect(parseNotifAmount('Transaksi sebesar Rp459.999 berhasil'), 459999);
    expect(parseNotifAmount('Dana masuk Rp2.800.000 dari Budi'), 2800000);
    expect(parseNotifAmount('Bayar Rp10.800,00 via QRIS'), 10800);
    expect(parseNotifAmount('Halo apa kabar'), null);
  });

  test('parse nominal format IDR (gaya barat koma ribuan)', () {
    expect(
      parseNotifAmount('Pengeluaran sebesar IDR 88,655.00 di kategori'),
      88655,
    );
    expect(
      parseNotifAmount('Pengeluaran sebesar IDR88,655.00 di kat...'),
      88655,
    );
    expect(parseNotifAmount('IDR 1,234,567 transfer masuk'), 1234567);
    expect(parseNotifAmount('IDR 88,655 pengeluaran'), 88655);
  });

  test('parse nominal abaikan titik/koma akhir kalimat', () {
    expect(
      parseNotifAmount('Berhasil Sebesar Rp. 17.000. Ref T99920260926'),
      17000,
    );
    expect(parseNotifAmount('Saldo Rp10.000, terima kasih.'), 10000);
    expect(parseNotifAmount('Diskon Rp15 ribu'), 15);
  });

  test('classify in vs out vs ambiguous', () {
    expect(classifyNotif('Dana masuk Rp100 ke DANA'), 'in');
    expect(classifyNotif('Pembayaran berhasil Rp50 di merchant'), 'out');
    expect(classifyNotif('Info promo akhir bulan'), null);
    expect(classifyNotif('Dana masuk lalu berhasil ditransfer'), null);
  });

  test('classify frasa asli bank: top up, pengeluaran, menerima', () {
    expect(classifyNotif('Berhasil top up saldo Rp88.655 d...'), 'in');
    expect(classifyNotif('Pengeluaran sebesar IDR 88,655.00 di kat...'), 'out');
    expect(
      classifyNotif('Pengeluaran sebesar Rp88.655,00 di kategori Belanja'),
      'out',
    );
    expect(classifyNotif('Anda menerima transfer Rp100.000'), 'in');
    expect(classifyNotif('Transfer Rp50.000 berhasil'), 'out');
    expect(classifyNotif('Pembayaran sebesar Rp10.000 berhasil'), 'out');
  });

  test('classify + amount teks asli SeaBank realtime transfer (out)', () {
    const t = 'Kamu baru melakukan transfer real-time senilai '
        'Rp17.000 pada 26 Sep 2026 14:31. Jika kamu tidak melakukan ini, '
        'segera hubungi 1500130.';
    expect(parseNotifAmount(t), 17000);
    expect(classifyNotif(t), 'out');
    expect(classifyNotif('Realtime Transfer'), isNull);
  });

  test('classify format ISAKU cash in', () {
    expect(
      classifyNotif(
        'Transaksi Cash In Transaksi Isi Ulang Di PT INDOMARCO PRISMATAMA '
        'tgl 26-09-2026 01:32 Berhasil Sebesar Rp. 17.000. Ref T999',
      ),
      'in',
    );
  });

  test('classify QRIS statis diterima ISAKU: diterima kalahkan pembayaran', () {
    expect(
      classifyNotif(
        'Pembayaran QRIS statis diterima Rp 100.000 di SENDY SYAH RAMADHAN',
      ),
      'in',
    );
    expect(parseNotifAmount('Rp 100.000 di SENDY SYAH RAMADHAN'), 100000);
  });

  test('diterima tak kalahkan sinyal keluar eksplisit', () {
    expect(
      classifyNotif('Dana masuk lalu berhasil ditransfer'),
      isNull,
    );
    expect(
      classifyNotif('Pembayaran berhasil diterima Rp50 di merchant'),
      isNull,
    );
  });

  test('pencairan dana GoPay tercatat masuk (bukan pending)', () {
    expect(
      classifyNotif(
        'Pencairan dana berhasil Proses pencairan dana sebesar Rp100.000',
      ),
      'in',
    );
    expect(parseNotifAmount('sebesar Rp100.000'), 100000);
  });

  test('predikat pending hanya QRIS-merchant GoPay arah masuk', () {
    bool hold(String t, String c, String? ty) => isMerchantQrisPending(
      appLabel: 'GoPay',
      title: t,
      content: c,
      type: ty,
    );
    expect(hold('Pembayaran QRIS statis diterima', 'Rp100.000', 'in'), true);
    expect(hold('Dana masuk', 'Top up Rp50.000 berhasil', 'in'), false);
    expect(hold('QRIS keluar', 'Pembayaran Rp20.000 berhasil', 'out'), false);
    expect(
      isMerchantQrisPending(
        appLabel: 'DANA',
        title: 'QRIS diterima',
        content: 'Rp10.000',
        type: 'in',
      ),
      false,
    );
    expect(hold('QRIS diterima', 'Rp10.000', null), false);
    expect(
      hold('Pencairan dana QRIS berhasil', 'Sebesar Rp100.000', 'in'),
      false,
    );
  });

  test('penawaran promo ditahan, transaksi nyata tidak', () {
    bool promo(String t) => isPromoNotif(title: t, content: '');
    expect(promo('Bonus penawaran senilai Rp20.000 telah diterima'), true);
    expect(promo('Kamu menerima bonus penawaran Rp20.000'), true);
    expect(promo('Dana masuk bonus penawaran Rp20.000'), true);
    expect(promo('Klaim voucher Rp10.000 sekarang'), true);
    expect(promo('Promo spesial'), true);
    expect(promo('Cashback Rp1.000 masuk ke saldo'), false);
    expect(promo('Refund sebesar Rp25.000 diterima'), false);
    expect(promo('Bonus gaji sebesar Rp500.000 telah diterima'), false);
    expect(
      promo('Kamu baru melakukan transfer real-time senilai Rp17.000'),
      false,
    );
    expect(promo('Dana masuk Rp100 ke DANA'), false);
    expect(promo('Berhasil top up saldo Rp88.655'), false);
  });

  test('nominal di bawah Rp100 terlalu kecil untuk auto-insert', () {
    expect(kMinAutoAmount, 100);
    expect(amountTooSmall(1), true);
    expect(amountTooSmall(99), true);
    expect(amountTooSmall(100), false);
    expect(amountTooSmall(100000), false);
    expect(amountTooSmall(null), false);
  });

  test('hash stable same day, differs across day', () {
    final d1 = DateTime(2026, 9, 24, 10, 0);
    final d2 = DateTime(2026, 9, 25, 10, 0);
    expect(
      notifHash('a', 'b', 'c', at: d1),
      notifHash('a', 'b', 'c', at: DateTime(2026, 9, 24, 23, 59)),
    );
    expect(
      notifHash('a', 'b', 'c', at: d1) == notifHash('a', 'b', 'c', at: d2),
      false,
    );
  });

  test('match watched app by exact package prefix', () {
    expect(matchWatchedApp('com.bca.mybca.omni.android'), 'myBCA');
    expect(matchWatchedApp('com.gojek.app'), 'GoPay');
    expect(matchWatchedApp('com.isaku.app'), 'ISAKU');
    // App SeaBank di Play Store memakai namespace lama BKE.
    expect(matchWatchedApp('id.co.bankbkemobile.digitalbank'), 'SeaBank');
    expect(matchWatchedApp('id.co.bankbke'), 'SeaBank');
    // MyHana (KEB Hana) pakai co.id.myhana.app.
    expect(matchWatchedApp('co.id.myhana.app'), 'KEB Hana');
    expect(matchWatchedApp('id.co.kebhana'), 'KEB Hana');
    expect(matchWatchedApp('id.dana.debug'), 'DANA');
    // Audit 2026-09-26 lawan package resmi (device + Play Store).
    expect(matchWatchedApp('com.shopeepay.id'), 'ShopeePay');
    expect(matchWatchedApp('ovo.id'), 'OVO');
    expect(matchWatchedApp('com.gojek.gopay'), 'GoPay');
    expect(matchWatchedApp('com.bca'), 'BCA');
    expect(matchWatchedApp('src.com.bni'), 'BNI');
    expect(matchWatchedApp('com.jago.digitalBanking'), 'Jago');
    expect(matchWatchedApp('com.bcadigital.blu'), 'Blu');
    expect(matchWatchedApp('id.co.cimbniaga.mobile.android'), 'CIMB');
    expect(matchWatchedApp('com.btpn.dc'), 'Jenius');
    expect(matchWatchedApp('com.bankmandiri.mandirionline'), 'Livin Mandiri');
    expect(matchWatchedApp('id.co.btn.mobilebanking.android'), 'BTN');
    expect(matchWatchedApp('id.co.bri.brimo'), 'BRI');
    expect(matchWatchedApp('com.game.asing'), null);
    expect(matchWatchedApp('com.example.danagame'), null);
    expect(matchWatchedApp('com.bluetooth.something'), null);
    expect(matchWatchedApp('org.blurnotbank'), null);
    expect(matchWatchedApp(''), null);
  });

  test('Blu vs BCA: com.bca.digital Blu, com.bca BCA (exact-only)', () {
    // RC-1 audit Blu vs BCA: prefix com.bca menelan com.bca.digital.
    expect(matchWatchedApp('com.bca.digital'), 'Blu');
    expect(matchWatchedApp('com.bca'), 'BCA');
    expect(matchWatchedApp('com.bca.mybca'), 'myBCA');
    expect(matchWatchedApp('com.bca.mybca.omni.android'), 'myBCA');
    expect(matchWatchedApp('com.bcadigital.blu'), 'Blu');
    expect(matchWatchedApp('id.co.bca.blu'), 'Blu');
    expect(matchWatchedApp('com.bankcentralasia'), 'BCA');
    expect(matchWatchedApp('com.bca.main'), 'BCA');
    // Prefix terpanjang menang atas urutan tulis: Blu (14) > BCA (7).
    expect(matchWatchedApp('com.bca.digital.app'), 'Blu');
    // com.bca.* yang tidak dikenal bukan BCA (exact-only).
    expect(matchWatchedApp('com.bca.lainnya'), null);
  });

  test('WatchedApp exact-only + longest-prefix-first', () {
    const bca = WatchedApp('BCA', ['com.bankcentralasia'], ['com.bca']);
    expect(bca.matches('com.bca'), true);
    expect(bca.matches('com.bca.digital'), false);
    expect(bca.matches('com.bca.main'), false);
    expect(bca.matchLength('com.bca'), greaterThan(1000));
    expect(bca.matchLength('com.bca.digital'), -1);
    const blu = WatchedApp('Blu', ['com.bca.digital']);
    expect(
      blu.matchLength('com.bca.digital'),
      greaterThan(bca.matchLength('com.bca.digital')),
    );
  });

  test('ymd formats local date', () {
    expect(ymd(DateTime(2026, 9, 4)), '2026-09-04');
    expect(ymd(DateTime(2026, 12, 31)), '2026-12-31');
  });
}
