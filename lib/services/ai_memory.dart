import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_prefs_crypto.dart';
import 'ai_soul.dart';
import 'ai_sync_trigger.dart';

// Memori AI Chat: daftar fakta singkat user (maks 20, FIFO).
// Ditulis otomatis dari blok ```ingat``` balasan AI; user bisa hapus
// per item dari layar chat. Tanpa login = tetap lokal per HP;
// dengan login tersinkron antar HP (batch +369, ai_memory_sync):
// tiap mutator mencatat operasi ke antrean pending + memicu sync,
// termasuk hapus saat offline (jadi tombstone saat online lagi).
const _kAiMemory = 'ai_memory_facts';

Future<List<String>> loadAiMemory() async {
  try {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString(_kAiMemory);
    if (stored == null || stored.isEmpty) return [];
    // Enkripsi-at-rest (P2-10): dekripsi transparan; plaintext lama
    // (tanpa marker) dikembalikan apa adanya.
    final raw = await decodeAiStore(stored);
    if (raw == null || raw.isEmpty) return [];
    final d = jsonDecode(raw);
    if (d is! List) return [];
    return [
      for (final e in d.take(aiMemoryCap))
        if (e is String && e.trim().isNotEmpty) e.trim(),
    ];
  } catch (_) {
    // best-effort: memori tak terbaca = chat jalan tanpa memori.
    return [];
  }
}

/// Simpan daftar fakta apa adanya (hasil gabung sinkron). TIDAK
/// mencatat antrean / memicu sync — pemanggilnya mesin sinkron.
Future<void> saveAiMemoryList(List<String> items) async {
  final clean = <String>[];
  for (final e in items) {
    final t = e.trim();
    if (t.isNotEmpty && !clean.contains(t)) clean.add(t);
  }
  final capped = clean.length > aiMemoryCap
      ? clean.sublist(clean.length - aiMemoryCap)
      : clean;
  final p = await SharedPreferences.getInstance();
  await p.setString(_kAiMemory, await encodeAiStore(jsonEncode(capped)));
}

Future<void> addAiMemory(Iterable<String> facts) async {
  try {
    final cur = await loadAiMemory();
    final added = <String>[];
    for (final f in facts) {
      final t = f.trim();
      if (t.isEmpty || cur.contains(t)) continue;
      cur.add(t);
      added.add(t);
    }
    final evicted = <String>[];
    while (cur.length > aiMemoryCap) {
      evicted.add(cur.removeAt(0));
    }
    if (added.isEmpty && evicted.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAiMemory, await encodeAiStore(jsonEncode(cur)));
    for (final t in added) {
      if (cur.contains(t)) {
        await recordAiPendingOp(kind: aiSyncKindFact, key: t, isDelete: false);
      }
    }
    for (final t in evicted) {
      await recordAiPendingOp(kind: aiSyncKindFact, key: t, isDelete: true);
    }
    notifyAiMemoryChanged();
  } catch (e) {
    // best-effort: gagal simpan memori = chat tetap jalan (tanpa memori).
    debugPrint('addAiMemory gagal: $e');
  }
}

Future<void> removeAiMemory(String fact) async {
  try {
    final cur = await loadAiMemory();
    if (cur.remove(fact)) {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kAiMemory, await encodeAiStore(jsonEncode(cur)));
    }
    // Niat hapus selalu dicatat walau item sudah tak ada lokal
    // (mis. baru tertarik dari HP lain): tombstone menyebar.
    await recordAiPendingOp(kind: aiSyncKindFact, key: fact, isDelete: true);
    notifyAiMemoryChanged();
  } catch (e) {
    // best-effort: gagal hapus memori = daftar lama tak berubah.
    debugPrint('removeAiMemory gagal: $e');
  }
}

Future<void> clearAiMemory() async {
  try {
    final cur = await loadAiMemory();
    final p = await SharedPreferences.getInstance();
    await p.remove(_kAiMemory);
    for (final t in cur) {
      await recordAiPendingOp(kind: aiSyncKindFact, key: t, isDelete: true);
    }
    if (cur.isNotEmpty) notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal hapus semua = daftar lama tak berubah.
  }
}

// Ringkasan percakapan penting (Memori.md dalam app): 1-2 kalimat
// per percakapan penting, ditulis otomatis dari blok ```ringkas```
// balasan AI; user bisa ubah/hapus per item dari layar chat.
const _kAiSummary = 'ai_memory_summaries';

Future<List<String>> loadAiSummaries() async {
  try {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString(_kAiSummary);
    if (stored == null || stored.isEmpty) return [];
    // Enkripsi-at-rest (P2-10): dekripsi transparan.
    final raw = await decodeAiStore(stored);
    if (raw == null || raw.isEmpty) return [];
    final d = jsonDecode(raw);
    if (d is! List) return [];
    return [
      for (final e in d.take(aiSummaryCap))
        if (e is String && e.trim().isNotEmpty) e.trim(),
    ];
  } catch (_) {
    // best-effort: ringkasan tak terbaca = chat jalan tanpanya.
    return [];
  }
}

/// Simpan daftar ringkasan apa adanya (hasil gabung sinkron). TIDAK
/// mencatat antrean / memicu sync.
Future<void> saveAiSummariesList(List<String> items) async {
  final clean = <String>[];
  for (final e in items) {
    final t = e.trim();
    if (t.isNotEmpty && !clean.contains(t)) clean.add(t);
  }
  final capped = clean.length > aiSummaryCap
      ? clean.sublist(clean.length - aiSummaryCap)
      : clean;
  final p = await SharedPreferences.getInstance();
  await p.setString(_kAiSummary, await encodeAiStore(jsonEncode(capped)));
}

Future<void> addAiSummary(Iterable<String> items) async {
  try {
    final cur = await loadAiSummaries();
    final added = <String>[];
    for (final f in items) {
      final t = f.trim();
      if (t.isEmpty || cur.contains(t)) continue;
      cur.add(t);
      added.add(t);
    }
    final evicted = <String>[];
    while (cur.length > aiSummaryCap) {
      evicted.add(cur.removeAt(0));
    }
    if (added.isEmpty && evicted.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAiSummary, await encodeAiStore(jsonEncode(cur)));
    for (final t in added) {
      if (cur.contains(t)) {
        await recordAiPendingOp(
          kind: aiSyncKindSummary,
          key: t,
          isDelete: false,
        );
      }
    }
    for (final t in evicted) {
      await recordAiPendingOp(kind: aiSyncKindSummary, key: t, isDelete: true);
    }
    notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal simpan ringkasan = chat tetap jalan.
  }
}

Future<void> updateAiSummary(String oldText, String newText) async {
  try {
    final t = newText.trim();
    if (t.isEmpty || t == oldText) return;
    final cur = await loadAiSummaries();
    final i = cur.indexOf(oldText);
    if (i < 0) return;
    cur[i] = t;
    // Dedupe: teks baru yang sudah ada di posisi lain tak digandakan.
    for (var j = cur.length - 1; j >= 0; j--) {
      if (j != i && cur[j] == t) cur.removeAt(j);
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAiSummary, await encodeAiStore(jsonEncode(cur)));
    await recordAiPendingOp(
      kind: aiSyncKindSummary,
      key: oldText,
      isDelete: true,
    );
    await recordAiPendingOp(kind: aiSyncKindSummary, key: t, isDelete: false);
    notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal ubah ringkasan = teks lama tak berubah.
  }
}

Future<void> removeAiSummary(String item) async {
  try {
    final cur = await loadAiSummaries();
    if (cur.remove(item)) {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kAiSummary, await encodeAiStore(jsonEncode(cur)));
    }
    await recordAiPendingOp(kind: aiSyncKindSummary, key: item, isDelete: true);
    notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal hapus ringkasan = daftar lama tak berubah.
  }
}

Future<void> clearAiSummaries() async {
  try {
    final cur = await loadAiSummaries();
    final p = await SharedPreferences.getInstance();
    await p.remove(_kAiSummary);
    for (final t in cur) {
      await recordAiPendingOp(kind: aiSyncKindSummary, key: t, isDelete: true);
    }
    if (cur.isNotEmpty) notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal hapus semua = daftar lama tak berubah.
  }
}

/// Ubah teks satu fakta ingatan (untuk edit via UI).
Future<void> updateAiMemory(String oldFact, String newFact) async {
  try {
    final t = newFact.trim();
    if (t.isEmpty || t == oldFact) return;
    final cur = await loadAiMemory();
    final i = cur.indexOf(oldFact);
    if (i < 0) return;
    cur[i] = t;
    for (var j = cur.length - 1; j >= 0; j--) {
      if (j != i && cur[j] == t) cur.removeAt(j);
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_kAiMemory, await encodeAiStore(jsonEncode(cur)));
    await recordAiPendingOp(kind: aiSyncKindFact, key: oldFact, isDelete: true);
    await recordAiPendingOp(kind: aiSyncKindFact, key: t, isDelete: false);
    notifyAiMemoryChanged();
  } catch (_) {
    // best-effort: gagal ubah fakta = teks lama tak berubah.
  }
}
