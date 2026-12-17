import 'package:flutter_test/flutter_test.dart';
import 'package:ssr_space/services/csv_import_logic.dart';

// Iris 2a: parser CSV import murni (dipakai Task 6 untuk UI import).
// Logika di csv_import_logic.dart bebas flutter sehingga juga
// terverifikasi lokal via `dart` (lihat task-5-report.md).

void main() {
  test('detectDelimiter koma vs titik-koma', () {
    expect(detectDelimiter('tanggal,nominal,jenis\n'), ',');
    expect(detectDelimiter('tanggal;nominal;jenis\n'), ';');
  });

  test('detectDelimiter tab terbanyak menang', () {
    expect(detectDelimiter('tanggal\tnominal\tjenis\n'), '\t');
  });

  test('parseAmountValue format ID Rp1.234,50', () {
    expect(parseAmountValue('Rp1.234,50'), 1234.5);
  });

  test('parseAmountValue format EN 1,234.50', () {
    expect(parseAmountValue('1,234.50'), 1234.5);
  });

  test('parseAmountValue titik saja tanpa 2 digit akhir = ribuan', () {
    expect(parseAmountValue('1.234.567'), 1234567);
  });

  test('parseAmountValue polos dan IDR berspasi', () {
    expect(parseAmountValue('25000'), 25000);
    expect(parseAmountValue('IDR 25.000'), 25000);
  });

  test('parseAmountValue sampah/nol/negatif throw FormatException', () {
    expect(() => parseAmountValue('abc'), throwsFormatException);
    expect(() => parseAmountValue(''), throwsFormatException);
    expect(() => parseAmountValue('0'), throwsFormatException);
    expect(() => parseAmountValue('-5000'), throwsFormatException);
  });

  test('parseDateValue dd/MM/yyyy dan ISO passthrough', () {
    expect(parseDateValue('26/09/2026'), '2026-09-26');
    expect(parseDateValue('2026-09-26'), '2026-09-26');
  });

  test('parseDateValue dd-MM-yyyy dan yyyyMMdd', () {
    expect(parseDateValue('26-09-2026'), '2026-09-26');
    expect(parseDateValue('20260926'), '2026-09-26');
  });

  test('parseDateValue tak dikenal / bulan invalid throw', () {
    expect(() => parseDateValue('26 Sep 2026'), throwsFormatException);
    expect(() => parseDateValue('2026-13-01'), throwsFormatException);
  });

  test('parseTypeValue masuk/keluar/transfer', () {
    expect(parseTypeValue('masuk'), 'in');
    expect(parseTypeValue('Keluar'), 'out');
    expect(parseTypeValue('TF'), 'transfer');
  });

  test('parseTypeValue alias EN + ID', () {
    expect(parseTypeValue('income'), 'in');
    expect(parseTypeValue('pemasukan'), 'in');
    expect(parseTypeValue('belanja'), 'out');
    expect(parseTypeValue('mutasi'), 'transfer');
  });

  test('parseTypeValue asing throw FormatException', () {
    expect(() => parseTypeValue('ngutang'), throwsFormatException);
  });

  test('neutralizeFormula prefix apostrof, teks biasa utuh', () {
    expect(neutralizeFormula('=CMD()'), "'=CMD()");
    expect(neutralizeFormula('  +62812'), "'+62812");
    expect(neutralizeFormula('Beras'), 'Beras');
  });

  test('preview campuran: valid + kosong skip + nominal rusak error', () {
    const csv =
        'tanggal,nominal,jenis,dompet,kategori,catatan\n'
        '26/09/2026,"Rp1.234,50",masuk,DANA,Gaji,ok\n'
        ',, ,,,\n'
        '26/09/2026,abc,keluar,DANA,Belanja,rusak\n';
    final p = parseCsvPreview(csv);
    expect(p.rows.length, 1);
    expect(p.errors.length, 1);
    expect(p.rows.first.date, '2026-09-26');
    expect(p.rows.first.amount, 1234.5);
    expect(p.rows.first.type, 'in');
    expect(p.errors.first.lineNo, 4);
  });

  test('preview header kurang kolom wajib jadi error lineNo 0', () {
    final p = parseCsvPreview('tanggal,dompet\n2026-09-26,DANA\n');
    expect(p.rows, isEmpty);
    expect(p.errors.length, 1);
    expect(p.errors.first.lineNo, 0);
    expect(p.errors.first.message, contains('header kurang'));
  });

  test('preview nominal formula jadi error baris', () {
    const csv = 'tanggal,nominal,jenis\n26/09/2026,=CMD(),masuk\n';
    final p = parseCsvPreview(csv);
    expect(p.rows, isEmpty);
    expect(p.errors.length, 1);
    expect(p.errors.first.lineNo, 2);
  });

  test('preview tanggal rusak dan jenis asing jadi error per baris', () {
    const csv =
        'tanggal,nominal,jenis\n'
        '26 Sep 2026,10000,masuk\n'
        '26/09/2026,10000,ngutang\n';
    final p = parseCsvPreview(csv);
    expect(p.rows, isEmpty);
    expect(p.errors.length, 2);
  });

  test('preview sel teks formula dinetralkan, bukan error', () {
    const csv =
        'tanggal,nominal,jenis,catatan\n26/09/2026,10000,masuk,=HYPERLINK()\n';
    final p = parseCsvPreview(csv);
    expect(p.errors, isEmpty);
    expect(p.rows.first.note, "'=HYPERLINK()");
  });

  test('preview titik-koma + header EN + kolom ke_dompet', () {
    const csv =
        'date;amount;type;wallet;to_wallet\n'
        '2026-09-26;10000;transfer;DANA;BCA\n';
    final p = parseCsvPreview(csv);
    expect(p.errors, isEmpty);
    expect(p.rows.first.toWalletName, 'BCA');
    expect(p.rows.first.type, 'transfer');
  });

  test('parseHeaderNames sel kutip berisi delim tetap petakan, asing null', () {
    final m = parseHeaderNames('"cat, lama",tanggal,nominal,jenis', ',');
    expect(m['date'], 'tanggal');
    expect(m['note'], isNull);
  });

  test('resolveToWalletId fallback bila beda, null bila sama', () {
    expect(
      resolveToWalletId(
        type: 'transfer',
        matchedToId: null,
        srcId: 'w1',
        fallbackId: 'w2',
      ),
      'w2',
    );
    expect(
      resolveToWalletId(
        type: 'transfer',
        matchedToId: null,
        srcId: 'w1',
        fallbackId: 'w1',
      ),
      isNull,
    );
  });

  test('parseAmountValue nominal ekspor .0 tak jadi 10x + desimal tunggal', () {
    expect(parseAmountValue('15000.0'), 15000);
    expect(parseAmountValue('15000.00'), 15000);
    expect(parseAmountValue('10.5'), 10.5);
    expect(parseAmountValue('IDR 25.000'), 25000);
  });

  test('preview header cadangan dompet_id/ke_dompet_id terbaca', () {
    const csv =
        'id,kode,tanggal,jenis,nominal,kategori,catatan,dompet_id,ke_dompet_id,sumber_aplikasi\n'
        '1,TX-1,2026-09-26,in,15000.0,Gaji,,abc-123,,\n';
    final p = parseCsvPreview(csv);
    expect(p.errors, isEmpty);
    expect(p.rows.length, 1);
    expect(p.rows.first.amount, 15000);
    expect(p.rows.first.walletName, 'abc-123');
    final m = parseHeaderNames(
      'tanggal,jenis,nominal,dompet_id,ke_dompet_id',
      ',',
    );
    expect(m['wallet'], 'dompet_id');
    expect(m['towallet'], 'ke_dompet_id');
  });

  test('preview header laporan (dompet nama) lolos penuh', () {
    const csv =
        'tanggal,jenis,nominal,dompet,ke_dompet,kategori,catatan\n'
        '2026-09-26,transfer,30000,DANA,BCA,,,\n';
    final p = parseCsvPreview(csv);
    expect(p.errors, isEmpty);
    expect(p.rows.first.type, 'transfer');
    expect(p.rows.first.toWalletName, 'BCA');
  });

  test('tolak teks > 5MB', () {
    final big = 'x' * (5 * 1024 * 1024 + 1);
    final p = parseCsvPreview(big);
    expect(p.rows, isEmpty);
    expect(p.errors.first.message, contains('5 MB'));
  });

  test('cap 10.000 baris + pesan jujur', () {
    final sb = StringBuffer('tanggal,nominal,jenis\n');
    for (var i = 0; i < 10005; i++) {
      sb.writeln('2026-01-01,1000,keluar');
    }
    final p = parseCsvPreview(sb.toString());
    expect(p.rows.length, 10000);
    expect(p.errors.any((e) => e.message.contains('10.000')), true);
  });

  test('header umum keterangan/jumlah + tanggal berjam', () {
    final pv = parseCsvPreview(
      'tanggal,keterangan,jumlah,jenis\n'
      '2026-12-01T10:30:00,Kopi,15000,keluar\n'
      '02/12/26,Gaji,5000000,masuk\n',
    );
    expect(pv.errors, isEmpty);
    expect(pv.rows.length, 2);
    expect(pv.rows[0].date, '2026-12-01');
    expect(pv.rows[0].note, 'Kopi');
    expect(pv.rows[1].date, '2026-12-02');
    expect(pv.rows[1].type, 'in');
  });

  test('baris rusak tidak menggagalkan baris valid', () {
    final pv = parseCsvPreview(
      'tanggal,nominal,jenis,catatan\n'
      '2026-12-01,15000,keluar,Kopi\n'
      'bukan-tanggal,15000,keluar,Rusak\n'
      '2026-12-02,abc,keluar,Rusak juga\n'
      '2026-12-03,20000,keluar,Teh\n',
    );
    expect(pv.rows.length, 2);
    expect(pv.errors.length, 2);
  });

  test('dedup: sudah ada + dobel di file dilewati', () {
    final pv = parseCsvPreview(
      'tanggal,nominal,jenis,dompet,kategori,catatan\n'
      '2026-12-01,15000,keluar,Kas,Makan,Kopi\n'
      '2026-12-01,15000,keluar,Kas,Makan,Kopi\n'
      '2026-12-02,20000,keluar,Kas,Makan,Teh\n',
    );
    String keyOf(CsvImportRow r) => csvTxFingerprint(
          date: r.date,
          type: r.type,
          amount: r.amount,
          walletKey: 'w-kas',
          category: r.category,
          note: r.note,
        );
    final existing = {
      csvTxFingerprint(
        date: '2026-12-02',
        type: 'out',
        amount: 20000,
        walletKey: 'w-kas',
        category: 'Makan',
        note: 'Teh',
      ),
    };
    final res = dedupCsvRows(pv.rows, existing, keyOf);
    expect(res.fresh.length, 1);
    expect(res.duplicates.length, 2);
  });

  test('fingerprint normalisasi huruf/spasi', () {
    final a = csvTxFingerprint(
      date: '2026-12-01',
      type: 'OUT',
      amount: 15000.4,
      walletKey: ' W1 ',
      category: ' Makan ',
      note: 'Kopi ',
    );
    final b = csvTxFingerprint(
      date: '2026-12-01',
      type: 'out',
      amount: 15000,
      walletKey: 'w1',
      category: 'makan',
      note: 'kopi',
    );
    expect(a, b);
  });
}
