import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Bersih Mang AI (2.88.20+340): permintaan Sendy 18 Des 2026 —
// ikon kunci header + layar Pengaturan AI native dihapus total,
// chip label provider (9router) di atas composer dihapus.
// Pindai sumber (pola wallet_art_test): AiChatScreen butuh
// Supabase dkk, tak layak di-pump di widget test.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('header Mang AI tanpa ikon kunci, tune + memori tetap', () {
    final chat = read('lib/screens/lainnya/ai_chat_screen.dart');
    expect(chat.contains('vpn_key'), isFalse);
    expect(chat.contains('openSettings'), isFalse);
    expect(chat.contains('Icons.tune_outlined'), isTrue);
    expect(chat.contains('Icons.psychology_outlined'), isTrue);
  });

  test('composer Mang AI tanpa chip label provider', () {
    final chat = read('lib/screens/lainnya/ai_chat_screen.dart');
    expect(chat.contains('_providerLabel'), isFalse);
    expect(chat.contains('_providerId'), isFalse);
    expect(chat.contains('smart_toy_outlined'), isFalse);
  });

  test('fitur Pengaturan AI native terhapus total, runtime Zen utuh', () {
    expect(File('android-native/ai/AiSettingsActivity.kt').existsSync(),
        isFalse);
    final bridge = read('android-native/ai/AiFlutterBridge.kt');
    expect(bridge.contains('openSettings'), isFalse);
    expect(bridge.contains('AiSettingsActivity'), isFalse);
    // Runtime Zen tidak ikut terhapus.
    expect(bridge.contains('"hasKey"'), isTrue);
    expect(bridge.contains('"complete"'), isTrue);
    expect(File('android-native/ai/ZenProvider.kt').existsSync(), isTrue);
    expect(File('android-native/ai/AiKeyStore.kt').existsSync(), isTrue);
    final cli = read('lib/services/ai_cli_client.dart');
    expect(cli.contains('aiOpenSettings'), isFalse);
    final yml = read('.github/workflows/apk.yml');
    expect(yml.contains('AiSettingsActivity'), isFalse);
  });
}
