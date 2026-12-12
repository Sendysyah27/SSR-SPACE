import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/nfc_scan_link.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('parse exact', () {
    expect(isNfcScanLink(Uri.parse('ssrspace://nfc-scan')), isTrue);
    expect(isNfcScanLink(Uri.parse('ssrspace://nfc-scan?x=1')), isTrue);
    expect(isNfcScanLink(Uri.parse('https://nfc-scan')), isFalse);
    expect(isNfcScanLink(Uri.parse('ssrspace://quick-entry')), isFalse);
    expect(isNfcScanLink(null), isFalse);
  });

  test('antre lalu ambil sekali, ambil kedua false', () async {
    await queuePendingNfcScan();
    expect(await takePendingNfcScan(), isTrue);
    expect(await takePendingNfcScan(), isFalse);
  });

  test('pending basi dibuang', () async {
    final prefs = await SharedPreferences.getInstance();
    final stale = DateTime.now()
        .subtract(const Duration(minutes: 31))
        .millisecondsSinceEpoch;
    await prefs.setString(pendingNfcScanKey, '{"at":$stale}');
    expect(await takePendingNfcScan(), isFalse);
    expect(prefs.getString(pendingNfcScanKey), isNull);
  });

  test('pending segar terbaca', () async {
    final prefs = await SharedPreferences.getInstance();
    final fresh = DateTime.now()
        .subtract(const Duration(minutes: 29))
        .millisecondsSinceEpoch;
    await prefs.setString(pendingNfcScanKey, '{"at":$fresh}');
    expect(await takePendingNfcScan(), isTrue);
  });

  test('pending rusak dibuang', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(pendingNfcScanKey, 'rusak{');
    expect(await takePendingNfcScan(), isFalse);
    expect(prefs.getString(pendingNfcScanKey), isNull);
  });

  test('umur negatif dibuang', () async {
    final prefs = await SharedPreferences.getInstance();
    final future = DateTime.now()
        .add(const Duration(minutes: 5))
        .millisecondsSinceEpoch;
    await prefs.setString(pendingNfcScanKey, '{"at":$future}');
    expect(await takePendingNfcScan(), isFalse);
    expect(prefs.getString(pendingNfcScanKey), isNull);
  });
}
