import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:ssr_space/services/ai_context.dart';
import 'package:ssr_space/services/ai_assistant_context.dart';
import 'package:ssr_space/services/error_reporter.dart';
import 'package:ssr_space/services/ai_assistant_state.dart';
import 'package:ssr_space/services/ai_entry_badges.dart';
import 'package:ssr_space/screens/lainnya/ai_assistant_settings_screen.dart';
import 'package:ssr_space/services/ai_correction.dart';
import 'package:ssr_space/services/ai_assistant_feedback.dart';
import 'package:ssr_space/services/ai_memory.dart';
import 'package:ssr_space/services/ai_memory_sync.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/ai_parse_rules.dart';
import 'package:ssr_space/services/ai_pii.dart';
import 'package:ssr_space/services/ai_finance_profile.dart';
import 'package:ssr_space/services/ai_persona.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/ai_prefs_crypto.dart';
import 'package:ssr_space/services/ai_chat_parse.dart';
import 'package:ssr_space/services/ai_soul.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/budget_service.dart';
import 'package:ssr_space/services/plan_limits.dart';
import 'package:ssr_space/services/quick_input_parse.dart';
import 'package:ssr_space/services/recurring_bills.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/services/transaction_service.dart';
import 'package:ssr_space/services/tx_input_logic.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/services/ai_zen_client.dart';
import 'package:ssr_space/services/ai_quota.dart';
import 'package:ssr_space/services/firebase_ai_parser.dart';
import 'package:ssr_space/screens/budget/budgets_screen.dart';
import 'package:ssr_space/screens/dompet/wallets_screen.dart';
import 'package:ssr_space/screens/lainnya/billing_screen.dart';
import 'package:ssr_space/screens/lainnya/categories_screen.dart';
import 'package:ssr_space/screens/lainnya/nfc_cards_screen.dart';
import 'package:ssr_space/screens/lainnya/recurring_bills_screen.dart';
import 'package:ssr_space/screens/lainnya/settings_screen.dart';
import 'package:ssr_space/screens/laporan/reports_screen.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/ai_energy.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';
import 'package:ssr_space/widgets/typewriter_text.dart';
import 'package:ssr_space/widgets/ai_viz_card.dart';
import 'package:ssr_space/widgets/nav_tile.dart';

/// Room chat AI: tanya apa saja (+ lampiran gambar), jawab via provider
/// aktif. Riwayat chat tersimpan di HP sampai user menghapusnya via
/// menu "Mulai percakapan baru". Fakta ```ingat``` + ringkasan
/// ```ringkas``` tersimpan otomatis ke Memori AI (bisa diubah user);
/// aksi ```tx``` tampil kartu [Jalankan] -> form prefill (user simpan).
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _ChatMsg {
  final bool mine;
  final String text;
  final String? provider;
  final bool isError;
  final List<int>? image;
  final TxDraft? action;
  final BillDraft? billAction;
  final BudgetDraft? budgetAction;
  /// Aksi ditolak validasi tapi reply janji konfirmasi -> kartu perbaikan.
  final PendingChatAction? pendingAction;

  /// Perintah non-transaksi tervalidasi (navigate dst., batch 281).
  final Map<String, dynamic>? command;

  /// Mode asal pesan: 'catat' | 'asisten' (batch 281C). Riwayat dan
  /// konteks yang dikirim ke model dipisah per mode.
  final String mode;

  /// Blok viz tervalidasi dari model (Mode Asisten, tahap 281C-2).
  final Map<String, dynamic>? viz;

  /// Snapshot lokal saat pesan dibuat: sumber angka kartu viz.
  final AssistantSnapshot? vizData;

  /// Rating umpan balik user (batch 285 tahap B): 0 = belum dinilai,
  /// 1 = membantu (thumbs up), -1 = kurang membantu (thumbs down).
  final int rating;

  /// State bernama Mode Asisten untuk pesan error (batch 285 tahap D):
  /// 'kuota_habis' | 'rate_limited' | 'jaringan' |
  /// 'server_tidak_tersedia'. Null = bukan error ber-state.
  final String? stateKind;

  /// Detail error teknis (HTTP status + pesan provider, tanpa isi
  /// pesan user) untuk kartu state — perbaikan bug no-respons
  /// 2026-12-09 (kartu generik menelan penyebab asli). Diarsipkan.
  final String? errorDetail;

  /// Kandidat memori/ringkasan dari balasan model yang MENUNGGU
  /// konfirmasi user (audit P2-13) — tak pernah disimpan otomatis.
  /// Kosong = tak ada tawaran. Tidak diarsipkan (ephemeral sesi ini).
  final List<String> memFacts;
  final List<String> memSummaries;

  /// Kandidat profil keuangan dari blok ```profil``` balasan model
  /// (+371) yang MENUNGGU konfirmasi user — tidak auto-simpan,
  /// tidak menimpa diam-diam. [profileDiff] = bidang yang berubah
  /// (lama -> baru) untuk kartu konfirmasi. Ephemeral sesi ini.
  final AiFinanceProfile? profilePatch;
  final List<({String field, String? oldValue, String newValue})>
  profileDiff;
  const _ChatMsg({
    required this.mine,
    required this.text,
    this.provider,
    this.isError = false,
    this.image,
    this.action,
    this.billAction,
    this.budgetAction,
    this.pendingAction,
    this.command,
    this.mode = 'catat',
    this.viz,
    this.vizData,
    this.rating = 0,
    this.stateKind,
    this.errorDetail,
    this.memFacts = const [],
    this.memSummaries = const [],
    this.profilePatch,
    this.profileDiff = const [],
  });

  bool get hasAction =>
      action != null || billAction != null || budgetAction != null;

  bool get hasPendingMemory =>
      memFacts.isNotEmpty || memSummaries.isNotEmpty;

  bool get hasPendingProfile => profilePatch != null && profileDiff.isNotEmpty;

  /// Salinan tanpa tawaran profil (setelah disimpan/dibuang).
  _ChatMsg clearProfile() => _ChatMsg(
        mine: mine,
        text: text,
        provider: provider,
        isError: isError,
        image: image,
        action: action,
        billAction: billAction,
        budgetAction: budgetAction,
        pendingAction: pendingAction,
        command: command,
        mode: mode,
        viz: viz,
        vizData: vizData,
        rating: rating,
        stateKind: stateKind,
        errorDetail: errorDetail,
        memFacts: memFacts,
        memSummaries: memSummaries,
      );

  /// Salinan tanpa tawaran memori (setelah disimpan/dibuang).
  _ChatMsg clearMemory() => _ChatMsg(
        mine: mine,
        text: text,
        provider: provider,
        isError: isError,
        image: image,
        action: action,
        billAction: billAction,
        budgetAction: budgetAction,
        pendingAction: pendingAction,
        command: command,
        mode: mode,
        viz: viz,
        vizData: vizData,
        rating: rating,
        stateKind: stateKind,
        errorDetail: errorDetail,
        profilePatch: profilePatch,
        profileDiff: profileDiff,
      );

  /// Salinan dengan rating umpan balik baru (field lain tetap).
  _ChatMsg withRating(int r) => _ChatMsg(
        mine: mine,
        text: text,
        provider: provider,
        isError: isError,
        image: image,
        action: action,
        billAction: billAction,
        budgetAction: budgetAction,
        pendingAction: pendingAction,
        command: command,
        mode: mode,
        viz: viz,
        vizData: vizData,
        rating: r,
        stateKind: stateKind,
        errorDetail: errorDetail,
        memFacts: memFacts,
        memSummaries: memSummaries,
        profilePatch: profilePatch,
        profileDiff: profileDiff,
      );
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _items = <_ChatMsg>[];
  final _c = TextEditingController();
  final _scroll = ScrollController();
  final _promptFocus = FocusNode();
  bool _promptFocused = false;
  bool _sending = false;

  /// True saat jalur 9router pindah ke model cadangan (hotfix 328):
  /// bubble typing jujur bilang sedang nyoba model lain.
  bool _tryingOtherModel = false;
  List<int>? _pendingImage;
  String? _pendingMime;
  String _lastUserText = '';
  String _dataCtx = '';

  /// Mode chat aktif: 'catat' (parser transaksi, perilaku asli) atau
  /// 'asisten' (analis ala SSR, batch 281C).
  String _mode = 'catat';
  static const _kMode = 'ai_chat_mode';

  /// Pesan yang tampil & jadi konteks: hanya mode aktif.
  List<_ChatMsg> get _visibleItems =>
      [for (final m in _items) if (m.mode == _mode) m];

  Future<void> _loadMode() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getString(_kMode) == 'asisten' && mounted) {
        setState(() => _mode = 'asisten');
      }
    } catch (_) {}
  }

  void _setMode(String m) {
    if (m == _mode || _sending) return;
    setState(() => _mode = m);
    if (m == 'asisten') unawaited(_refreshQuotaChip());
    unawaited(() async {
      try {
        final p = await SharedPreferences.getInstance();
        await p.setString(_kMode, m);
      } catch (_) {}
    }());
    _toBottom();
  }

  /// Transaksi terakhir yang berhasil dicatat lewat chat pada sesi ini
  /// (referensi untuk action edit_last/delete_last, batch 281).
  SaasTransaction? _lastChatTx;
  int _animFrom = 0;

  /// Balasan Asisten terbaru sesi ini yang dirender progresif ala
  /// mesin tik (batch 285 tahap A). Null = tidak ada animasi berjalan.
  _ChatMsg? _freshReply;

  /// Label chip sisa kuota AI di header Mode Asisten (batch 285 tahap D).
  /// Null = chip disembunyikan (fail-open).
  String? _quotaChip;

  /// Kunci prefs arsip riwayat chat (teks saja, maks 50 pesan terakhir).
  /// Session TIDAK dihapus saat keluar room; hanya dihapus lewat menu
  /// "Mulai percakapan baru".
  static const _kSession = 'ai_chat_session';
  static const _kSessionCap = 50;

  /// Simpan riwayat chat (teks saja) ke prefs. Kartu aksi tidak
  /// dipulihkan (arsip teks percakapan saja). Tanpa simpan otomatis
  /// ke database transaksi — ini arsip lokal percakapan.
  Future<void> _saveSession() async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = _items.take(_kSessionCap).map((m) => {
            'mine': m.mine,
            'text': m.text,
            'provider': m.provider,
            'err': m.isError,
            'mode': m.mode,
            'rating': m.rating,
            'state': m.stateKind,
            'errDetail': m.errorDetail,
          }).toList();
      await p.setString(_kSession, await encodeAiStore(jsonEncode(list)));
    } catch (_) {}
  }

  /// Pulihkan riwayat chat terakhir saat room dibuka.
  Future<void> _loadSession() async {
    try {
      final p = await SharedPreferences.getInstance();
      final stored = p.getString(_kSession);
      if (stored == null || stored.isEmpty) return;
      // Enkripsi-at-rest (P2-10): dekripsi transparan; arsip lama
      // (plaintext tanpa marker) tetap terbaca.
      final raw = await decodeAiStore(stored);
      if (raw == null || raw.isEmpty) return;
      final d = jsonDecode(raw);
      if (d is! List) return;
      final restored = <_ChatMsg>[];
      for (final e in d.take(_kSessionCap)) {
        if (e is! Map) continue;
        final t = e['text'];
        if (t is! String || t.isEmpty) continue;
        restored.add(_ChatMsg(
          mine: e['mine'] == true,
          text: t,
          provider: e['provider'] as String?,
          isError: e['err'] == true,
          mode: (e['mode'] as String?) ?? 'catat',
          rating: (e['rating'] as num?)?.toInt() ?? 0,
          stateKind: e['state'] as String?,
          errorDetail: e['errDetail'] as String?,
        ));
      }
      if (restored.isNotEmpty && mounted) {
        setState(() => _items.addAll(restored));
        _toBottom();
      }
    } catch (_) {}
  }

  /// Hapus arsip riwayat chat (dipanggil dari "Mulai percakapan baru").
  Future<void> _clearSession() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_kSession);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _promptFocus.addListener(() {
      if (mounted && _promptFocused != _promptFocus.hasFocus) {
        setState(() => _promptFocused = _promptFocus.hasFocus);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAskData());
    // Flush antrean feedback yang tertunda (best-effort, senyap).
    unawaited(syncAssistantFeedback());
    // Tarik memori Mang AI terbaru dari HP lain (+369, senyap).
    unawaited(syncAiMemory());
    // Pulihkan riwayat chat terakhir (tidak dihapus saat keluar room).
    _loadSession();
    _loadMode();
  }

  /// Izin akses data sekali (awal penggunaan): ya = AI baca snapshot
  /// data; tidak = chat polos. Pilihan tersimpan.
  Future<void> _maybeAskData() async {
    if (!mounted) return;
    bool? choice;
    try {
      choice = await aiDataChoice();
    } catch (_) {
      return;
    }
    if (!mounted || choice != null) {
      if (choice == true) _dataCtx = await buildAiDataContext();
      return;
    }
    final allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ai_data_t')),
        content: Text(tr('ai_data_s')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('ai_deny')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('ai_allow')),
          ),
        ],
      ),
    );
    await setAiDataChoice(allow == true);
    if (!mounted) return;
    if (allow == true) _dataCtx = await buildAiDataContext();
  }

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    _promptFocus.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// Pesan error sesuai penyebab nyata (jangan semua "sibuk").
  /// Detail dari native tak memuat kunci/data user (mask di hulu).
  String _friendly(AiFailure e) {
    if (e.code == 'quota') return quotaWaitLine(e.detail);
    final d = e.detail ?? '';
    if (d.startsWith('[Gambar]')) return d;
    final low = d.toLowerCase();
    // Pesan server yang sudah utuh untuk user (kuota habis dari Edge
    // Function / sesi berakhir): tampilkan apa adanya.
    if (low.contains('kuota mang ai bulan ini sudah habis') ||
        low.contains('kuota ai bulan ini habis') ||
        low.contains('sesi login berakhir')) {
      return d.replaceFirst('[AI] ', '');
    }
    // 9router lokal (provider default): pesan sudah spesifik untuk user
    // (key belum diisi / ditolak / host tak terjangkau) — tampilkan apa
    // adanya, jangan disamarkan jadi 'key salah' atau 'server sibuk'.
    if (d.contains('[9router]')) {
      return d.replaceFirst('[9router] ', '');
    }
    // Server Mang AI bermasalah / gateway tak terjangkau.
    if (low.contains('ai gateway') ||
        low.contains('ai_upstream') ||
        low.contains('server ai') ||
        low.contains('opencode serve') ||
        low.contains('connection refused') ||
        low.contains('failed to connect') ||
        low.contains('127.0.0.1') ||
        low.contains('localhost')) {
      return tr('ai_err_server');
    }
    // Timeout (Dart) maupun timeout native.
    if (e.code == 'timeout' || low.contains('timeout')) {
      return tr('ai_err_timeout');
    }
    if (e.code == 'denied') return tr('ai_key_invalid');
    // Respons kosong / tak valid dari model.
    if (low.contains('response kosong') ||
        low.contains('tidak mengembalikan teks')) {
      return tr('ai_err_bad_response');
    }
    // Limit provider.
    if (low.contains('limit terlampaui')) {
      return tr('ai_err_rate_limit');
    }
    if (e.code == 'empty') return tr('ai_fail');
    // Error server lain (gateway/upstream) -> pesan server generik.
    if (e.code == 'server') return tr('ai_err_server');
    // Selain itu: model benar-benar sibuk.
    return tr('ai_busy');
  }

  Future<void> _pickImage() async {
    try {
      final shot = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600, // NICE-TO-HAVE #N8: batasi tinggi juga (anti OOM foto portrait)
        imageQuality: 85,
      );
      if (shot == null || !mounted) return;
      final bytes = await File(shot.path).readAsBytes();
      if (!mounted || bytes.isEmpty) return;
      setState(() {
        _pendingImage = bytes;
        _pendingMime = shot.path.toLowerCase().endsWith('.png')
            ? 'image/png'
            : 'image/jpeg';
      });
    } catch (_) {}
  }

  Future<void> _send([String? retryText]) async {
    final text = (retryText ?? _c.text).trim();
    final img = retryText != null ? null : _pendingImage;
    final mime = retryText != null ? null : _pendingMime;
    if ((text.isEmpty && img == null) || _sending) return;
    _lastUserText = text;
    // Gate kuota AI (entitlement Fase 1): tiap kirim dicek. Mentok ->
    // paywall + batal (tanpa panggil model, tanpa bubble user baru).
    // Fail-open: server diam -> lolos. Provider 9router (lokal) = bebas.
    final orgId = await activeOrgId();
    if (!await aiQuotaAllows(orgId)) {
      if (!mounted) return;
      await requirePro(context, tr('q_ai_exceeded'));
      return;
    }
    final memory = await loadAiMemory();
    if (!mounted) return;
    final summaries = await loadAiSummaries();
    if (!mounted) return;
    final persona = await loadAiPersona();
    if (!mounted) return;
    // Profil keuangan terstruktur (+371): kosong = tidak masuk
    // prompt sama sekali. Dompet utama dirujuk dari dompet default
    // yang sudah ada, hanya sebagai pelengkap profil terisi.
    final profile = await loadAiFinanceProfile();
    if (!mounted) return;
    final profileBlock = aiFinanceProfileBlock(
      profile,
      defaultWalletName:
          profile.isEmpty ? null : await _defaultWalletName(),
    );
    if (!mounted) return;
    // Mode Asisten: rakit snapshot terstruktur (konteks model + sumber
    // angka viz). Hanya bila user mengizinkan akses data (_dataCtx
    // terisi); tanpa izin, asisten menjawab tanpa konteks/viz.
    AssistantSnapshot? snap;
    String? asistenCtx;
    if (_mode == 'asisten' && _dataCtx.isNotEmpty) {
      snap = await buildAssistantSnapshot();
      if (!mounted) return;
      final t = assistantContextText(snap);
      if (t.isNotEmpty) asistenCtx = t;
    }
    final asisten = _mode == 'asisten';
    final pBlock = aiPersonaBlock(persona);
    final ctxBlock = asisten
        ? aiAssistantContextBlock(memory, summaries, pBlock, profileBlock)
        : aiContextBlock(memory, summaries, pBlock, profileBlock);
    // Batch 281D tahap 2: hint alias merchant (Mode Catat saja) —
    // kebiasaan user (merchant -> kategori/dompet) disuntikkan
    // sebagai petunjuk kuat ke prompt. Fail-open; Mode Asisten
    // tidak berubah.
    var aliasHint = '';
    if (!asisten && text.isNotEmpty) {
      try {
        final aliases = await loadMerchantAliases();
        final aliasHit = findAliasFor(text, aliases);
        if (aliasHit != null) aliasHint = '\n${aliasHintBlock(aliasHit)}';
      } catch (_) {}
    }
    // Batch 281D tahap 3: aturan parse dari server (app_config
    // quick_record_rules; cache lokal; fail-open ke bawaan app).
    var rulesHint = '';
    if (!asisten) {
      try {
        final rules = await loadParseRules();
        rulesHint = '\n${parseRulesBlock(rules)}';
      } catch (_) {}
    }
    final prompt = text.isEmpty
        ? '$ctxBlock\nJelaskan gambar terlampir.'
        : '$ctxBlock$rulesHint$aliasHint\nUser: $text';
    setState(() {
      _animFrom = _visibleItems.length;
      _items.add(_ChatMsg(
          mine: true,
          text: text.isEmpty ? '(gambar)' : text,
          image: img,
          mode: _mode));
      _c.clear();
      _pendingImage = null;
      _pendingMime = null;
      _sending = true;
      _tryingOtherModel = false;
    });
    unawaited(_saveSession());
    _toBottom();
    // Riwayat sesi sebagai konteks (10 turn terakhir sebagai role
    // asli + digest pesan lama di system, +370).
    // Riwayat TANPA pesan yang baru ditambah (prompt di bawah sudah
    // memuatnya; duplikat = token + latensi percuma, hotfix 327).
    final history = [
      for (final m in _items.take(_items.length - 1))
        if (m.mode == _mode)
          (mine: m.mine, text: m.image != null ? '${m.text} [gambar]' : m.text),
    ];
    // Batch 281D tahap 4: masking PII sisi klien — teks yang
    // DIKIRIM ke EF (prompt + riwayat + konteks data) dimasking;
    // bubble lokal tetap menampilkan teks asli user.
    final sendHistory = [
      for (final h in history) (mine: h.mine, text: maskPii(h.text)),
    ];
    try {
      final r = await aiChat(maskPii(prompt),
          imageBytes: img,
          mimeType: mime,
          history: sendHistory,
          dataContext: asisten
              ? (asistenCtx == null ? null : maskPii(asistenCtx))
              : (_dataCtx.isEmpty ? null : maskPii(_dataCtx)),
          system: asisten ? '$aiAssistantSoul $aiAssistantVizHint' : null,
          onFallback: (_) {
            if (mounted) setState(() => _tryingOtherModel = true);
          })
          // Pagar terakhir UI: typing tidak pernah menggantung tanpa
          // akhir walau jalur provider macet di luar timeout-nya.
          .timeout(Duration(seconds: img == null ? 85 : 250));
      // Sukses -> catat pemakaian kuota AI (fail-silent, tanpa blokir UI).
      // Jalur server sudah dicatat EF, 9router lokal bebas kuota (+367).
      if (orgId.isNotEmpty && await aiShouldRecordUsage(r.provider)) {
        unawaited(recordAiUse(orgId, 'chat'));
      }
      if (!mounted) return;
      // Audit P2-13: JANGAN auto-persist memori hasil model (risiko
      // stored prompt-injection). Saring dulu — tolak konten berbau
      // instruksi + cap panjang — lalu tawarkan lewat kartu konfirmasi;
      // disimpan HANYA bila user setuju.
      final memFacts = filterMemoryItems(parseIngatBlocks(r.text));
      final memSummaries = filterMemoryItems(
        parseRingkasBlocks(r.text),
        maxLen: aiSummaryItemMaxChars,
      );
      // Kandidat profil (+371): blok ```profil {json}``` divalidasi
      // whitelist bidang/rentang; hanya bidang yang benar-benar
      // berubah ditawarkan lewat kartu konfirmasi (lama -> baru).
      AiFinanceProfile? profilePatch;
      var profileDiff =
          const <({String field, String? oldValue, String newValue})>[];
      final profilBlocks = parseProfilBlocks(r.text);
      if (profilBlocks.isNotEmpty) {
        var patch = const AiFinanceProfile();
        for (final b in profilBlocks) {
          patch = patch.mergedWith(AiFinanceProfile.fromJson(b));
        }
        final currentProfile = await loadAiFinanceProfile();
        profileDiff = aiProfilePatchDiff(
          currentProfile,
          patch,
          english: localeCode.value == 'en',
        );
        if (profileDiff.isNotEmpty) profilePatch = patch;
      }
      // Kontrak JSON baru: ekstrak reply + action tervalidasi.
      // Blok ```ingat```/```ringkas``` (memori) dibuang dulu dari teks
      // yang di-parse agar jsonDecode tidak gagal; kandidat memori
      // disaring di atas (P2-13) lalu ditawarkan lewat kartu konfirmasi.
      final walletNames = await _walletNames();
      final parsed = parseChatReply(
        stripProfilBlocks(stripRingkasBlocks(stripIngatBlocks(r.text))),
        wallets: walletNames,
        categories: appCategories.value,
      );
      // Debug-only: kode alasan penolakan aksi (tanpa isi pesan/nominal).
      debugPrint('ai_action: ${parsed.reason ?? 'ok'}');
      // Fallback: aksi ditolak tapi reply janji konfirmasi -> kartu
      // perbaikan (jangan buang diam-diam). Tanpa simpan otomatis.
      PendingChatAction? pending;
      final rawType = parsed.actionRaw?['type'];
      final isCommandRaw =
          rawType is String && kChatCommandTypes.contains(rawType);
      if (!asisten && !isCommandRaw && shouldShowActionFallback(
        action: parsed.action,
        reason: parsed.reason,
        reply: parsed.reply,
      )) {
        pending = buildPendingChatAction(
          reason: parsed.reason!,
          raw: parsed.actionRaw,
          walletNames: walletNames,
          categories: appCategories.value,
        );
      }
      // Map aksi tervalidasi -> TxDraft untuk kartu konfirmasi.
      // Uang tetap int dari parser; TxDraft pakai double (konversi aman).
      TxDraft? tx;
      final aMap = parsed.action;
      if (aMap != null && !asisten) {
        tx = TxDraft(
          type: aMap['type'] as String,
          amount: (aMap['amount'] as int).toDouble(),
          category: aMap['category'] as String?,
          note: aMap['note'] as String?,
          wallet: aMap['wallet'] as String?,
        );
      }
      final bill =
          asisten ? null : parseBillDraft(parseNamedBlock(r.text, 'tagihan'));
      final budget = asisten
          ? null
          : parseBudgetDraft(parseNamedBlock(r.text, 'budget'));
      // Balasan tak usable (kosong/kontrak rusak) -> kartu retry,
      // bukan bubble kosong yang menggantung (bug Mang AI 2026-12-09).
      final unusable =
          !replyIsUsable(parsed.reply, reason: parsed.reason);
      setState(() {
        if (unusable) {
          _items.add(_ChatMsg(
            mine: false,
            text: '',
            isError: true,
            mode: _mode,
            stateKind: 'server_tidak_tersedia',
            errorDetail: 'Balasan model tak terbaca (parse_gagal).',
          ));
        } else {
          _items.add(_ChatMsg(
            mine: false,
            text: parsed.reply, // HANYA reply; JSON mentah tak pernah tampil
            provider: r.provider,
            action: tx,
            billAction: bill,
            budgetAction: budget,
            pendingAction: pending,
            command: asisten
                ? (parsed.command?['type'] == 'navigate'
                    ? parsed.command
                    : null)
                : parsed.command,
            viz: asisten ? parsed.viz : null,
            vizData: asisten ? snap : null,
            mode: _mode,
            memFacts: memFacts,
            memSummaries: memSummaries,
            profilePatch: profilePatch,
            profileDiff: profileDiff,
          ));
          if (asisten) _freshReply = _items.last;
        }
        _sending = false;
      });
    } on TimeoutException {
      if (!mounted) return;
      final asistenErr = _mode == 'asisten';
      unawaited(ErrorReporter.capture(
          const AiFailure('timeout', '[AI] Timeout.'),
          StackTrace.current,
          context: 'ai_chat_timeout'));
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: asistenErr ? '' : tr('ai_err_timeout'),
          isError: true,
          mode: _mode,
          stateKind: asistenErr ? 'jaringan' : null,
          errorDetail: 'timeout',
        ));
        _sending = false;
      });
    } on AiFailure catch (e) {
      if (!mounted) return;
      final asistenErr = _mode == 'asisten';
      // Telemetri tanpa isi pesan: kode + detail provider saja
      // (bug no-respons 2026-12-09 tak terlacak karena jalur ini
      // tak pernah mencatat).
      unawaited(ErrorReporter.capture(e, StackTrace.current,
          context: 'ai_chat_${e.code}'));
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: asistenErr ? '' : _friendly(e),
          isError: true,
          mode: _mode,
          stateKind: asistenErr ? assistantErrorState(e) : null,
          errorDetail: (e.detail ?? '').isEmpty ? e.code : e.detail,
        ));
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      final asistenErr = _mode == 'asisten';
      unawaited(ErrorReporter.capture(e, StackTrace.current,
          context: 'ai_chat_unhandled'));
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: asistenErr ? '' : tr('ai_fail'),
          isError: true,
          mode: _mode,
          stateKind: asistenErr ? 'server_tidak_tersedia' : null,
          errorDetail: e.toString(),
        ));
        _sending = false;
      });
    }
    if (asisten && mounted) unawaited(_refreshQuotaChip());
    unawaited(_saveSession());
    _toBottom();
  }

  /// Simpan rating umpan balik untuk balasan Asisten (batch 285
  /// tahap B): pesan diganti di tempat, arsip sesi diperbarui, lalu
  /// antrean sinkron lokal ditambah + flush best-effort (fail-open
  /// senyap selama migration_30 belum di-apply).
  void _setRating(_ChatMsg m, int v) {
    final i = _items.indexWhere((e) => identical(e, m));
    if (i < 0) return;
    setState(() => _items[i] = m.withRating(v));
    unawaited(_saveSession());
    unawaited(() async {
      await saveAssistantFeedback(rating: v, replyText: m.text);
      await syncAssistantFeedback();
    }());
  }

  /// Simpan kandidat memori/ringkasan SETELAH user setuju (audit P2-13).
  Future<void> _saveMemory(_ChatMsg m) async {
    final i = _items.indexWhere((e) => identical(e, m));
    if (i < 0) return;
    await addAiMemory(m.memFacts);
    await addAiSummary(m.memSummaries);
    if (!mounted) return;
    setState(() => _items[i] = m.clearMemory());
    _toBottom();
  }

  /// Simpan kandidat profil SETELAH user setuju (+371): bidang
  /// kandidat digabung di atas profil kini, bidang lain utuh.
  Future<void> _saveProfile(_ChatMsg m) async {
    final i = _items.indexWhere((e) => identical(e, m));
    if (i < 0 || m.profilePatch == null) return;
    final current = await loadAiFinanceProfile();
    await saveAiFinanceProfile(current.mergedWith(m.profilePatch!));
    if (!mounted) return;
    setState(() => _items[i] = m.clearProfile());
    _toBottom();
  }

  /// Buang tawaran profil (user menolak) — tak menyimpan apa pun.
  void _discardProfile(_ChatMsg m) {
    final i = _items.indexWhere((e) => identical(e, m));
    if (i < 0 || !mounted) return;
    setState(() => _items[i] = m.clearProfile());
    _toBottom();
  }

  /// Nama dompet default (konsep dompet utama yang sudah ada)
  /// untuk blok profil; null bila belum diatur/tak terbaca.
  Future<String?> _defaultWalletName() async {
    try {
      if (defaultWalletId.value.isEmpty) return null;
      final orgId = await activeOrgId();
      if (orgId.isEmpty) return null;
      final ws = await WalletService()
          .list(orgId)
          .timeout(const Duration(seconds: 5));
      for (final w in ws) {
        if (w.id == defaultWalletId.value) return w.name;
      }
    } catch (_) {}
    return null;
  }

  /// Buang tawaran memori (user menolak) — tak menyimpan apa pun.
  void _discardMemory(_ChatMsg m) {
    final i = _items.indexWhere((e) => identical(e, m));
    if (i < 0 || !mounted) return;
    setState(() => _items[i] = m.clearMemory());
    _toBottom();
  }

  /// Muat label chip sisa kuota AI untuk header Mode Asisten (batch
  /// 285 tahap D): angka dari check_quota server; gagal/tak terbaca ->
  /// chip hilang (fail-open). Plan Pro tampil sebagai chip 'PRO'.
  Future<void> _refreshQuotaChip() async {
    String? label;
    try {
      final orgId = await activeOrgId();
      if (orgId.isNotEmpty && mounted) {
        final badge = aiQuotaBadgeLabel(await quotaCheck(orgId, 'ai'));
        if (badge != null) {
          label = badge == 'PRO' ? badge : '${tr('ai_quota_left')}: $badge';
        }
      }
    } catch (_) {}
    if (mounted && _mode == 'asisten') {
      setState(() => _quotaChip = label);
    }
  }

  /// Buka layar Pengaturan Asisten (batch 285 tahap D); sepulangnya,
  /// konteks data + chip kuota disegarkan bila izin berubah.
  Future<void> _openAssistantSettings() async {
    if (_sending) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => const AiAssistantSettingsScreen()),
    );
    if (!mounted) return;
    try {
      final choice = await aiDataChoice();
      _dataCtx = choice == true ? await buildAiDataContext() : '';
    } catch (_) {}
    if (mounted && _mode == 'asisten') unawaited(_refreshQuotaChip());
  }

  Future<void> _openMemory() async {
    final facts = await loadAiMemory();
    final summaries = await loadAiSummaries();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SsrSpace.md),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('chat_mem_t'),
                    style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: SsrSpace.sm),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.tune_outlined),
                  title: Text(tr('ai_aset_title')),
                  subtitle: Text(tr('ai_set_sub')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAssistantSettings();
                  },
                ),
                const SizedBox(height: SsrSpace.sm),
                Text(tr('chat_mem_facts_t'),
                    style: Theme.of(ctx).textTheme.titleSmall),
                if (facts.isEmpty)
                  Text(tr('chat_mem_empty'),
                      style: Theme.of(ctx).textTheme.bodyMedium),
                for (final f in facts)
                  _memoryTile(
                    ctx,
                    text: f,
                    onEdit: () => _editMemoryItem(
                      ctx,
                      initial: f,
                      onSave: (v) => updateAiMemory(f, v),
                    ),
                    onDelete: () => removeAiMemory(f),
                  ),
                const SizedBox(height: SsrSpace.sm),
                Text(tr('chat_mem_sum_t'),
                    style: Theme.of(ctx).textTheme.titleSmall),
                if (summaries.isEmpty)
                  Text(tr('chat_mem_empty'),
                      style: Theme.of(ctx).textTheme.bodyMedium),
                for (final s in summaries)
                  _memoryTile(
                    ctx,
                    text: s,
                    onEdit: () => _editMemoryItem(
                      ctx,
                      initial: s,
                      onSave: (v) => updateAiSummary(s, v),
                    ),
                    onDelete: () => removeAiSummary(s),
                  ),
                const SizedBox(height: SsrSpace.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          await clearAiMemory();
                          await clearAiSummaries();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Text(tr('chat_mem_clear')),
                      ),
                    ),
                    const SizedBox(width: SsrSpace.sm),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(tr('rcp_raw_close')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Satu baris ingatan: teks + tombol ubah + hapus.
  Widget _memoryTile(
    BuildContext ctx, {
    required String text,
    required Future<void> Function() onEdit,
    required Future<void> Function() onDelete,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(text, style: Theme.of(ctx).textTheme.bodyMedium),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: tr('chat_mem_edit'),
            onPressed: () async {
              await onEdit();
              if (ctx.mounted) Navigator.pop(ctx);
              _openMemory();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await onDelete();
              if (ctx.mounted) Navigator.pop(ctx);
              _openMemory();
            },
          ),
        ],
      ),
    );
  }

  /// Dialog ubah teks satu ingatan (fakta / ringkasan).
  Future<void> _editMemoryItem(
    BuildContext ctx, {
    required String initial,
    required Future<void> Function(String) onSave,
    String titleKey = 'chat_mem_edit',
  }) async {
    final c = TextEditingController(text: initial);
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dctx) => AlertDialog(
        title: Text(tr(titleKey)),
        content: TextField(
          controller: c,
          maxLines: 4,
          minLines: 1,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: Text(tr('ai_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, true),
            child: Text(tr('chat_mem_save')),
          ),
        ],
      ),
    );
    final newText = c.text;
    c.dispose();
    if (ok == true) {
      await onSave(newText);
    }
  }

  /// Nama-nama dompet workspace aktif, untuk validasi aksi AI.
  /// Kosong = validasi longgar (string non-empty diterima).
  Future<List<String>> _walletNames() async {
    try {
      final orgId = await activeOrgId();
      if (orgId.isEmpty) return const [];
      final ws = await WalletService()
          .list(orgId)
          .timeout(const Duration(seconds: 5));
      return [for (final w in ws) w.name];
    } catch (_) {
      return const [];
    }
  }

  /// Ringkasan kartu konfirmasi dari DATA aksi tervalidasi (bukan teks model):
  /// jenis, nominal, kategori.
  String _actionTitle(TxDraft d) {
    final typeLabel = d.type == 'in'
        ? tr('tx_in')
        : d.type == 'transfer'
            ? tr('tx_transfer')
            : tr('tx_out');
    final cat = d.category == null ? '' : ' \u00b7 ${d.category}';
    return '$typeLabel \u00b7 ${d.amount.toStringAsFixed(0)}$cat';
  }

  /// Dompet + catatan untuk kartu konfirmasi.
  String? _actionNote(TxDraft d) {
    final parts = <String>[];
    if (d.wallet != null && d.wallet!.isNotEmpty) parts.add(d.wallet!);
    if (d.note != null && d.note!.isNotEmpty) parts.add(d.note!);
    return parts.isEmpty ? null : parts.join(' \u00b7 ');
  }

  /// Batalkan kartu aksi: hapus kartunya, pertahankan bubble teks.
  void _cancelActionCard(_ChatMsg m) {
    final idx = _items.indexOf(m);
    if (idx < 0 || !mounted) return;
    setState(() {
      _items[idx] = _ChatMsg(
        mine: false,
        text: m.text,
        provider: m.provider,
        mode: m.mode,
      );
    });
  }

  Future<void> _runAction(TxDraft d, {Map<String, dynamic>? aiValues}) async {
    String? walletId;
    if (d.wallet != null) {
      try {
        final orgId = await activeOrgId();
        if (orgId.isNotEmpty) {
          final ws = await WalletService().list(orgId);
          final hit = matchWalletName(
            d.wallet!,
            [for (final w in ws) w.name],
          );
          if (hit != null) {
            for (final w in ws) {
              if (w.name == hit) walletId = w.id;
            }
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    final ok = await showSsrEntrySheet(
      context,
      initialType: d.type,
      initialAmountIdr: d.amount,
      initialCategory: d.category,
      initialWalletId: walletId,
      initialNote: d.note,
    );
    if (!mounted || !ok) return;
    // Tangkap referensi transaksi hasil form untuk edit_last /
    // delete_last: baris terbaru HARI INI yang cocok persis (tipe,
    // nominal, kategori, catatan) dan bukan hasil auto-track. User
    // bisa mengubah isi form -> tak cocok = tak ada referensi (aman).
    try {
      final orgId2 = await activeOrgId();
      if (orgId2.isNotEmpty) {
        final rows = await TransactionService().list(orgId2);
        final today = txWhen(DateTime.now()).date;
        for (final t in rows) {
          if (t.sourcePackage != null) continue;
          if (t.date != today) continue;
          if (t.type != d.type || t.amount != d.amount) continue;
          if ((t.category ?? '') != (d.category ?? '')) continue;
          if ((t.note ?? '') != (d.note ?? '')) continue;
          _lastChatTx = t;
          break;
        }
      }
    } catch (_) {}
    // Batch 281D tahap 1: event koreksi — bandingkan nilai AI vs
    // nilai final yang tersimpan dari form ini. Fail-open total:
    // kegagalan di sini tak pernah menghalangi bubble sukses.
    try {
      final orgId3 = await activeOrgId();
      if (orgId3.isNotEmpty) {
        final rows3 = await TransactionService().list(orgId3);
        final today3 = txWhen(DateTime.now()).date;
        SaasTransaction? finalTx;
        for (final t in rows3) {
          if (t.sourcePackage != null) continue;
          if (t.date != today3) continue;
          if (t.type != d.type || t.amount != d.amount) continue;
          if ((t.category ?? '') != (d.category ?? '')) continue;
          if ((t.note ?? '') != (d.note ?? '')) continue;
          finalTx = t;
          break;
        }
        if (finalTx == null) {
          final nowTs = DateTime.now();
          for (final t in rows3) {
            if (t.sourcePackage != null) continue;
            if (t.date != today3) continue;
            final ct = t.createdAt == null
                ? null
                : DateTime.tryParse(t.createdAt!);
            if (ct == null) continue;
            if (nowTs.difference(ct).inSeconds.abs() > 300) continue;
            if (finalTx == null ||
                (finalTx.createdAt ?? '').compareTo(t.createdAt ?? '') < 0) {
              finalTx = t;
            }
          }
        }
        final ft = finalTx;
        if (ft != null) {
          String? finalWallet;
          try {
            final ws3 = await WalletService().list(orgId3);
            for (final w in ws3) {
              if (w.id == ft.walletId) finalWallet = w.name;
            }
          } catch (_) {}
          final ev = buildCorrectionEvent(
            ai: aiValues ??
                <String, dynamic>{
                  'type': d.type,
                  'amount': d.amount,
                  'wallet': d.wallet,
                  'category': d.category,
                  'note': d.note,
                },
            fin: <String, dynamic>{
              'type': ft.type,
              'amount': ft.amount,
              'wallet': finalWallet,
              'category': ft.category,
              'note': ft.note,
            },
            sourceText: _lastUserText,
          );
          if (ev != null) {
            await recordCorrectionEvent(ev);
            unawaited(syncCorrectionEvents());
          }
          // Batch 281D tahap 2: alias merchant belajar dari
          // nilai final user (termasuk hasil koreksi di form).
          try {
            await upsertMerchantAlias(
              sourceText: ft.note ?? _lastUserText,
              category: ft.category,
              wallet: finalWallet,
            );
            unawaited(syncMerchantAliases());
          } catch (_) {}
        }
      }
    } catch (_) {}
    final sign = d.type == 'in' ? '+' : '-';
    setState(() {
      _items.add(_ChatMsg(
        mine: false,
        text: 'Tercatat ✓ $sign${d.amount.toStringAsFixed(0)}'
            '${d.category == null ? '' : ' · ${d.category}'}',
        provider: 'Mang AI',
      ));
    });
    _toBottom();
  }

  /// Simpan langsung satu ketuk dari kartu konfirmasi (inisiatif user,
  /// bukan otomatis). Tanggal = hari ini; dompet dicocokkan dari nama.
  Future<void> _saveAction(TxDraft d) async {
    String? walletId;
    String orgId = '';
    try {
      orgId = await activeOrgId();
      if (orgId.isNotEmpty && d.wallet != null) {
        final ws = await WalletService().list(orgId);
        final hit = matchWalletName(
          d.wallet!,
          [for (final w in ws) w.name],
        );
        if (hit != null) {
          for (final w in ws) {
            if (w.name == hit) walletId = w.id;
          }
        }
      }
    } catch (_) {}
    if (!mounted) return;
    if (orgId.isEmpty) {
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: tr('ai_save_no_org'),
          isError: true,
          provider: 'Mang AI',
        ));
      });
      _toBottom();
      return;
    }
    // Audit P3-4: FAIL-CLOSED. Tanpa dompet valid, JANGAN simpan baris
    // yatim (wallet_id null) — form manual pun wajib dompet. Minta user
    // sebutkan/pilih dompet lalu coba lagi.
    if (walletId == null) {
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: tr('ai_need_wallet'),
          isError: true,
          provider: 'Mang AI',
        ));
      });
      _toBottom();
      return;
    }
    try {
      final when = txWhen(DateTime.now());
      final newId = await TransactionService().add(
        orgId: orgId,
        type: d.type,
        amount: d.amount,
        walletId: walletId,
        category: d.category,
        note: d.note,
        date: when.date,
        createdAt: when.createdAt,
      );
      // Referensi untuk edit_last/delete_last (batch 281): snapshot
      // lokal langsung; segarkan best-effort dari daftar (kode TX dll).
      _lastChatTx = SaasTransaction(
        id: newId,
        orgId: orgId,
        type: d.type,
        amount: d.amount,
        walletId: walletId,
        category: d.category,
        note: d.note,
        date: when.date,
        createdAt: when.createdAt,
      );
      try {
        final rows = await TransactionService().list(orgId);
        for (final t in rows) {
          if (t.id == newId) {
            _lastChatTx = t;
            break;
          }
        }
      } catch (_) {}
      // Batch 281D tahap 2: alias merchant belajar dari
      // pencatatan terkonfirmasi (simpan langsung). Fail-open.
      try {
        await upsertMerchantAlias(
          sourceText: d.note ?? _lastUserText,
          category: d.category,
          wallet: d.wallet,
        );
        unawaited(syncMerchantAliases());
      } catch (_) {}
    } catch (e) {
      // Gagal simpan aksi AI: user diberi tahu via bubble error (bukan silent).
      debugPrint('[ai_chat] simpan aksi gagal: $e');
      if (!mounted) return;
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: tr('ai_save_fail'),
          isError: true,
          provider: 'Mang AI',
        ));
      });
      _toBottom();
      return;
    }
    if (!mounted) return;
    final sign = d.type == 'in' ? '+' : '-';
    final amt = d.amount.toStringAsFixed(0);
    final cat = d.category == null ? '' : ' \u00b7 ${d.category!}';
    setState(() {
      _items.add(_ChatMsg(
        mine: false,
        text: 'Tersimpan \u2713 $sign$amt$cat',
        provider: 'Mang AI',
      ));
    });
    _toBottom();
  }

  /// Judul kartu perintah non-transaksi (batch 281).
  String _commandTitle(Map<String, dynamic> cmd) {
    switch (cmd['type']) {
      case 'navigate':
        return '${tr('ai_open')}: ${_navLabel(cmd['target'] as String? ?? '')}';
      case 'add_wallet':
        return '${tr('ai_cmd_add_wallet')}: ${cmd['name'] as String? ?? ''}';
      case 'add_category':
        return '${tr('ai_cmd_add_category')}: ${cmd['name'] as String? ?? ''}';
      case 'edit_last':
        return tr('ai_cmd_edit_last');
      case 'delete_last':
        return tr('ai_cmd_delete_last');
      default:
        return tr('ai_run');
    }
  }

  /// Keterangan kartu perintah (null = tanpa keterangan).
  String? _commandNote(Map<String, dynamic> cmd) {
    switch (cmd['type']) {
      case 'add_wallet':
        final parts = <String>[
          _walletTypeLabel(cmd['wallet_type'] as String? ?? 'cash'),
        ];
        final opening = cmd['opening_balance'] as int? ?? 0;
        if (opening > 0) {
          parts.add('${tr('ai_opening_balance')} $opening');
        }
        return parts.join(' \u00b7 ');
      case 'add_category':
        final kind = cmd['kind'] as String?;
        if (kind == 'in') return tr('tx_in');
        if (kind == 'out') return tr('tx_out');
        return null;
      case 'edit_last':
        final last = _lastChatTx;
        if (last == null) return tr('ai_cmd_no_last');
        final parts = <String>[_lastTxLabel(last)];
        final changes = <String>[];
        if (cmd['amount'] is int) changes.add('${cmd['amount']}');
        if (cmd['category'] is String) {
          changes.add(cmd['category'] as String);
        }
        if (cmd['wallet'] is String) changes.add(cmd['wallet'] as String);
        if (cmd['note'] is String) changes.add(cmd['note'] as String);
        if (changes.isNotEmpty) parts.add(changes.join(' \u00b7 '));
        return parts.join(' \u2192 ');
      case 'delete_last':
        final last = _lastChatTx;
        if (last == null) return tr('ai_cmd_no_last');
        return _lastTxLabel(last);
      default:
        return null;
    }
  }

  /// Ringkasan satu baris transaksi terakhir dari chat.
  String _lastTxLabel(SaasTransaction t) {
    final sign = t.type == 'in' ? '+' : '-';
    final cat = t.category == null ? '' : ' \u00b7 ${t.category}';
    return '$sign${t.amount.toStringAsFixed(0)}$cat';
  }

  String _walletTypeLabel(String t) {
    switch (t) {
      case 'ewallet':
        return tr('w_ewallet');
      case 'bank':
        return tr('w_bank');
      case 'investment':
        return tr('w_investment');
      default:
        return tr('w_cash');
    }
  }

  /// Label tombol utama kartu perintah (null = label bawaan).
  String? _commandRunLabel(Map<String, dynamic> cmd) {
    if (cmd['type'] == 'navigate') return tr('ai_open');
    if (cmd['type'] == 'delete_last') return tr('ai_del_ok');
    return null;
  }

  String _navLabel(String target) {
    switch (target) {
      case 'nfc':
        return tr('ai_nav_nfc');
      case 'laporan':
        return tr('ai_nav_laporan');
      case 'billing':
        return tr('ai_nav_billing');
      case 'dompet':
        return tr('ai_nav_dompet');
      case 'kategori':
        return tr('ai_nav_kategori');
      case 'anggaran':
        return tr('ai_nav_anggaran');
      case 'tagihan':
        return tr('ai_nav_tagihan');
      case 'profil':
        return tr('ai_nav_profil');
      default:
        return target;
    }
  }

  /// Layar untuk target navigasi; null = target tak dikenal (abaikan aman).
  Widget? _navScreen(String target) {
    switch (target) {
      case 'nfc':
        return const NfcCardsScreen();
      case 'laporan':
        return const ReportsScreen();
      case 'billing':
        return const BillingScreen();
      case 'dompet':
        return const WalletsScreen();
      case 'kategori':
        return const CategoriesScreen();
      case 'anggaran':
        return const BudgetsScreen();
      case 'tagihan':
        return const RecurringBillsScreen();
      case 'profil':
        return const SettingsScreen();
    }
    return null;
  }

  /// Eksekutor perintah non-transaksi; jalan HANYA dari kartu konfirmasi.
  Future<void> _runCommand(Map<String, dynamic> cmd) async {
    switch (cmd['type']) {
      case 'navigate':
        final screen = _navScreen(cmd['target'] as String? ?? '');
        if (screen == null || !mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => screen),
        );
        break;
      case 'add_wallet':
        // Audit P3-3: saldo awal mengubah keuangan — WAJIB dikonfirmasi
        // eksplisit (nominal diketik user), bukan satu ketuk dari model.
        final confirmed = await _confirmAddWallet(cmd);
        if (confirmed == null) break;
        await _runAddWallet(cmd, openingOverride: confirmed);
        break;
      case 'add_category':
        await _runAddCategory(cmd);
        break;
      case 'edit_last':
        await _runEditLast(cmd);
        break;
      case 'delete_last':
        await _runDeleteLast();
        break;
    }
  }

  /// Ubah transaksi terakhir dari chat: buka form edit (mode editing)
  /// dengan usulan perubahan model diterapkan ke salinan transaksi;
  /// user meninjau + menyimpan sendiri di form (update by id di sheet).
  Future<void> _runEditLast(Map<String, dynamic> cmd) async {
    final last = _lastChatTx;
    if (last == null) {
      _commandBubble(tr('ai_cmd_no_last'), isError: true);
      return;
    }
    var walletId = last.walletId;
    final walletName = cmd['wallet'] as String?;
    if (walletName != null) {
      try {
        final ws = await WalletService().list(last.orgId);
        final hit = matchWalletName(
          walletName,
          [for (final w in ws) w.name],
        );
        if (hit != null) {
          for (final w in ws) {
            if (w.name == hit) walletId = w.id;
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    final edited = SaasTransaction(
      id: last.id,
      orgId: last.orgId,
      type: last.type,
      amount: (cmd['amount'] as int?)?.toDouble() ?? last.amount,
      walletId: walletId,
      toWalletId: last.toWalletId,
      category: (cmd['category'] as String?) ?? last.category,
      note: cmd.containsKey('note') ? (cmd['note'] as String?) : last.note,
      date: last.date,
      code: last.code,
      createdAt: last.createdAt,
      sourcePackage: last.sourcePackage,
      sourceHash: last.sourceHash,
      createdBy: last.createdBy,
    );
    final ok = await showSsrEntrySheet(context, editing: edited);
    if (!mounted || !ok) return;
    try {
      final rows = await TransactionService().list(last.orgId);
      var refreshed = false;
      for (final t in rows) {
        if (t.id == last.id) {
          _lastChatTx = t;
          refreshed = true;
          break;
        }
      }
      if (!refreshed) _lastChatTx = edited;
    } catch (_) {
      _lastChatTx = edited;
    }
    _commandBubble('Transaksi terakhir diubah \u2713');
  }

  /// Hapus transaksi terakhir dari chat: WAJIB dialog konfirmasi
  /// eksplisit terpisah sebelum delete() dipanggil (bukan sekali tap).
  Future<void> _runDeleteLast() async {
    final last = _lastChatTx;
    if (last == null) {
      _commandBubble(tr('ai_cmd_no_last'), isError: true);
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ai_del_last_t')),
        content: Text(
          '${tr('ai_del_last_m')}\n\n${_lastTxLabel(last)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('ai_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('ai_del_ok')),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    try {
      await TransactionService().delete(last.id, last.orgId);
    } catch (e) {
      debugPrint('[ai_chat] hapus transaksi terakhir gagal: $e');
      _commandBubble(tr('ai_save_fail'), isError: true);
      return;
    }
    _lastChatTx = null;
    _commandBubble('Transaksi terakhir dihapus \u2713');
  }

  /// Bubble hasil perintah (sukses/gagal) sebagai pesan Mang AI.
  void _commandBubble(String text, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _items.add(_ChatMsg(
        mine: false,
        text: text,
        isError: isError,
        provider: 'Mang AI',
        mode: _mode,
      ));
    });
    _toBottom();
    unawaited(_saveSession());
  }

  /// Dialog konfirmasi tambah dompet (audit P3-3): nominal saldo awal
  /// DIKETIK/dikonfirmasi user (prefill dari usulan model, boleh diubah).
  /// Return saldo awal terkonfirmasi (>= 0), atau null bila user batal.
  Future<int?> _confirmAddWallet(Map<String, dynamic> cmd) async {
    final name = (cmd['name'] as String? ?? '').trim();
    if (name.isEmpty) return null;
    final type = cmd['wallet_type'] as String? ?? 'cash';
    final suggested = cmd['opening_balance'] as int? ?? 0;
    final ctrl = TextEditingController(
      text: suggested > 0 ? '$suggested' : '',
    );
    final confirmed = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ai_cmd_add_wallet')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$name \u00b7 ${_walletTypeLabel(type)}'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: tr('ai_opening_balance'),
                hintText: '0',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr('ai_wallet_opening_note'),
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('ai_cancel')),
          ),
          FilledButton(
            onPressed: () {
              final digits = ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');
              Navigator.pop(ctx, int.tryParse(digits) ?? 0);
            },
            child: Text(tr('ai_run')),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return confirmed;
  }

  /// Buat dompet baru: jalur yang sama seperti form manual
  /// (WalletService.create + transaksi 'Saldo awal' bila ada saldo
  /// awal; gagal saldo awal -> dompet dibatalkan, pola wallets_screen).
  /// [openingOverride] = saldo awal yang SUDAH dikonfirmasi user
  /// (audit P3-3); bila null, pakai usulan model (jalur lama).
  Future<void> _runAddWallet(
    Map<String, dynamic> cmd, {
    int? openingOverride,
  }) async {
    final name = (cmd['name'] as String? ?? '').trim();
    if (name.isEmpty) return;
    final type = cmd['wallet_type'] as String? ?? 'cash';
    final opening = openingOverride ?? (cmd['opening_balance'] as int? ?? 0);
    String orgId = '';
    try {
      orgId = await activeOrgId();
    } catch (_) {}
    if (!mounted) return;
    if (orgId.isEmpty) {
      _commandBubble(tr('ai_save_no_org'), isError: true);
      return;
    }
    try {
      final ws = await WalletService().list(orgId);
      if (ws.any((w) => w.name.toLowerCase() == name.toLowerCase())) {
        _commandBubble(tr('ai_wallet_exists'), isError: true);
        return;
      }
      final id = await WalletService().create(orgId, name, type);
      if (opening > 0) {
        try {
          final when = txWhen(DateTime.now());
          await TransactionService().add(
            orgId: orgId,
            type: 'in',
            amount: opening.toDouble(),
            walletId: id,
            category: 'Saldo awal',
            note: 'Saldo awal $name',
            date: when.date,
            createdAt: when.createdAt,
          );
        } catch (_) {
          try {
            await WalletService().deleteWallet(id, orgId);
          } catch (_) {}
          rethrow;
        }
      }
    } catch (e) {
      debugPrint('[ai_chat] tambah dompet gagal: $e');
      _commandBubble(tr('ai_save_fail'), isError: true);
      return;
    }
    _commandBubble('Dompet ditambah \u2713 $name');
  }

  /// Buat kategori baru lewat jalur yang sama seperti layar kategori
  /// (saveAppCategories atas daftar appCategories aktif).
  Future<void> _runAddCategory(Map<String, dynamic> cmd) async {
    final name = (cmd['name'] as String? ?? '').trim();
    if (name.isEmpty) return;
    final exists =
        appCategories.value.any((c) => c.toLowerCase() == name.toLowerCase());
    if (exists) {
      _commandBubble(tr('ai_cat_exists'), isError: true);
      return;
    }
    await saveAppCategories([...appCategories.value, name]);
    _commandBubble('Kategori ditambah \u2713 $name');
  }

  Future<void> _runBill(BillDraft d) async {
    try {
      final bills = await loadBills();
      final now = DateTime.now();
      final anchor = now.day > 28 ? 28 : now.day;
      final nm = now.month == 12
          ? DateTime(now.year + 1, 1, anchor)
          : DateTime(now.year, now.month + 1, anchor);
      final due =
          '${nm.year}-${nm.month.toString().padLeft(2, '0')}-${nm.day.toString().padLeft(2, '0')}';
      bills.add(RecurringBill(
        id: const Uuid().v4(),
        label: d.label,
        amount: d.amount,
        category: d.category ?? '',
        walletId: '',
        period: 'monthly',
        anchorDay: anchor,
        nextDue: due,
        active: true,
      ));
      await saveBills(bills);
      if (!mounted) return;
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: 'Tagihan "${d.label}" tercatat ✓ '
              '(${d.amount.toStringAsFixed(0)}, jatuh $due)',
          provider: 'Mang AI',
        ));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items.add(_ChatMsg(
            mine: false, text: tr('ai_fail'), isError: true));
      });
    }
    _toBottom();
  }

  Future<void> _runBudget(BudgetDraft d) async {
    try {
      final orgId = await activeOrgId();
      if (orgId.isEmpty) throw StateError('tanpa workspace');
      await setBudget(orgId, d.category, d.limit);
      if (!mounted) return;
      setState(() {
        _items.add(_ChatMsg(
          mine: false,
          text: 'Budget ${d.category} = ${d.limit.toStringAsFixed(0)} ✓',
          provider: 'Mang AI',
        ));
      });
    } on QuotaExceededException catch (e) {
      if (!mounted) return;
      await requirePro(context, e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items.add(_ChatMsg(
            mine: false, text: tr('ai_fail'), isError: true));
      });
    }
    _toBottom();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visible = _visibleItems;
    return Stack(
      children: [
        Scaffold(
      backgroundColor: DribTokens.bgOf(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const SsrBackButton(),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                gradient: DribTokens.balanceGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.auto_awesome,
                  size: 16, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Text(
              tr('chat_title'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : DribTokens.navy,
              ),
            ),
          ],
        ),
        actions: [
          if (_mode == 'asisten')
            IconButton(
              icon: const Icon(Icons.tune_outlined),
              tooltip: tr('ai_aset_title'),
              onPressed: _openAssistantSettings,
            ),
          IconButton(
            icon: const Icon(Icons.psychology_outlined),
            tooltip: tr('chat_mem_t'),
            onPressed: _openMemory,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_outlined),
            tooltip: tr('chat_menu'),
            onSelected: (v) async {
              if (v != 'new' || _sending) return;
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(tr('chat_new_t')),
                  content: Text(tr('chat_new_m')),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(tr('ai_cancel')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(tr('chat_new_ok')),
                    ),
                  ],
                ),
              );
              if (ok == true && mounted) {
                setState(() {
                  _items.clear();
                  _lastChatTx = null;
                });
                unawaited(_clearSession());
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'new',
                child: Text(tr('chat_new')),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  SsrSpace.md, SsrSpace.sm, SsrSpace.md, 0),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Ind.fillD
                      : Ind.fillL,
                  borderRadius:
                      const BorderRadius.all(Radius.circular(14)),
                ),
                child: Row(
                  children: [
                    for (final m in ['catat', 'asisten'])
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _setMode(m),
                          child: Container(
                            padding:
                                const EdgeInsets.symmetric(vertical: 7),
                            decoration: BoxDecoration(
                              color: _mode == m
                                  ? DribTokens.cardOf(context)
                                  : Colors.transparent,
                              borderRadius: const BorderRadius.all(
                                  Radius.circular(11)),
                            ),
                            child: Text(
                              tr(m == 'catat'
                                  ? 'ai_mode_catat'
                                  : 'ai_mode_asisten'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: _mode == m
                                    ? (Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white
                                        : DribTokens.navy)
                                    : DribTokens.secondaryOf(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (_mode == 'asisten' && _quotaChip != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    SsrSpace.md, SsrSpace.xs, SsrSpace.md, 0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Ind.fillD
                          : Ind.fillL,
                      borderRadius:
                          const BorderRadius.all(Radius.circular(99)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt,
                            size: 11, color: DribTokens.primaryOf(context)),
                        const SizedBox(width: 5),
                        Text(
                          _quotaChip!,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: DribTokens.primaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: visible.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(SsrSpace.lg),
                        child: Text(
                          tr('chat_empty'),
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(SsrSpace.md),
                      itemCount: visible.length + (_sending ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i >= visible.length) {
                          return Align(
                            alignment: Alignment.centerLeft,
                            child: _TypingBubble(
                              tryingOther: _tryingOtherModel),
                          );
                        }
                        final m = visible[i];
                        return _Enter(
                          animate: i >= _animFrom,
                          mine: m.mine,
                          child: Column(
                            crossAxisAlignment: m.mine
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                            if (m.stateKind != null && !m.mine)
                              _AssistantStateCard(
                                stateKind: m.stateKind!,
                                detail: m.errorDetail,
                                onRetry: () => _send(_lastUserText),
                                onPlan: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const BillingScreen()),
                                ),
                              )
                            else
                              _Bubble(
                                msg: m,
                                typewriter: identical(m, _freshReply),
                                onTypewriterDone: () {
                                  if (mounted && identical(_freshReply, m)) {
                                    setState(() => _freshReply = null);
                                  }
                                },
                              ),
                            if (!m.mine &&
                                !m.isError &&
                                m.mode == 'asisten')
                              _FeedbackRow(
                                rating: m.rating,
                                onRate: (v) => _setRating(m, v),
                              ),
                            if (!m.mine && m.hasPendingMemory)
                              _MemoryConfirmCard(
                                facts: m.memFacts,
                                summaries: m.memSummaries,
                                onSave: () => _saveMemory(m),
                                onDiscard: () => _discardMemory(m),
                              ),
                            if (!m.mine && m.hasPendingProfile)
                              _ProfileConfirmCard(
                                diff: m.profileDiff,
                                onSave: () => _saveProfile(m),
                                onDiscard: () => _discardProfile(m),
                              ),
                            if (m.viz != null && m.vizData != null)
                              AiVizCard(viz: m.viz!, data: m.vizData!),
                            if (m.action != null)
                              _ActionCard(
                                title: _actionTitle(m.action!),
                                note: _actionNote(m.action!),
                                onRun: () => _runAction(m.action!),
                                onSave: () => _saveAction(m.action!),
                                onCancel: () => _cancelActionCard(m),
                              ),
                            if (m.pendingAction != null)
                              _PendingActionCard(
                                pending: m.pendingAction!,
                                onRun: (d) => _runAction(d, aiValues: {
                                  'type': m.pendingAction!.type,
                                  'amount':
                                      m.pendingAction!.amount.toDouble(),
                                  'wallet': m.pendingAction!.walletOk ??
                                      m.pendingAction!.walletBad,
                                  'category': m.pendingAction!.categoryOk ??
                                      m.pendingAction!.categoryBad,
                                  'note': m.pendingAction!.note,
                                }),
                                onCancel: () => _cancelActionCard(m),
                              ),
                            if (m.billAction != null)
                              _ActionCard(
                                title:
                                    '${m.billAction!.label} · ${m.billAction!.amount.toStringAsFixed(0)}',
                                note: tr('mode_bill_s'),
                                onRun: () => _runBill(m.billAction!),
                                onCancel: () => _cancelActionCard(m),
                              ),
                            if (m.budgetAction != null)
                              _ActionCard(
                                title:
                                    '${m.budgetAction!.category} · ${m.budgetAction!.limit.toStringAsFixed(0)}',
                                note: tr('mode_budget_s'),
                                onRun: () => _runBudget(m.budgetAction!),
                                onCancel: () => _cancelActionCard(m),
                              ),
                            if (m.command != null)
                              _ActionCard(
                                title: _commandTitle(m.command!),
                                note: _commandNote(m.command!),
                                runLabel: _commandRunLabel(m.command!),
                                onRun: () => _runCommand(m.command!),
                                onCancel: () => _cancelActionCard(m),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            if (_pendingImage != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: SsrSpace.md,
                    bottom: SsrSpace.xs,
                  ),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          Uint8List.fromList(_pendingImage!),
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: InkWell(
                          onTap: () => setState(() {
                            _pendingImage = null;
                            _pendingMime = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.close,
                                size: 16,
                                color: scheme.onErrorContainer),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            AnimatedPadding(
              duration: SsrMotion.dur(context, SsrMotion.standard),
              curve: SsrMotion.enter,
              padding: EdgeInsets.fromLTRB(
                SsrSpace.md,
                SsrSpace.sm,
                SsrSpace.md,
                _promptFocused ? SsrSpace.md + 6 : SsrSpace.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                  IconButton(
                    icon: const Icon(Icons.image_outlined, size: 20),
                    tooltip: tr('chat_attach'),
                    style: IconButton.styleFrom(
                      backgroundColor: DribTokens.primaryOf(context),
                      foregroundColor:
                          Theme.of(context).brightness == Brightness.dark
                              ? Colors.black
                              : Colors.white,
                      fixedSize: const Size(42, 42),
                    ),
                    onPressed: _sending ? null : _pickImage,
                  ),
                  Expanded(
                    child: AnimatedContainer(
                      duration: SsrMotion.dur(context, SsrMotion.standard),
                      curve: SsrMotion.enter,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: _promptFocused
                            ? [
                                BoxShadow(
                                  color: DribTokens.primaryOf(context)
                                      .withValues(alpha: 0.5),
                                  blurRadius: 26,
                                  offset: const Offset(0, 8),
                                ),
                              ]
                            : const [],
                      ),
                      child: TextField(
                      controller: _c,
                      focusNode: _promptFocus,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: tr('chat_hint'),
                        filled: true,
                        fillColor:
                            Theme.of(context).brightness == Brightness.dark
                                ? Ind.fillD
                                : Ind.fillL,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 15, vertical: 11),
                        border: OutlineInputBorder(
                          borderRadius:
                              const BorderRadius.all(Radius.circular(99)),
                          borderSide:
                              BorderSide(color: DribTokens.borderOf(context)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius:
                              const BorderRadius.all(Radius.circular(99)),
                          borderSide:
                              BorderSide(color: DribTokens.borderOf(context)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius:
                              const BorderRadius.all(Radius.circular(99)),
                          borderSide: BorderSide(
                              color: DribTokens.primaryOf(context), width: 2),
                        ),
                        isDense: true,
                      ),
                      ),
                    ),
                  ),
                  const SizedBox(width: SsrSpace.sm),
                  AiEnergyRing(
                    active: _sending,
                    radius: 21,
                    child: IconButton(
                    onPressed: _sending ? null : () => _send(),
                    style: IconButton.styleFrom(
                      backgroundColor: DribTokens.navyDeep,
                      disabledBackgroundColor:
                          DribTokens.navyDeep.withValues(alpha: 0.4),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white,
                      fixedSize: const Size(42, 42),
                    ),
                    icon: AnimatedSwitcher(
                      duration: SsrMotion.dur(context, SsrMotion.standard),
                      child: Icon(
                        _sending ? Icons.auto_awesome : Icons.send,
                        key: ValueKey(_sending),
                        size: 18,
                      ),
                    ),
                  ),
                  ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
        ),
        // Energi AI: hanya saat Mang AI berpikir/menjawab.
        AiEdgeGlow(active: aiEdgeGlowActive(sending: _sending)),
      ],
    );
  }
}

/// Entrance halus bubble baru (fade + geser 12px, 250ms).
/// Bubble lama (animate=false) tampil instan tanpa replay.
class _Enter extends StatelessWidget {
  final bool animate;
  final bool mine;
  final Widget child;
  const _Enter({
    required this.animate,
    required this.mine,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!animate) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset((mine ? 1 : -1) * (1 - v) * 12, (1 - v) * 8),
          child: c,
        ),
      ),
      child: child,
    );
  }
}

/// Tiga titik mengetik berdenyut berurutan (loop).
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: EdgeInsets.only(right: i == 2 ? 0 : 5),
              child: Opacity(
                opacity:
                    (0.35 + 0.65 * ((_c.value + i / 3) % 1.0)).clamp(0.0, 1.0),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kartu state bernama Mode Asisten (batch 285 tahap D): menggantikan
/// pesan error generik dengan kartu ramah + aksi (coba lagi / lihat
/// plan), dipetakan dari error EF via assistantErrorState.
class _AssistantStateCard extends StatelessWidget {
  final String stateKind;
  final VoidCallback onRetry;
  final VoidCallback onPlan;
  /// Detail teknis error (HTTP/provider) — tampil kecil di bawah sub
  /// agar penyebab asli terlihat, bukan cuma kartu generik.
  final String? detail;
  const _AssistantStateCard({
    required this.stateKind,
    required this.onRetry,
    required this.onPlan,
    this.detail,
  });

  (IconData, String, String, bool) _spec() {
    switch (stateKind) {
      case 'kuota_habis':
        return (
          Icons.workspace_premium_outlined,
          tr('ai_state_quota_t'),
          tr('ai_state_quota_s'),
          true
        );
      case 'rate_limited':
        return (
          Icons.hourglass_top_outlined,
          tr('ai_state_rate_t'),
          tr('ai_state_rate_s'),
          false
        );
      case 'jaringan':
        return (
          Icons.wifi_off_outlined,
          tr('ai_state_net_t'),
          tr('ai_state_net_s'),
          false
        );
      default:
        return (
          Icons.cloud_off_outlined,
          tr('ai_state_server_t'),
          tr('ai_state_server_s'),
          false
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (icon, title, sub, isQuota) = _spec();
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(SsrSpace.md),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        decoration: BoxDecoration(
          color: DribTokens.cardOf(context),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: DribTokens.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: DribTokens.primaryOf(context)),
                const SizedBox(width: SsrSpace.xs),
                Flexible(
                  child: Text(title,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: DribTokens.inkOf(context))),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(sub,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: DribTokens.secondaryOf(context), fontSize: 12.5)),
            if (detail != null && detail!.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              SelectableText(detail!.trim(),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DribTokens.secondaryOf(context), fontSize: 11)),
            ],
            const SizedBox(height: SsrSpace.sm),
            isQuota
                ? FilledButton(
                    onPressed: onPlan, child: Text(tr('ai_state_plan')))
                : OutlinedButton(
                    onPressed: onRetry, child: Text(tr('ai_state_retry'))),
          ],
        ),
      ),
    );
  }
}

/// Baris umpan balik 👍/👎 di bawah balasan Asisten (batch 285
/// tahap B). Pilihan tersimpan per pesan dan bisa diubah; keadaan
/// terbaca ulang dari arsip sesi.
class _FeedbackRow extends StatelessWidget {
  final int rating;
  final void Function(int) onRate;
  const _FeedbackRow({required this.rating, required this.onRate});

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData on, IconData off, int v, String tip) => IconButton(
          icon: Icon(rating == v ? on : off, size: 15),
          tooltip: tip,
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: EdgeInsets.zero,
          color: rating == v
              ? DribTokens.primaryOf(context)
              : DribTokens.secondaryOf(context),
          onPressed: () => onRate(v),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn(Icons.thumb_up, Icons.thumb_up_outlined, 1, tr('ai_fb_up')),
        btn(Icons.thumb_down, Icons.thumb_down_outlined, -1,
            tr('ai_fb_down')),
      ],
    );
  }
}

/// Bubble pengetikan Mode Asisten (batch 285 tahap A): indikator
/// mengetik di dalam balon chat (pola _TypingBubble SSR) selama
/// menunggu jawaban Asisten. Mode Catat tidak berubah.
class _TypingBubble extends StatefulWidget {
  const _TypingBubble({this.tryingOther = false});

  /// Sedang mencoba model cadangan (fallback 9router).
  final bool tryingOther;

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> {
  Timer? _t15;
  Timer? _t40;
  int _stage = 0;

  @override
  void initState() {
    super.initState();
    // Progres jujur: teks berubah mengikuti lamanya menunggu,
    // bukan titik tiga diam tanpa kabar (hotfix 327).
    _t15 = Timer(const Duration(seconds: 15), () {
      if (mounted) setState(() => _stage = 1);
    });
    _t40 = Timer(const Duration(seconds: 40), () {
      if (mounted) setState(() => _stage = 2);
    });
  }

  @override
  void dispose() {
    _t15?.cancel();
    _t40?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(
        horizontal: SsrSpace.md,
        vertical: SsrSpace.sm + 2,
      ),
      decoration: BoxDecoration(
        color: DribTokens.cardOf(context),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(5),
          bottomRight: Radius.circular(16),
        ),
        border: Border.all(color: DribTokens.borderOf(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _TypingDots(),
          const SizedBox(width: 10),
          Flexible(
            child: AiStatusMorph(
              statusKey: widget.tryingOther ? 'fallback' : _stage,
              child: Text(
              tr(widget.tryingOther
                  ? 'ai_typing_fallback'
                  : _stage == 0
                      ? 'ai_typing_1'
                      : _stage == 1
                          ? 'ai_typing_2'
                          : 'ai_typing_3'),
              style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final _ChatMsg msg;

  /// Render teks progresif ala mesin tik (balasan Asisten segar,
  /// batch 285 tahap A).
  final bool typewriter;
  final VoidCallback? onTypewriterDone;
  const _Bubble({
    required this.msg,
    this.typewriter = false,
    this.onTypewriterDone,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Bubble iOS hibrida: pengguna primer solid, asisten permukaan
    // grup berborder hairline, error container error.
    final bg = msg.mine
        ? scheme.primary
        : msg.isError
            ? scheme.errorContainer
            : DribTokens.cardOf(context);
    final fg = msg.mine
        ? scheme.onPrimary
        : msg.isError
            ? scheme.onErrorContainer
            : scheme.onSurface;
    return Align(
      alignment: msg.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.mine ? 16 : 5),
            bottomRight: Radius.circular(msg.mine ? 5 : 16),
          ),
          border: msg.mine || msg.isError
              ? null
              : Border.all(color: DribTokens.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (msg.image != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  Uint8List.fromList(msg.image!),
                  width: 200,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 6),
            ],
            // Rebrand: nama model disembunyikan, semua = Mang AI.
            if (msg.provider != null && !msg.mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  tr('chat_mang'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: fg.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            if (typewriter)
              TypewriterText(
                text: msg.text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: fg,
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: FontWeight.w500),
                onDone: onTypewriterDone,
              )
            else
              SelectableText(
                msg.text,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(
                        color: fg,
                        fontSize: 13,
                        height: 1.5,
                        fontWeight: FontWeight.w500),
              ),
          ],
        ),
      ),
    );
  }
}

/// Kartu konfirmasi aksi dari AI (transaksi/tagihan/budget): user ketuk
/// Jalankan -> eksekusi nyata. Tanpa auto-eksekusi.
/// Kartu konfirmasi memori AI (audit P2-13): tawarkan fakta/ringkasan
/// hasil model; user memutuskan Simpan / Jangan simpan. Disimpan hanya
/// bila user setuju.
/// Kartu konfirmasi kandidat profil keuangan (+371): tiap bidang
/// yang berubah tampil lama -> baru; simpan hanya bila user setuju.
class _ProfileConfirmCard extends StatelessWidget {
  final List<({String field, String? oldValue, String newValue})> diff;
  final VoidCallback onSave;
  final VoidCallback onDiscard;
  const _ProfileConfirmCard({
    required this.diff,
    required this.onSave,
    required this.onDiscard,
  });

  String _label(String field) => switch (field) {
    'payday' => tr('ai_prof_payday'),
    'income' => tr('ai_prof_income'),
    'target' => tr('ai_prof_target'),
    'budget' => tr('ai_prof_budget'),
    _ => tr('ai_prof_fixed'),
  };

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 2, bottom: 4),
        padding: const EdgeInsets.all(SsrSpace.md),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: DribTokens.cardOf(context),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: DribTokens.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('ai_prof_confirm_t'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: DribTokens.inkOf(context),
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            for (final d in diff)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${_label(d.field)}: '
                  '${d.oldValue ?? tr('ai_prof_unset')} '
                  '\u2192 ${d.newValue}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DribTokens.secondaryOf(context),
                  ),
                ),
              ),
            const SizedBox(height: SsrSpace.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDiscard,
                    child: Text(tr('ai_mem_discard')),
                  ),
                ),
                const SizedBox(width: SsrSpace.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: onSave,
                    child: Text(tr('ai_mem_save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MemoryConfirmCard extends StatelessWidget {
  final List<String> facts;
  final List<String> summaries;
  final VoidCallback onSave;
  final VoidCallback onDiscard;
  const _MemoryConfirmCard({
    required this.facts,
    required this.summaries,
    required this.onSave,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    final lines = <String>[
      for (final f in facts) '\u2022 $f',
      for (final s in summaries) '\u2022 $s',
    ];
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 2, bottom: 4),
        padding: const EdgeInsets.all(SsrSpace.md),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: DribTokens.cardOf(context),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: DribTokens.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('ai_mem_confirm_t'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: DribTokens.inkOf(context),
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  l,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: DribTokens.secondaryOf(context),
                      ),
                ),
              ),
            const SizedBox(height: SsrSpace.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDiscard,
                    child: Text(tr('ai_mem_discard')),
                  ),
                ),
                const SizedBox(width: SsrSpace.sm),
                Expanded(
                  child: FilledButton(
                    onPressed: onSave,
                    child: Text(tr('ai_mem_save')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final String? note;
  final VoidCallback onRun;
  final VoidCallback? onSave;
  final VoidCallback? onCancel;

  /// Label tombol utama; null = tr('ai_run') bawaan.
  final String? runLabel;
  const _ActionCard({
    required this.title,
    this.note,
    required this.onRun,
    this.onSave,
    this.onCancel,
    this.runLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 2, bottom: 4),
        padding: const EdgeInsets.all(SsrSpace.md),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: DribTokens.cardOf(context),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: DribTokens.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: DribTokens.inkOf(context),
                    fontWeight: FontWeight.w800,
                  ),
            ),
            if (note != null) ...[
              const SizedBox(height: 2),
              Text(
                note!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: DribTokens.secondaryOf(context),
                    ),
              ),
            ],
            const SizedBox(height: SsrSpace.sm),
            Row(
              children: [
                if (onCancel != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onCancel,
                      child: Text(tr('ai_cancel')),
                    ),
                  ),
                  const SizedBox(width: SsrSpace.sm),
                ],
                if (onSave != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onSave,
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: Text(tr('ai_tx_save')),
                    ),
                  ),
                  const SizedBox(width: SsrSpace.sm),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: onRun,
                    child: Text(runLabel ?? tr('ai_run')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu fallback: aksi AI ditolak validasi padahal reply menjanjikan
/// konfirmasi. Tampilkan data yang sudah terisi + dropdown untuk field
/// bermasalah (dompet/kategori), atau pesan jelas apa yang kurang.
/// Tanpa simpan otomatis: data hanya dipakai saat user tekan Jalankan.
class _PendingActionCard extends StatefulWidget {
  final PendingChatAction pending;
  final void Function(TxDraft) onRun;
  final VoidCallback onCancel;
  const _PendingActionCard({
    required this.pending,
    required this.onRun,
    required this.onCancel,
  });

  @override
  State<_PendingActionCard> createState() => _PendingActionCardState();
}

class _PendingActionCardState extends State<_PendingActionCard> {
  String? _wallet;
  String? _category;

  @override
  void initState() {
    super.initState();
    _wallet = widget.pending.walletOk;
    _category = widget.pending.categoryOk;
  }

  /// Pesan jelas (Indonesia) tentang apa yang kurang dari AI.
  String _reasonMessage(PendingChatAction p) {
    switch (p.reason) {
      case 'wallet_tidak_cocok':
        return 'Dompet "${p.walletBad ?? ''}" tidak dikenal. Pilih dompet yang benar:';
      case 'wallet_kosong':
        return 'Dompetnya belum jelas. Pilih dompet:';
      case 'kategori_tidak_cocok':
        return 'Kategori "${p.categoryBad ?? ''}" tidak dikenal. Pilih kategori:';
      case 'kategori_kosong':
        return 'Kategorinya belum jelas. Pilih kategori:';
      case 'amount_invalid':
        return 'Nominal dari AI tidak valid. Coba sebutkan nominalnya, mis. "catat keluar 16000".';
      case 'type_invalid':
        return 'Jenis transaksi dari AI tidak valid.';
      case 'action_null':
        return 'AI tidak menyertakan data transaksi. Coba sebutkan nominal, kategori, dan dompetnya.';
      default:
        return 'Data dari AI tidak lengkap. Coba kirim lagi.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pending;
    final needWallet = p.fixable && p.walletOk == null;
    final needCategory = p.fixable && p.categoryOk == null;
    final canRun = p.fixable && _wallet != null && _category != null;
    final typeLabel = p.type == 'in'
        ? tr('tx_in')
        : p.type == 'transfer'
            ? tr('tx_transfer')
            : tr('tx_out');
    final summary = p.fixable
        ? '$typeLabel \u00b7 ${p.amount}'
            '${_category != null ? ' \u00b7 $_category' : ''}'
            '${_wallet != null ? ' \u00b7 $_wallet' : ''}'
        : typeLabel;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 2, bottom: 4),
        padding: const EdgeInsets.all(SsrSpace.md),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        decoration: BoxDecoration(
          color: DribTokens.cardOf(context),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: DribTokens.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Lengkapi data \u00b7 $summary',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: DribTokens.inkOf(context),
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              _reasonMessage(p),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: DribTokens.secondaryOf(context),
                  ),
            ),
            if (needWallet) ...[
              const SizedBox(height: SsrSpace.xs),
              if (p.walletOptions.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _wallet,
                  hint: const Text('Pilih dompet'),
                  items: [
                    for (final w in p.walletOptions)
                      DropdownMenuItem(value: w, child: Text(w)),
                  ],
                  onChanged: (v) => setState(() => _wallet = v),
                )
              else
                Text(
                  'Daftar dompet tidak tersedia.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
            if (needCategory) ...[
              const SizedBox(height: SsrSpace.xs),
              if (p.categoryOptions.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  hint: const Text('Pilih kategori'),
                  items: [
                    for (final c in p.categoryOptions)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                )
              else
                Text(
                  'Daftar kategori tidak tersedia.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
            const SizedBox(height: SsrSpace.sm),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: canRun
                        ? () => widget.onRun(TxDraft(
                              type: p.type,
                              amount: p.amount.toDouble(),
                              category: _category,
                              wallet: _wallet,
                              note: p.note,
                            ))
                        : null,
                    child: Text(tr('ai_run')),
                  ),
                ),
                const SizedBox(width: SsrSpace.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.onCancel,
                    child: Text(tr('ai_cancel')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

