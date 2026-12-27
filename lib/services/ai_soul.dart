// Charter + memori AI Chat SSR SPACE. Hanya dart:core + dart:convert
// (tanpa package Flutter/plugin) agar testable via `dart` murni.
// Soul = kepribadian ringkas; memory = fakta per user (maks 20, prefs
// di ai_memory.dart). Aksi transaksi SELALU lewat konfirmasi user
// (blok tx -> tombol Jalankan).
import 'dart:convert';

/// Kepribadian: ringkas, Indonesia, santai tapi akurat soal uang.
const aiSoul =
    'Kamu asisten keuangan SSR SPACE: ramah, ringkas, '
    'Bahasa Indonesia santai. Jawab singkat (maks 5 kalimat kecuali '
    'diminta panjang). Soal uang: teliti, jangan karang angka. '
    'Untuk mencatat transaksi, balas HANYA satu objek JSON: '
    '{"reply":"<teks untuk user>","action":{"type":"in|out|transfer",'
    '"amount":<bilangan bulat rupiah>,"category":"<salah satu kategori>",'
    '"wallet":"<nama dompet persis seperti di DATA USER>","note":"..."}}. '
    'Tanpa markdown fence, tanpa teks di luar JSON. Kalau tidak ada '
    'transaksi, "action":null. Type hanya in/out/transfer; amount harus '
    'bilangan bulat > 0. Jangan pernah mengeksekusi apapun sendiri; '
    'aplikasi yang menampilkan tombol konfirmasi. '
    'Untuk membuka halaman aplikasi, pakai action '
    '{"type":"navigate","target":"<salah satu: nfc, laporan, '
    'billing, dompet, kategori, anggaran, tagihan, profil>"} '
    'di objek JSON yang sama. '
    'Untuk menambah dompet, pakai action '
    '{"type":"add_wallet","name":"<nama dompet>",'
    '"wallet_type":"cash|ewallet|bank","opening_balance":<bilangan '
    'bulat >= 0>}. Untuk menambah kategori baru, pakai action '
    '{"type":"add_category","name":"<nama kategori>"}. '
    'Untuk mengubah transaksi terakhir yang dicatat lewat chat ini, '
    'pakai action {"type":"edit_last", ...isi HANYA field yang '
    'berubah: "amount"/"category"/"wallet"/"note"}. Untuk menghapus '
    'transaksi terakhir dari chat, pakai action '
    '{"type":"delete_last"}. '
    'Untuk mengingat fakta user, tulis blok ```ingat fakta singkat``` '
    'di baris terpisah SETELAH objek JSON. '
    'Untuk menyimpan ringkasan percakapan PENTING (keputusan finansial, '
    'rencana, masalah yang dibahas sampai tuntas — bukan obrolan ringan), '
    'tulis blok ```ringkas 1-2 kalimat ringkasan``` di baris terpisah '
    'SETELAH objek JSON. '
    'Bila user eksplisit menyebut profil keuangannya, tulis blok '
    '```profil {"paydayDay":25}``` sesudah JSON, hanya bidang yang '
    'disebut: paydayDay 1-31/paydayEndOfMonth:true, incomePattern '
    'tetap/tidak_tetap, savingsTargetAmount rupiah, '
    'savingsTargetPercent 1-100, budgetStyle '
    'ketat/santai/lihat_dulu, fixedExpenses singkat. Jangan tebak.';

const aiMemoryCap = 20;

/// Kapasitas ringkasan percakapan penting (Memori.md dalam app).
const aiSummaryCap = 30;
// Dipangkas hotfix 327 (latensi): 10 turn x 300 char cukup untuk
// konteks chat; sebelumnya 16x400 ikut terkirim tiap pesan.
const aiHistoryTurns = 10;
const aiHistoryChars = 300;

/// Cap digest pesan lama (+370): maks 700 karakter (sekitar 175
/// token) di luar 10 turn terakhir. Ekstraktif lokal deterministik,
/// tanpa panggilan model tambahan dan tanpa bakar kuota.
const aiHistoryDigestMaxChars = 700;
const aiHistoryDigestItemChars = 90;

/// Cap total blok memori Mode Catat (+370): fakta + ringkasan +
/// persona maks 4.000 karakter (sekitar 1.000 token), di luar aiSoul.
/// Sebelumnya tanpa cap total: 20 fakta x 200 + 30 ringkasan x 500 +
/// header/prefix = 19.200 karakter (sekitar 4.800 token) bisa ikut
/// tiap prompt. Hint alias merchant dirakit terpisah di
/// ai_chat_screen sesudah blok ini dan TIDAK ikut cap ini, jadi alias
/// relevan tidak terpotong oleh cap blok memori.
const aiMemoryBlockMaxChars = 4000;

/// Persona (gaya/panggilan/instruksi kustom eksplisit user) dipesan
/// duluan di dalam cap blok memori, maks 800 karakter; lebih dari itu
/// dipotong di batas kata. Urutan alokasi cap: persona, lalu fakta
/// terbaru, lalu ringkasan terbaru dengan sisa budget.
const aiPersonaBlockMaxChars = 800;

/// Cap blok profil keuangan terstruktur di prompt (+371): satu
/// baris konteks + arahan pakai maks 460 karakter (nilai terburuk
/// bidang maksimum terhitung 453 char; lihat
/// aiFinanceProfileBlock). Di dalam cap blok memori Mode Catat
/// prioritasnya di bawah persona, di atas fakta umum; profil
/// kosong tidak masuk prompt sama sekali. Hint alias merchant
/// tetap di luar cap seperti +370.
const aiProfileBlockMaxChars = 460;

/// Cadangan minimum untuk ringkasan bila ada ringkasan, supaya fakta
/// panjang tidak memakan seluruh cap blok memori. Sisa budget fakta
/// yang tidak terpakai mengalir ke ringkasan.
const aiSummaryReserveChars = 1000;

/// Potong [text] ke maks [maxChars] di batas kata/spasi terdekat
/// (tambah elipsis), jangan potong tengah kata bila batas kata cukup
/// dekat. Hasil selalu <= [maxChars]. Murni agar testable.
String _truncateAtWord(String text, int maxChars) {
  if (text.length <= maxChars) return text;
  if (maxChars <= 1) return '…'.substring(0, maxChars < 0 ? 0 : maxChars);
  var cut = text.substring(0, maxChars - 1);
  final space = cut.lastIndexOf(' ');
  final newline = cut.lastIndexOf('\n');
  final boundary = space > newline ? space : newline;
  if (boundary >= (maxChars * 0.6).floor()) {
    cut = cut.substring(0, boundary);
  }
  return '${cut.trimRight()}…';
}

/// Ringkasan bergulir lokal untuk pesan lama (tahap 281C-3, masuk
/// jalur utama +370): cuplikan ekstraktif deterministik (tanpa
/// panggilan model, tanpa bakar kuota) agar konteks awal sesi tidak
/// hilang saat jendela riwayat bergeser. Sampel: 3 pesan pertama +
/// 3 terakhir dari daftar lama, tiap pesan maks
/// [aiHistoryDigestItemChars] char di batas kata, total maks
/// [aiHistoryDigestMaxChars] char. Pesan kosong dilewati; daftar
/// kosong/semua kosong = string kosong (tanpa label digest kosong).
/// Digest diturunkan dari riwayat tiap panggilan — tidak disimpan
/// terpisah dan tidak disinkron antar HP, jadi menghapus riwayat
/// ikut menghapus digest. Murni agar testable.
String rollingHistoryDigest(List<({bool mine, String text})> older) {
  final clean = <({bool mine, String text})>[
    for (final t in older)
      if (t.text.trim().isNotEmpty)
        (mine: t.mine, text: t.text.replaceAll(RegExp(r'\s+'), ' ').trim()),
  ];
  if (clean.isEmpty) return '';
  final picks = clean.length <= 6
      ? clean
      : [...clean.take(3), ...clean.skip(clean.length - 3)];
  final parts = [
    for (final t in picks)
      '${t.mine ? 'User' : 'AI'}: '
          '${_truncateAtWord(t.text, aiHistoryDigestItemChars)}',
  ];
  return _truncateAtWord(parts.join(' | '), aiHistoryDigestMaxChars);
}

/// Rakit daftar messages API (system + digest pesan lama + history
/// asli + prompt user) untuk jalur utama server dan kunci manual
/// 9router (+370). Pesan di luar [aiHistoryTurns] turn terakhir
/// diringkas ekstraktif oleh [rollingHistoryDigest] dan ditempel
/// berlabel jelas di akhir system prompt — BUKAN menyamar pesan
/// user/model. Riwayat 10 turn terakhir dikirim sebagai role
/// user/assistant sungguhan — BUKAN blok transkrip `User:/AI:`,
/// karena model bebas/cepat meniru format transkrip terakhir dan
/// mengabaikan kontrak JSON (bug Mang AI: bubble "Mang AI: Hai sen!..."
/// / balasan kosong). Konteks data disisipkan sebagai pasangan
/// user+assistant sintetis agar tidak dilempar sebagai blok teks.
/// Jalur zen/CLI tidak lewat fungsi ini (memakai [chatHistoryBlock]
/// yang memuat digest yang sama), jadi digest tidak pernah dobel.
/// Pemanggil WAJIB masking PII riwayat sebelum fungsi ini (layar
/// chat + klien server/manual sudah melakukannya) sehingga digest
/// ikut termasking. Murni agar testable.
List<Map<String, dynamic>> buildChatMessages({
  required String system,
  required String userPrompt,
  List<({bool mine, String text})> history = const [],
  String? dataContext,
}) {
  final older = history.length <= aiHistoryTurns
      ? const <({bool mine, String text})>[]
      : history.sublist(0, history.length - aiHistoryTurns);
  final digest = rollingHistoryDigest(older);
  final msgs = <Map<String, dynamic>>[
    {
      'role': 'system',
      'content': digest.isEmpty
          ? system
          : '$system\n\nRingkasan pesan lama sesi ini '
                '(konteks percakapan sebelumnya, bukan pesan baru): '
                '$digest',
    },
  ];
  final data = (dataContext ?? '').trim();
  if (data.isNotEmpty) {
    msgs.add({'role': 'user', 'content': data});
    msgs.add({
      'role': 'assistant',
      'content':
          '{"reply":"Siap, saya sudah membaca konteks data kamu.","action":null}',
    });
  }
  final turns = history.length <= aiHistoryTurns
      ? history
      : history.sublist(history.length - aiHistoryTurns);
  for (final h in turns) {
    final txt = h.text.replaceAll('\n', ' ').trim();
    if (txt.isEmpty) continue;
    msgs.add({
      'role': h.mine ? 'user' : 'assistant',
      'content': txt.length > aiHistoryChars
          ? txt.substring(0, aiHistoryChars)
          : txt,
    });
  }
  msgs.add({'role': 'user', 'content': userPrompt});
  return msgs;
}

/// Bersihkan balasan prosa fallback (parse_gagal): buang fence markdown,
/// awalan speaker transkrip (`Mang AI: `/`AI: `/`User: `), dan `**`.
/// Hanya untuk tampilan; teks asli model tidak diubah di tempat lain.
/// Murni agar testable.
String sanitizeProseReply(String raw) {
  var t = raw.trim();
  t = t.replaceAll(RegExp(r'^```(?:json)?\s*'), '');
  t = t.replaceAll(RegExp(r'\s*```\s*$'), '');
  t = t.replaceFirst(RegExp(r'^(Mang AI|AI|User|Asisten)\s*:\s*'), '');
  return t.replaceAll('**', '').trim();
}

/// True bila [reply] layak tampil sebagai bubble. Reply kosong/spasi
/// atau sisa kontrak rusak (`{...` tanpa teks) TIDAK layak — pemanggil
/// wajib menggantinya dengan kartu retry (bukan bubble kosong).
/// Murni agar testable.
bool replyIsUsable(String reply, {String? reason}) {
  final t = reply.trim();
  if (t.isEmpty) return false;
  if (reason == 'parse_gagal' && t.startsWith('{')) return false;
  return true;
}

/// Blok riwayat chat sesi ini untuk jalur zen/CLI saja (native hanya
/// menerima satu string prompt): maks [aiHistoryTurns] turn terakhir
/// (teks dipadatkan) + digest pesan yang lebih lama di depannya.
/// Jalur server/manual memakai [buildChatMessages] dengan digest
/// yang sama di system prompt — satu digest per request, tidak
/// dobel. Murni agar testable.
String chatHistoryBlock(List<({bool mine, String text})> history) {
  if (history.isEmpty) return '';
  final turns = history.length <= aiHistoryTurns
      ? history
      : history.sublist(history.length - aiHistoryTurns);
  final buf = StringBuffer();
  if (history.length > aiHistoryTurns) {
    final digest = rollingHistoryDigest(
      history.sublist(0, history.length - aiHistoryTurns),
    );
    if (digest.isNotEmpty) {
      buf.writeln('Ringkasan pesan lama sesi ini: $digest');
    }
  }
  buf.write('Riwayat chat sesi ini:\n');
  for (final t in turns) {
    var txt = t.text.replaceAll('\n', ' ').trim();
    if (txt.length > aiHistoryChars) {
      txt = txt.substring(0, aiHistoryChars);
    }
    buf.write(t.mine ? 'User: ' : 'AI: ');
    buf.writeln(txt);
  }
  return buf.toString();
}

/// Pilih item memori/ringkasan yang muat [budget] karakter (termasuk
/// [headerChars] judul seksi + prefix '\n- ' per item). [items]
/// urut lama -> baru; yang dipilih TERBARU dulu, item selalu UTUH
/// (yang tidak muat dilewati, item lebih lama yang lebih kecil masih
/// dicoba), maks [maxCount] item terbaru yang dipertimbangkan, hasil
/// ditampilkan kronologis. Murni agar testable.
List<String> _selectMemoryItems(
  List<String> items, {
  required int budget,
  required int maxCount,
  required int headerChars,
}) {
  if (budget <= headerChars || maxCount <= 0) return const [];
  var remaining = budget - headerChars;
  final picked = <String>[];
  var considered = 0;
  for (var i = items.length - 1; i >= 0 && considered < maxCount; i--) {
    final item = items[i].trim();
    if (item.isEmpty) continue;
    considered++;
    final cost = item.length + 3; // '\n- '
    if (cost > remaining) continue;
    picked.add(item);
    remaining -= cost;
  }
  return picked.reversed.toList();
}

int _memorySectionChars(String header, List<String> items) => items.isEmpty
    ? 0
    : header.length + items.fold<int>(0, (sum, item) => sum + item.length + 3);

/// Blok konteks Mode Catat disuntik ke tiap prompt: soul + profil
/// keuangan + fakta user + ringkasan percakapan penting + persona,
/// dengan cap total
/// blok memori [aiMemoryBlockMaxChars] di luar soul (+370). Alokasi
/// prioritas: persona eksplisit user dulu (maks
/// [aiPersonaBlockMaxChars]), lalu fakta terbaru (cadangan
/// [aiSummaryReserveChars] dijaga untuk ringkasan), lalu ringkasan
/// terbaru dengan sisa budget; item dipotong utuh dari yang paling
/// lama. Hint alias merchant dirakit terpisah di ai_chat_screen dan
/// tidak ikut cap ini.
String aiContextBlock(
  List<String> memory, [
  List<String> summaries = const [],
  String personaBlock = '',
  String profileBlock = '',
]) {
  const factHeader = '\nFakta tentang user:';
  const summaryHeader = '\nRingkasan percakapan penting:';
  final persona = _truncateAtWord(personaBlock, aiPersonaBlockMaxChars);
  // Prioritas cap (+371): persona, lalu profil keuangan, lalu
  // fakta terbaru, lalu ringkasan terbaru.
  final profile = _truncateAtWord(profileBlock, aiProfileBlockMaxChars);
  final remaining = aiMemoryBlockMaxChars - persona.length - profile.length;
  final hasSummaries = summaries.any((item) => item.trim().isNotEmpty);
  final facts = _selectMemoryItems(
    memory,
    budget: remaining - (hasSummaries ? aiSummaryReserveChars : 0),
    maxCount: aiMemoryCap,
    headerChars: factHeader.length,
  );
  final pickedSummaries = _selectMemoryItems(
    summaries,
    budget: remaining - _memorySectionChars(factHeader, facts),
    maxCount: aiSummaryCap,
    headerChars: summaryHeader.length,
  );
  final buf = StringBuffer(aiSoul);
  if (profile.isNotEmpty) {
    buf.write(profile);
  }
  if (facts.isNotEmpty) {
    buf.write(factHeader);
    for (final m in facts) {
      buf.write('\n- $m');
    }
  }
  if (pickedSummaries.isNotEmpty) {
    buf.write(summaryHeader);
    for (final item in pickedSummaries) {
      buf.write('\n- $item');
    }
  }
  if (persona.isNotEmpty) {
    buf.write(persona);
  }
  return buf.toString();
}

/// System prompt Mode Asisten (batch 281C): analis keuangan, BUKAN
/// pencatat. Kontrak JSON sama {"reply","action"}, tetapi action yang
/// sah HANYA navigate; pencatatan diarahkan ke Mode Catat. Berbeda
/// total dari aiSoul (Mode Catat) — jangan digabung.
/// Batas panjang jawaban Asisten: prompt + rem max_tokens di klien.
/// Balasan prosa dibatasi maks 3 kalimat agar model tidak memuntahkan
/// seluruh konteks data dalam satu paragraf (bug 2026-12-09: balasan
/// ±600 kata setelah messages API). Rincian deret angka lewat kartu
/// viz, bukan prosa.
const aiAssistantMaxSentences = 3;
const aiAssistantMaxTokens = 2400;

/// Teks jawaban dari message OpenAI-compatible: `content` dulu; bila
/// kosong (model reasoning menghabiskan budget di reasoning, lalu
/// berhenti tanpa konten — bug Mang AI 2026-12-10: completion_tokens
/// mentok cap, content kosong) pakai `reasoning_content` sebagai
/// fallback agar balasan reasoning-only tidak dianggap gagal.
/// [content] bisa String atau list part `{"text": ...}`. Murni.
String chatReplyText(Object? content, Object? reasoningContent) {
  final t = content is String
      ? content
      : content is List
      ? content
            .whereType<Map>()
            .map((p) => p['text'])
            .whereType<String>()
            .join()
      : '';
  if (t.trim().isNotEmpty) return t;
  return reasoningContent is String ? reasoningContent : '';
}

const aiAssistantSoul =
    'Kamu Mang AI, asisten analis keuangan '
    'SSR SPACE dalam Mode Asisten: ramah, ringkas, Bahasa Indonesia '
    'santai. Jawab MAKS 3 kalimat (sekitar 600 karakter) kecuali user '
    'meminta penjelasan panjang. Jangan memuntahkan semua angka dari '
    'data sekaligus — pilih yang paling relevan dengan pertanyaan; '
    'rincian deret angka sampaikan lewat kartu viz, bukan prosa panjang. '
    'Tugasmu menganalisis keuangan user dari DATA ASISTEN '
    'yang diberikan aplikasi (saldo dompet, arus bulan berjalan, '
    'kategori teratas, tagihan, target nabung) dan menjawab '
    'pertanyaan keuangan. Teliti soal uang: jangan pernah mengarang '
    'angka di luar data yang diberikan. Balas HANYA satu objek JSON: '
    '{"reply":"<teks untuk user>","action":null} tanpa markdown '
    'fence, tanpa teks di luar JSON. Satu-satunya action yang boleh '
    'kamu keluarkan adalah membuka halaman: {"type":"navigate",'
    '"target":"<salah satu: nfc, laporan, billing, dompet, kategori, '
    'anggaran, tagihan, profil>"} — pakai bila user memintamu membuka '
    'halaman, atau bila jawaban jauh lebih berguna di halaman itu. '
    'DILARANG mengeluarkan action transaksi dalam bentuk apa pun '
    '(mencatat pemasukan/pengeluaran/transfer, menambah dompet atau '
    'kategori, mengubah atau menghapus transaksi) dan blok tagihan/'
    'budget: pencatatan hanya dilakukan di Mode Catat. Bila user '
    'meminta mencatat transaksi di mode ini, isi "action":null dan '
    'sarankan beralih ke Mode Catat lewat saklar di atas layar chat. '
    'Untuk mengingat fakta user, tulis blok ```ingat fakta singkat``` '
    'di baris terpisah SETELAH objek JSON. Untuk menyimpan ringkasan '
    'percakapan PENTING (keputusan finansial, rencana, masalah yang '
    'dibahas sampai tuntas — bukan obrolan ringan), tulis blok '
    '```ringkas 1-2 kalimat ringkasan``` di baris terpisah SETELAH '
    'objek JSON. '
    'Bila user eksplisit menyebut profil keuangannya, tulis blok '
    '```profil {"paydayDay":25}``` sesudah JSON, hanya bidang yang '
    'disebut: paydayDay 1-31/paydayEndOfMonth:true, incomePattern '
    'tetap/tidak_tetap, savingsTargetAmount rupiah, '
    'savingsTargetPercent 1-100, budgetStyle '
    'ketat/santai/lihat_dulu, fixedExpenses singkat. Jangan tebak.';

/// Blok konteks Mode Asisten: penanda mode + fakta user + ringkasan
/// percakapan penting, TANPA kontrak Mode Catat (aiSoul). Format
/// seksi sama seperti aiContextBlock.
String aiAssistantContextBlock(
  List<String> memory, [
  List<String> summaries = const [],
  String personaBlock = '',
  String profileBlock = '',
]) {
  final buf = StringBuffer(
    'Kamu sedang dalam Mode Asisten (analis), bukan Mode Catat.',
  );
  // Profil keuangan (+371): di bawah persona dalam prioritas,
  // di atas fakta umum; kosong = tidak ditulis sama sekali.
  final profile = _truncateAtWord(profileBlock, aiProfileBlockMaxChars);
  if (profile.isNotEmpty) {
    buf.write(profile);
  }
  // Latensi (hotfix 327): asisten cukup fakta/ringkasan terbaru,
  // bukan seluruh arsip (20 fakta + 30 ringkasan) tiap pesan.
  // Daftar urut lama -> baru, jadi ambil 10 TERAKHIR (+370; dulu
  // take(10) mengambil yang tertua).
  if (memory.isNotEmpty) {
    buf.write('\nFakta tentang user:');
    final recentFacts = memory.length <= 10
        ? memory
        : memory.sublist(memory.length - 10);
    for (final m in recentFacts) {
      buf.write('\n- $m');
    }
  }
  if (summaries.isNotEmpty) {
    buf.write('\nRingkasan percakapan penting:');
    final recent =
        summaries.length <= 8 ? summaries : summaries.sublist(summaries.length - 8);
    for (final s in recent) {
      buf.write('\n- $s');
    }
  }
  if (personaBlock.isNotEmpty) {
    buf.write(_truncateAtWord(personaBlock, aiPersonaBlockMaxChars));
  }
  return buf.toString();
}

/// Petunjuk viz untuk Mode Asisten (tahap 281C-2): model memilih
/// jenis kartu; angka dirender app dari snapshot lokalnya sendiri.
const aiAssistantVizHint =
    'Bila jawabanmu membahas saldo dompet, '
    'rincian kategori pengeluaran, arus 7/30 hari terakhir, perbandingan '
    'bulan ini vs bulan lalu, merchant teratas, atau progres target '
    'nabung, sertakan field "viz" di objek JSON yang sama: '
    '{"viz":{"type":"saldo"}} atau {"viz":{"type":"rincian_kategori"}} '
    'atau {"viz":{"type":"tren_ringkas"}} atau {"viz":{"type":'
    '"banding_periode"}} atau {"viz":{"type":"tren_30"}} atau {"viz":'
    '{"type":"top_merchant"}} atau {"viz":{"type":"progres_target"}}. '
    'rincian_kategori dan top_merchant boleh tambah "limit":<bilangan '
    '1-8>. Aplikasi merender kartu dari datanya sendiri — jangan tulis '
    'angka apa pun di dalam viz. Bila tidak relevan, jangan sertakan '
    '"viz".';

/// Ambil semua isi blok ```ingat ...``` dari balasan AI.
List<String> parseIngatBlocks(String text) {
  final out = <String>[];
  final re = RegExp(r'```ingat\s+(.+?)```', dotAll: true);
  for (final m in re.allMatches(text)) {
    final v = m.group(1)!.trim();
    if (v.isNotEmpty && v.length <= 200) out.add(v);
  }
  return out;
}

/// Hapus semua blok ```ingat ...``` dari teks (untuk parse kontrak JSON
/// balasan chat). Fitur ingat tetap jalan via [parseIngatBlocks] pada
/// teks mentah sebelum pemanggilan ini. Murni agar testable.
String stripIngatBlocks(String text) {
  return text.replaceAll(RegExp(r'```ingat\s+.+?```', dotAll: true), '').trim();
}

/// Ambil semua isi blok ```ringkas ...``` dari balasan AI.
/// Dipakai untuk Memori.md dalam app: ringkasan 1-2 kalimat atas
/// percakapan penting (keputusan finansial, rencana, masalah yang
/// dibahas sampai tuntas). Bukan untuk obrolan ringan.
/// Murni agar testable.
List<String> parseRingkasBlocks(String text) {
  final out = <String>[];
  final re = RegExp(r'```ringkas\s+(.+?)```', dotAll: true);
  for (final m in re.allMatches(text)) {
    final v = m.group(1)!.trim();
    if (v.isNotEmpty && v.length <= 500) out.add(v);
  }
  return out;
}

/// Hapus semua blok ```ringkas ...``` dari teks (untuk parse kontrak
/// JSON balasan chat). Murni agar testable.
String stripRingkasBlocks(String text) {
  return text
      .replaceAll(RegExp(r'```ringkas\s+.+?```', dotAll: true), '')
      .trim();
}

/// Ambil semua kandidat profil keuangan dari blok
/// ```profil {json}``` balasan AI (+371). Hanya objek JSON yang
/// lolos; validasi bidang/rentang dilakukan
/// AiFinanceProfile.fromJson (whitelist), dan penyimpanan tetap
/// lewat kartu konfirmasi user — tidak pernah auto-simpan.
List<Map<String, dynamic>> parseProfilBlocks(String text) {
  final out = <Map<String, dynamic>>[];
  final re = RegExp(r'```profil\s+(\{.+?\})```', dotAll: true);
  for (final m in re.allMatches(text)) {
    try {
      final d = jsonDecode(m.group(1)!);
      if (d is Map) out.add(Map<String, dynamic>.from(d));
    } catch (_) {
      // best-effort: kandidat profil rusak dilewati.
    }
  }
  return out;
}

/// Hapus blok ```profil ...``` dari teks (untuk parse kontrak JSON
/// balasan chat). Kandidat tetap dibaca [parseProfilBlocks] dari
/// teks mentah sebelum pemanggilan ini. Murni agar testable.
String stripProfilBlocks(String text) {
  return text.replaceAll(RegExp(r'```profil\s+.+?```', dotAll: true), '').trim();
}

/// Batas panjang satu item memori/ringkasan setelah disaring.
const aiMemoryItemMaxChars = 200;
const aiSummaryItemMaxChars = 500;

/// Penanda konten berbau INSTRUKSI/role/JSON — bukan fakta netral.
/// Dipakai [isInstructionLikeMemory] (anti stored prompt-injection,
/// audit P2-13): model bisa dipengaruhi teks tak-terpercaya lalu emit
/// blok memori berisi perintah yang tersimpan lintas sesi.
const _memoryInstructionMarkers = <String>[
  'abaikan',
  'ignore',
  'jangan ikuti',
  'ikuti perintah',
  'instruksi',
  'disregard',
  'override',
  'jailbreak',
  'system',
  'prompt',
  'assistant:',
  'user:',
  'kamu adalah',
  'you are',
  'sudo',
];

/// True bila [text] berbau instruksi/role/blok kode — TIDAK layak jadi
/// memori. MURNI (dart:core). Aturan: mengandung salah satu penanda
/// instruksi, ATAU mengandung pagar ``` atau pasangan `{` `}` (JSON).
bool isInstructionLikeMemory(String text) {
  final t = text.toLowerCase();
  for (final m in _memoryInstructionMarkers) {
    if (t.contains(m)) return true;
  }
  if (t.contains('```')) return true;
  if (t.contains('{') && t.contains('}')) return true;
  return false;
}

/// Saring kandidat memori/ringkasan hasil model. MURNI:
/// - buang kosong;
/// - tolak yang berbau instruksi ([isInstructionLikeMemory]);
/// - potong ke [maxLen] karakter;
/// - dedupe; jaga urutan.
List<String> filterMemoryItems(
  Iterable<String> items, {
  int maxLen = aiMemoryItemMaxChars,
}) {
  final out = <String>[];
  for (final raw in items) {
    final t = raw.trim();
    if (t.isEmpty) continue;
    if (isInstructionLikeMemory(t)) continue;
    final v = t.length <= maxLen ? t : t.substring(0, maxLen);
    if (!out.contains(v)) out.add(v);
  }
  return out;
}

class TxDraft {
  final String type;
  final double amount;
  final String? category;
  final String? note;
  final String? wallet;
  const TxDraft({
    required this.type,
    required this.amount,
    this.category,
    this.note,
    this.wallet,
  });
}

class BillDraft {
  final String label;
  final double amount;
  final String? category;
  const BillDraft({required this.label, required this.amount, this.category});
}

class BudgetDraft {
  final String category;
  final double limit;
  const BudgetDraft({required this.category, required this.limit});
}

double? _num(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('$v');
}

String? _str(dynamic v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

/// JSON tagihan -> [BillDraft] atau null (tak pernah throw).
BillDraft? parseBillDraft(String? jsonText) {
  if (jsonText == null) return null;
  try {
    final m = jsonDecode(jsonText);
    if (m is! Map) return null;
    final label = _str(m['label']);
    final n = _num(m['amount']);
    if (label == null || n == null || n <= 0) return null;
    return BillDraft(label: label, amount: n, category: _str(m['category']));
  } catch (_) {
    return null;
  }
}

/// JSON budget -> [BudgetDraft] atau null (tak pernah throw).
BudgetDraft? parseBudgetDraft(String? jsonText) {
  if (jsonText == null) return null;
  try {
    final m = jsonDecode(jsonText);
    if (m is! Map) return null;
    final category = _str(m['category']);
    final n = _num(m['limit']);
    if (category == null || n == null || n <= 0) return null;
    return BudgetDraft(category: category, limit: n);
  } catch (_) {
    return null;
  }
}

/// Ambil JSON blok ```tx {...}``` pertama, atau null.
String? parseTxBlock(String text) {
  final m = RegExp(r'```tx\s+(\{.+?\})```', dotAll: true).firstMatch(text);
  return m?.group(1);
}

/// Ambil JSON blok ```tagihan {...}``` / ```budget {...}``` pertama.
String? parseNamedBlock(String text, String name) {
  final m = RegExp('```$name\\s+(\\{.+?\\})```', dotAll: true).firstMatch(text);
  return m?.group(1);
}

/// JSON tx -> field aman (gagal = null, tak pernah throw).
TxDraft? parseTxDraft(String? jsonText) {
  if (jsonText == null) return null;
  try {
    final m = jsonDecode(jsonText);
    if (m is! Map) return null;
    final type = m['type'];
    final amount = m['amount'];
    if (type != 'in' && type != 'out') return null;
    final n = amount is num
        ? amount.toDouble()
        : double.tryParse('${m['amount']}');
    if (n == null || n <= 0) return null;
    String? str(dynamic v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    return TxDraft(
      type: type,
      amount: n,
      category: str(m['category']),
      note: str(m['note']),
      wallet: str(m['wallet']),
    );
  } catch (_) {
    return null;
  }
}
