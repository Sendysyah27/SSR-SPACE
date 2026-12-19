import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/catat_link.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseCatatLink', () {
    test('voice-record -> voice', () {
      expect(parseCatatLink(Uri.parse('ssrspace://voice-record')),
          catatActionVoice);
      expect(parseCatatLink(Uri.parse('ssrspace://voice-record?x=1')),
          catatActionVoice);
    });
    test('receipt-scan -> scan', () {
      expect(parseCatatLink(Uri.parse('ssrspace://receipt-scan')),
          catatActionScan);
    });
    test('asing -> null', () {
      expect(parseCatatLink(Uri.parse('https://voice-record')), isNull);
      expect(parseCatatLink(Uri.parse('https://nfc-scan')), isNull);
      expect(parseCatatLink(Uri.parse('ssrspace://beranda')), isNull);
      expect(parseCatatLink(null), isNull);
    });
    test('quick-entry out/in/transfer (+355)', () {
      expect(parseCatatLink(Uri.parse('ssrspace://quick-entry?type=out')),
          catatActionOut);
      expect(parseCatatLink(Uri.parse('ssrspace://quick-entry?type=in')),
          catatActionIn);
      expect(
          parseCatatLink(Uri.parse('ssrspace://quick-entry?type=transfer')),
          catatActionTransfer);
      // Tipe absen/asing -> out, sama seperti parseQuickLink.
      expect(parseCatatLink(Uri.parse('ssrspace://quick-entry')),
          catatActionOut);
      expect(parseCatatLink(Uri.parse('ssrspace://quick-entry?type=bogus')),
          catatActionOut);
    });
    test('nfc-scan -> nfc (+355)', () {
      expect(parseCatatLink(Uri.parse('ssrspace://nfc-scan')),
          catatActionNfc);
      expect(parseCatatLink(Uri.parse('ssrspace://nfc-scan?x=1')),
          catatActionNfc);
    });
  });

  group('catatActionFromRoute (+353 tanpa PIN)', () {
    test('rute catat exact -> aksi', () {
      expect(catatActionFromRoute(catatRouteVoice), catatActionVoice);
      expect(catatActionFromRoute(catatRouteScan), catatActionScan);
      expect(catatActionFromRoute(catatRouteOut), catatActionOut);
      expect(catatActionFromRoute(catatRouteIn), catatActionIn);
      expect(catatActionFromRoute(catatRouteTransfer), catatActionTransfer);
      expect(catatActionFromRoute(catatRouteNfc), catatActionNfc);
    });
    test('rute lain fail-closed -> null (PIN tetap berlaku)', () {
      expect(catatActionFromRoute('/'), isNull);
      expect(catatActionFromRoute(''), isNull);
      expect(catatActionFromRoute(null), isNull);
      expect(catatActionFromRoute('/catat'), isNull);
      expect(catatActionFromRoute('/catat-voice/extra'), isNull);
      expect(catatActionFromRoute('/catat-out/extra'), isNull);
      expect(catatActionFromRoute('/catat-nfcx'), isNull);
      expect(catatActionFromRoute('/beranda'), isNull);
    });
  });

  group('antrean satu-slot', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('antre lalu ambil sekali pakai', () async {
      await queuePendingCatat(catatActionVoice);
      expect(await takePendingCatat(), catatActionVoice);
      expect(await takePendingCatat(), isNull);
    });

    test('slot terakhir menang', () async {
      await queuePendingCatat(catatActionVoice);
      await queuePendingCatat(catatActionScan);
      expect(await takePendingCatat(), catatActionScan);
    });

    test('basi dibuang', () async {
      final prefs = await SharedPreferences.getInstance();
      final old = DateTime.now()
          .subtract(const Duration(minutes: 31))
          .millisecondsSinceEpoch;
      await prefs.setString(
          pendingCatatKey, '{"action":"voice","at":$old}');
      expect(await takePendingCatat(), isNull);
    });

    test('rusak/aksi asing dibuang', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(pendingCatatKey, 'bukan json');
      expect(await takePendingCatat(), isNull);
      await prefs.setString(pendingCatatKey,
          '{"action":"hapus","at":${DateTime.now().millisecondsSinceEpoch}}');
      expect(await takePendingCatat(), isNull);
    });
  });
}
