import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_category_picker.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_category_row.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';
import 'package:ssr_space/widgets/premium/glass_sheet.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';

final _wallets = [
  Wallet(id: 'w1', orgId: 'o1', name: 'BCA', type: 'bank'),
  Wallet(id: 'w2', orgId: 'o1', name: 'GOPAY', type: 'ewallet'),
];
const _balances = {'w1': 401560.0, 'w2': 85000.0};

Widget _sheetApp({
  required Size size,
  double textScale = 1,
  double keyboard = 0,
  SaasTransaction? editing,
  List<Wallet>? wallets,
}) {
  return MaterialApp(
    home: Scaffold(
      body: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: Center(
          child: SizedBox(
            width: size.width,
            height: size.height - keyboard,
            child: Material(
              child: SsrEntrySheet(
                orgId: 'o1',
                wallets: wallets ?? _wallets,
                balances: _balances,
                editing: editing,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  double textScale = 1,
  double keyboard = 0,
  SaasTransaction? editing,
  List<Wallet>? wallets,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_sheetApp(
    size: size,
    textScale: textScale,
    keyboard: keyboard,
    editing: editing,
    wallets: wallets,
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// Naik/turun keyboard sistem di tengah sesi (viewInsets berubah
/// sesudah field terfokus) — jalur persis laporan +361.
Future<void> _setKeyboard(
  WidgetTester tester, {
  required Size size,
  required double keyboard,
}) async {
  await tester.pumpWidget(_sheetApp(size: size, keyboard: keyboard));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

bool _fieldFocused(WidgetTester tester, int index) {
  return tester
      .widget<EditableText>(find.byType(EditableText).at(index))
      .focusNode
      .hasFocus;
}

void main() {
  testWidgets('render 320dp tanpa overflow, Simpan nonaktif + helper',
      (tester) async {
    await _pump(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Catat Transaksi'), findsOneWidget);
    expect(find.text('Isi nominal dulu untuk menyimpan'), findsOneWidget);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('render 412dp tanpa overflow', (tester) async {
    await _pump(tester, size: const Size(412, 800));
    expect(tester.takeException(), isNull);
    expect(find.text('Keluar'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
  });

  testWidgets('render dialog 720 dua kolom tanpa overflow',
      (tester) async {
    await _pump(tester, size: const Size(720, 900));
    expect(tester.takeException(), isNull);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('landscape 844x390 ringkas tanpa overflow',
      (tester) async {
    await _pump(tester, size: const Size(844, 390));
    expect(tester.takeException(), isNull);
    expect(find.text('Simpan'), findsOneWidget);
  });

  testWidgets('font 1.3x tanpa overflow', (tester) async {
    await _pump(tester, size: const Size(412, 800), textScale: 1.3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard naik: keypad sembunyi, bar Simpan terlihat',
      (tester) async {
    await _pump(
      tester,
      size: const Size(412, 800),
      keyboard: 300,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Simpan'), findsOneWidget);
    // Key digit keypad tidak tampil saat keyboard sistem naik.
    expect(find.text('000'), findsNothing);
  });

  testWidgets('dompet kosong: pesan jujur, bukan gagal diam',
      (tester) async {
    await _pump(tester, size: const Size(412, 800), wallets: const []);
    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('Belum ada dompet'),
      findsOneWidget,
    );
  });

  testWidgets('picker dompet: most-used/saldo tampil, bisa pilih',
      (tester) async {
    await _pump(tester, size: const Size(412, 800));
    await tester.ensureVisible(find.text('BCA').first);
    await tester.tap(find.text('BCA').first);
    await tester.pumpAndSettle();
    expect(find.text('Pilih Dompet'), findsOneWidget);
    expect(find.text('GOPAY'), findsWidgets);
    await tester.tap(find.text('GOPAY').last);
    await tester.pumpAndSettle();
    expect(find.text('Pilih Dompet'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('edit: dialog hapus menyebut nama/nominal/dompet',
      (tester) async {
    final tx = SaasTransaction(
      id: 't1',
      orgId: 'o1',
      type: 'out',
      amount: 125000,
      walletId: 'w1',
      category: 'Belanja > Sembako',
      title: 'Belanja mingguan',
      tags: const ['Bagi tagihan'],
      date: '2026-12-19',
      createdAt: '2026-12-19T17:30:00',
    );
    await _pump(
      tester,
      size: const Size(412, 800),
      editing: tx,
    );
    expect(find.text('Edit Transaksi'), findsOneWidget);
    await tester.ensureVisible(find.text('Hapus'));
    await tester.pump();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsOneWidget);
    expect(find.textContaining('Belanja mingguan'), findsWidgets);
    expect(find.textContaining('BCA'), findsWidgets);
    // Batal menutup dialog tanpa menghapus.
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus transaksi ini?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Regresi +361: tap field -> keyboard sistem naik (viewInsets
  // berubah, pohon sheet berubah) -> fokus TIDAK boleh hilang,
  // keyboard tidak mental, ketikan masuk controller, bar Simpan
  // terlihat; keyboard turun -> keypad app balik.
  // Urutan EditableText: 0 ketik cepat, 1 Judul, 2 Catatan.
  testWidgets('tap Judul: fokus bertahan saat keyboard naik',
      (tester) async {
    const size = Size(412, 800);
    await _pump(tester, size: size);
    await tester.ensureVisible(find.text('Judul'));
    await tester.pump();
    await tester.tap(find.text('Judul'));
    await tester.pump();
    expect(_fieldFocused(tester, 1), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await _setKeyboard(tester, size: size, keyboard: 300);
    expect(tester.takeException(), isNull);
    expect(_fieldFocused(tester, 1), isTrue,
        reason: 'fokus Judul hilang saat keyboard naik');
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('Simpan'), findsOneWidget);
    expect(find.text('000'), findsNothing);
    tester.testTextInput.enterText('Kopi susu');
    await tester.pump();
    expect(find.text('Kopi susu'), findsOneWidget);
    await _setKeyboard(tester, size: size, keyboard: 0);
    expect(tester.takeException(), isNull);
    expect(find.text('000'), findsOneWidget,
        reason: 'keypad app tidak balik sesudah keyboard turun');
    expect(find.text('Kopi susu'), findsOneWidget);
  });

  testWidgets('tap Catatan: fokus bertahan saat keyboard naik',
      (tester) async {
    const size = Size(412, 800);
    await _pump(tester, size: size);
    await tester.ensureVisible(find.text('Tambah catatan...'));
    await tester.pump();
    await tester.tap(find.text('Tambah catatan...'));
    await tester.pump();
    expect(_fieldFocused(tester, 2), isTrue);
    await _setKeyboard(tester, size: size, keyboard: 300);
    expect(tester.takeException(), isNull);
    expect(_fieldFocused(tester, 2), isTrue,
        reason: 'fokus Catatan hilang saat keyboard naik');
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('Simpan'), findsOneWidget);
    tester.testTextInput.enterText('buat stok dapur');
    await tester.pump();
    expect(find.text('buat stok dapur'), findsOneWidget);
  });

  testWidgets('tap Ketik cepat: fokus bertahan saat keyboard naik',
      (tester) async {
    const size = Size(412, 800);
    await _pump(tester, size: size);
    await tester.tap(find.text('Ketik cepat: kopi 20rb gopay'));
    await tester.pump();
    expect(_fieldFocused(tester, 0), isTrue);
    await _setKeyboard(tester, size: size, keyboard: 300);
    expect(tester.takeException(), isNull);
    expect(_fieldFocused(tester, 0), isTrue,
        reason: 'fokus Ketik cepat hilang saat keyboard naik');
    expect(find.text('Simpan'), findsOneWidget);
  });

  // Amendemen 19 Des 2026: chip subkategori + tag satu baris
  // geser samping, tidak menumpuk ke bawah.
  testWidgets('chip subkategori+tag satu baris, bisa geser samping',
      (tester) async {
    await _pump(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    final labels = [
      'Belanja > Kebutuhan rumah',
      'Belanja > Pakaian',
      'Reimburse',
      'Bagi tagihan',
      'CC/Paylater',
      '+ Tag',
    ];
    final dys = [
      for (final l in labels) tester.getCenter(find.text(l)).dy,
    ];
    for (final dy in dys) {
      expect(dy, closeTo(dys.first, 0.5),
          reason: 'chip tidak satu baris: $dys');
    }
    // +Tag awalnya di luar layar kanan (mengintip/tergeser),
    // sesudah geser baris ke kiri ia masuk pandangan.
    final before = tester.getCenter(find.text('+ Tag')).dx;
    expect(before, greaterThan(320));
    // Geser baris chip dari titik yang terlihat di layar.
    for (var i = 0; i < 4; i++) {
      await tester.dragFrom(
          Offset(160, dys.first), const Offset(-500, 0));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    final after = tester.getCenter(find.text('+ Tag')).dx;
    expect(after, lessThan(before));
    expect(after, lessThan(320));
    // Chip tetap satu baris sesudah digeser.
    expect(tester.getCenter(find.text('+ Tag')).dy,
        closeTo(dys.first, 0.5));
  });

  testWidgets('chip satu baris font 1.3x di 320dp tanpa overflow',
      (tester) async {
    await _pump(tester, size: const Size(320, 640), textScale: 1.3);
    expect(tester.takeException(), isNull);
    final dySub =
        tester.getCenter(find.text('Belanja > Kebutuhan rumah')).dy;
    final dyTag = tester.getCenter(find.text('+ Tag')).dy;
    expect(dyTag, closeTo(dySub, 0.5));
  });

  testWidgets('dialog +Tag: autofocus, ketik masuk, simpan jadi chip',
      (tester) async {
    const size = Size(412, 800);
    await _pump(tester, size: size);
    await tester.ensureVisible(find.text('+ Tag'));
    await tester.pump();
    // +Tag di ujung baris chip: ensureVisible di atas sudah
    // menggeser barisnya masuk pandangan.
    await tester.tap(find.text('+ Tag'));
    await tester.pumpAndSettle();
    expect(find.text('Nama tag'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await _setKeyboard(tester, size: size, keyboard: 300);
    expect(tester.takeException(), isNull);
    expect(find.text('Nama tag'), findsOneWidget);
    tester.testTextInput.enterText('Liburan');
    await tester.pump();
    expect(find.text('Liburan'), findsOneWidget);
    await tester.tap(find.text('Simpan').last);
    await tester.pumpAndSettle();
    expect(find.text('Nama tag'), findsNothing);
    expect(find.text('Liburan'), findsOneWidget);
  });

  testWidgets('picker kategori: teks bebas fokus bertahan keyboard naik',
      (tester) async {
    Widget app(double keyboard) => MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(412, 800),
              viewInsets: EdgeInsets.only(bottom: keyboard),
            ),
            child: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => showSsrCategoryPicker(
                      ctx,
                      categories: const ['Belanja', 'Makanan'],
                      category: 'Belanja',
                      subcategory: '',
                    ),
                    child: const Text('Buka picker'),
                  ),
                ),
              ),
            ),
          ),
        );
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(0));
    await tester.tap(find.text('Buka picker'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Kategori teks bebas'));
    await tester.pump();
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(_fieldFocused(tester, 0), isTrue);
    await tester.pumpWidget(app(300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(_fieldFocused(tester, 0), isTrue,
        reason: 'fokus teks bebas kategori hilang saat keyboard naik');
    tester.testTextInput.enterText('Hobi');
    await tester.pump();
    expect(find.text('Hobi'), findsOneWidget);
  });

  // +363: field satu warna permukaan. Tema app mengecat fill
  // translusen + focusedBorder; field di dalam kotak wajib
  // filled:false + border none supaya tidak dua tone abu/kotak
  // dalam (SS Sendy 19 Des 19:33).
  testWidgets('field sheet satu warna: tanpa fill/border tema di dalam',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SsrEntrySheet(
          orgId: 'o1',
          wallets: _wallets,
          balances: _balances,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.length, greaterThanOrEqualTo(3),
        reason: 'quick type + judul + catatan');
    for (final f in fields) {
      expect(f.decoration?.filled, isFalse,
          reason: 'field tidak boleh mengecat warna kedua di dalam kotak');
      expect(f.decoration?.enabledBorder, InputBorder.none);
      expect(f.decoration?.focusedBorder, InputBorder.none);
    }
    expect(tester.takeException(), isNull);
  });

  // +363: chevron Choose Category persis di tengah tile-nya
  // (aset glyph juga sudah di-recenter di kanvasnya).
  testWidgets('chevron pilih kategori center pada tile', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(
        body: SsrCategoryRow(
          categories: const ['Belanja'],
          category: 'Belanja',
          subcategory: '',
          subOptions: const [],
          tags: const [],
          tagLabels: const [],
          tileSize: 56,
          onCategory: (_) {},
          onSubcategory: (_) {},
          onTagToggle: (_) {},
          onOpenPicker: () {},
          onAddTag: () {},
        ),
      ),
    ));
    await tester.pump();
    final icon = find.byType(SsrEntryIcon).last;
    final tile = find.ancestor(of: icon, matching: find.byType(Container)).first;
    final iconCenter = tester.getCenter(icon);
    final tileCenter = tester.getCenter(tile);
    expect((iconCenter.dx - tileCenter.dx).abs(), lessThan(0.6));
    expect((iconCenter.dy - tileCenter.dy).abs(), lessThan(0.6));
    expect(tester.takeException(), isNull);
  });

  // +363: dialog scan 5 tombol panjang muat di dalam kotak di
  // 320/412 + font 1.3x, tidak tembus keluar/terpotong.
  for (final (w, scale) in [(320.0, 1.0), (412.0, 1.0), (320.0, 1.3)]) {
    testWidgets('dialog scan muat di dalam kotak ${w}dp font $scale',
        (tester) async {
      tester.view.physicalSize = Size(w, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(w, 800),
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showGlassDialog<void>(
                    context: ctx,
                    title: const Text('Scan receipt'),
                    content: const Text(
                        'Photo read by AI directly, no OCR.'),
                    actions: [
                      for (final label in [
                        'AI scan · Camera',
                        'AI scan · Gallery',
                        'OCR scan (on device) · Camera',
                        'OCR scan (on device) · Gallery',
                        'Saved drafts',
                      ])
                        TextButton(
                          onPressed: () {},
                          child: Text(label),
                        ),
                    ],
                  ),
                  child: const Text('Buka'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'overflow dialog di ${w}dp font $scale');
      final dialogRect = tester.getRect(find.byType(Dialog));
      for (final label in [
        'AI scan · Camera',
        'OCR scan (on device) · Gallery',
        'Saved drafts',
      ]) {
        final r = tester.getRect(find.text(label));
        expect(r.left, greaterThanOrEqualTo(dialogRect.left),
            reason: '$label keluar kiri kotak');
        expect(r.right, lessThanOrEqualTo(dialogRect.right),
            reason: '$label tembus kanan kotak');
      }
    });
  }
}
