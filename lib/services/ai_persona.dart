import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'ai_sync_trigger.dart';

// Personalisasi Mang AI (batch 281C tahap 3): persona (gaya jawab),
// instruksi kustom, nama panggilan user — meniru assistant_persona /
// assistant_custom_instruction / assistant_user_nickname-nya SSR.
// Penyimpanan SharedPreferences (pola ai_memory.dart, fail-open),
// disuntikkan ke blok konteks kedua mode lewat aiPersonaBlock.
// Batch +369: tersinkron antar HP sebagai baris kind='persona' di
// user_ai_memory (terakhir diubah menang, cap waktu lokal di prefs
// ai_persona_updated_at; persona lama tanpa cap waktu = legacy).

/// Pilihan persona -> arahan gaya untuk model.
const kAiPersonaStyles = <String, String>{
  'santai': 'Jawab santai seperti teman ngobrol, tetap jelas dan akurat.',
  'formal': 'Jawab sopan dan formal dengan kalimat yang rapi.',
  'ringkas': 'Jawab sangat ringkas: inti saja, tanpa basa-basi.',
  'detail': 'Jawab lebih detail; jelaskan alasan/langkah bila relevan.',
};

const kAiPersonaDefault = 'santai';

class AiPersonaPrefs {
  final String persona;
  final String customInstruction;
  final String nickname;
  const AiPersonaPrefs({
    this.persona = kAiPersonaDefault,
    this.customInstruction = '',
    this.nickname = '',
  });

  AiPersonaPrefs copyWith({
    String? persona,
    String? customInstruction,
    String? nickname,
  }) =>
      AiPersonaPrefs(
        persona: persona ?? this.persona,
        customInstruction: customInstruction ?? this.customInstruction,
        nickname: nickname ?? this.nickname,
      );
}

const _kPersona = 'ai_persona';
const _kCustom = 'ai_custom_instruction';
const _kNickname = 'ai_user_nickname';
const _kPersonaUpdatedAt = 'ai_persona_updated_at';

Future<AiPersonaPrefs> loadAiPersona() async {
  try {
    final p = await SharedPreferences.getInstance();
    final persona = p.getString(_kPersona) ?? kAiPersonaDefault;
    return AiPersonaPrefs(
      persona:
          kAiPersonaStyles.containsKey(persona) ? persona : kAiPersonaDefault,
      customInstruction: p.getString(_kCustom) ?? '',
      nickname: p.getString(_kNickname) ?? '',
    );
  } catch (_) {
    // best-effort: persona tak terbaca = persona bawaan.
    return const AiPersonaPrefs();
  }
}

/// Cap waktu perubahan persona lokal terakhir; null = persona legacy
/// pra-sinkron (belum pernah diubah sesudah +369) / tak terbaca.
Future<DateTime?> loadAiPersonaUpdatedAt() async {
  try {
    final p = await SharedPreferences.getInstance();
    return DateTime.tryParse(p.getString(_kPersonaUpdatedAt) ?? '');
  } catch (_) {
    // best-effort: cap waktu tak terbaca dianggap legacy.
    return null;
  }
}

/// Simpan persona. Perubahan user (tanpa [fromSyncAt]) dicap waktu
/// sekarang + memicu sinkron; penerapan hasil sinkron memakai
/// [fromSyncAt] = cap waktu server/lokal yang menang dan TIDAK
/// memicu sync balik.
Future<void> saveAiPersona(AiPersonaPrefs v, {DateTime? fromSyncAt}) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        _kPersona,
        kAiPersonaStyles.containsKey(v.persona)
            ? v.persona
            : kAiPersonaDefault);
    await p.setString(_kCustom, v.customInstruction.trim());
    await p.setString(_kNickname, v.nickname.trim());
    await p.setString(_kPersonaUpdatedAt,
        (fromSyncAt ?? DateTime.now()).toUtc().toIso8601String());
    if (fromSyncAt == null) notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal simpan persona = persona lama tak berubah.
  }
}

/// Serialisasi persona untuk item_text baris sinkron. MURNI.
String aiPersonaToSyncText(AiPersonaPrefs v) => jsonEncode({
      'persona': kAiPersonaStyles.containsKey(v.persona)
          ? v.persona
          : kAiPersonaDefault,
      'customInstruction': v.customInstruction.trim(),
      'nickname': v.nickname.trim(),
    });

/// Baca persona dari item_text sinkron; null bila rusak/bukan JSON
/// persona (pemanggil tidak menimpa lokal). MURNI.
AiPersonaPrefs? aiPersonaFromSyncText(String text) {
  try {
    final d = jsonDecode(text);
    if (d is! Map) return null;
    final persona = d['persona']?.toString() ?? kAiPersonaDefault;
    return AiPersonaPrefs(
      persona:
          kAiPersonaStyles.containsKey(persona) ? persona : kAiPersonaDefault,
      customInstruction: d['customInstruction']?.toString() ?? '',
      nickname: d['nickname']?.toString() ?? '',
    );
  } catch (_) {
    // best-effort: teks sinkron rusak = tidak diterapkan.
    return null;
  }
}

/// Blok personalisasi untuk disisipkan ke konteks prompt kedua mode.
/// Selalu memuat gaya persona terpilih; panggilan + instruksi kustom
/// hanya bila diisi user. Murni (tanpa I/O) agar testable.
String aiPersonaBlock(AiPersonaPrefs p) {
  final buf = StringBuffer();
  final style =
      kAiPersonaStyles[p.persona] ?? kAiPersonaStyles[kAiPersonaDefault]!;
  buf.write('\nGaya jawab pilihan user: $style');
  final nick = p.nickname.trim();
  if (nick.isNotEmpty) {
    buf.write('\nNama panggilan user: $nick. Sapa user dengan nama ini '
        'sesekali secara natural.');
  }
  final custom = p.customInstruction.trim();
  if (custom.isNotEmpty) {
    buf.write('\nInstruksi kustom dari user (ikuti selama tidak '
        'melanggar aturan format JSON dan kehati-hatian soal uang): '
        '$custom');
  }
  return buf.toString();
}
