import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/models/wallet.dart';
import 'package:ssr_space/models/wallet_balance.dart';
import 'package:ssr_space/screens/lainnya/scan_draft_list_screen.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/ai_scan_note_builder.dart';
import 'package:ssr_space/services/app_categories.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/bill_split.dart';
import 'package:ssr_space/services/category_meta.dart';
import 'package:ssr_space/services/currency.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/offline_cache.dart';
import 'package:ssr_space/services/plan_limits.dart';
import 'package:ssr_space/services/quick_input_parse.dart';
import 'package:ssr_space/services/receipt_currency.dart';
import 'package:ssr_space/services/receipt_kind.dart';
import 'package:ssr_space/services/receipt_parse.dart';
import 'package:ssr_space/services/receipt_scan_service.dart';
import 'package:ssr_space/services/receipt_scan_validate.dart';
import 'package:ssr_space/services/split_store.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/tx_entry_logic.dart';
import 'package:ssr_space/services/tx_input_logic.dart';
import 'package:ssr_space/services/tx_validation.dart';
import 'package:ssr_space/services/vision_scan_service.dart';
import 'package:ssr_space/services/voice_native.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/services/wallet_usage.dart';
import 'package:ssr_space/utils/currency.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_amount_keypad.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_category_picker.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_category_row.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_dialogs.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_quick_bar.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_type_tabs.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_wallet_picker.dart';
import 'package:ssr_space/widgets/entry/receipt_draft_review.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_layout.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_save.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_state.dart';
import 'package:ssr_space/widgets/input_mode_sheet.dart';
import 'package:ssr_space/widgets/premium/glass_sheet.dart';
import 'package:ssr_space/widgets/scan_error_sheet.dart';
import 'package:ssr_space/widgets/success_lottie.dart';

export 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart'
    show TxBgWatermark, ssrFloatingInputDecoration;
export 'package:ssr_space/widgets/entry/ssr_entry_state.dart'
    show SsrEntryPrefill, evalSsrExpr;

/// Satu-satunya sheet catat/ubah transaksi (bersatu, tahap 2):
/// tombol utama, edit detail, riwayat, Mang AI, widget overlay
/// Keluar/Masuk/Transfer/scan/voice, tamu, share, tagihan rutin,
/// beranda shortcut — semua masuk sini, satu jalur simpan
/// [persistSsrTxWithId]. True bila pemanggil perlu muat ulang
/// (tersimpan/terhapus). Org kosong = pesan jujur, bukan gagal diam.
Future<bool> showSsrEntrySheet(
  BuildContext context, {
  SaasTransaction? editing,
  String? initialType,
  double? initialAmountIdr,
  String? initialCategory,
  String? initialWalletId,
  String? initialNote,
  String? initialTitle,
  SsrEntryPrefill? initialPrefill,
  bool autoScan = false,
  SsrEntryMode? initialMode,
}) async {
  var orgId = await activeOrgId();
  if (orgId.isEmpty && await guestModeActive()) orgId = guestOrgId;
  if (!context.mounted) return false;
  if (orgId.isEmpty) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('entry_no_org'))));
    return false;
  }
  final cached = orgId == guestOrgId ? null : WalletCache.peek(orgId);
  late final List<Wallet> wallets;
  var balances = <String, double>{};
  if (cached != null) {
    wallets = cached.wallets;
    balances = cached.balances;
    unawaited(refreshSsrWalletCache(orgId));
  } else {
    try {
      if (orgId == guestOrgId) {
        final store = await GuestStore.open();
        wallets = store.wallets();
        balances = store.balances();
      } else {
        final results = await Future.wait([
          WalletService().list(orgId),
          WalletService().balances(orgId).catchError(
                (_) => <WalletBalance>[],
              ),
        ]);
        wallets = results[0] as List<Wallet>;
        balances = {
          for (final b in (results[1] as List<WalletBalance>))
            b.walletId: b.balance,
        };
        WalletCache.store(orgId, wallets, balances);
      }
    } catch (_) {
      if (!context.mounted) return false;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('conn_error'))));
      return false;
    }
  }
  if (!context.mounted) return false;
  final sheet = SsrEntrySheet(
    orgId: orgId,
    wallets: wallets,
    balances: balances,
    editing: editing,
    initialType: initialType,
    initialAmountIdr: initialAmountIdr,
    initialCategory: initialCategory,
    initialWalletId: initialWalletId,
    initialNote: initialNote,
    initialTitle: initialTitle,
    initialPrefill: initialPrefill,
    autoScan: autoScan,
    initialMode: initialMode,
  );
  final size = MediaQuery.of(context).size;
  final layout = resolveSsrEntryLayout(
    width: size.width,
    height: size.height,
    textScale: MediaQuery.textScalerOf(context).scale(1),
  );
  String? res;
  if (layout.isDialog) {
    res = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: layout.dialogMaxWidth!,
            maxHeight: size.height * 0.92,
          ),
          child: sheet,
        ),
      ),
    );
  } else {
    res = await showGlassSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => GlassSheetScaffold(
        showHandle: false,
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height *
              (layout.compactHeight ? 0.98 : 0.93),
          child: sheet,
        ),
      ),
    );
  }
  if (!context.mounted || res == null) return false;
  if (res == 'deleted') {
    showSsrDeletedUndo(ScaffoldMessenger.of(context),
        orgId: orgId, tx: editing);
  } else if (editing != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr('tx_updated'))));
  } else {
    showSuccessFlash(context);
  }
  return true;
}

/// Snackbar hapus + Urungkan: simpan ulang snapshot transaksi yang
/// dihapus (id/kode baru, isi sama persis) lewat jalur simpan tunggal.
void showSsrDeletedUndo(
  ScaffoldMessengerState messenger, {
  required String orgId,
  required SaasTransaction? tx,
}) {
  messenger.showSnackBar(
    SnackBar(
      content: Text(tr('tx_deleted')),
      action: tx == null
          ? null
          : SnackBarAction(
              label: tr('entry_undo'),
              onPressed: () async {
                final day =
                    DateTime.tryParse(tx.date ?? '') ?? DateTime.now();
                final t = txCreatedAtTime(tx.createdAt);
                final err = await persistSsrTx(
                  orgId: orgId,
                  type: tx.type,
                  amountIdr: tx.amount,
                  walletId: tx.walletId,
                  toWalletId: tx.toWalletId,
                  category: tx.category,
                  title: tx.title,
                  tags: tx.tags,
                  note: tx.note,
                  day: day,
                  time: t == null
                      ? null
                      : TimeOfDay(hour: t.hour, minute: t.minute),
                  useTime: t != null,
                  currency: tx.currency,
                  amountOriginal: tx.amountOriginal,
                  amountTo: tx.amountTo,
                  fxRate: tx.fxRate,
                  feeAmount: tx.feeAmount,
                );
                if (err != null) {
                  messenger
                      .showSnackBar(SnackBar(content: Text(err)));
                }
              },
            ),
    ),
  );
}

/// Segarkan cache dompet diam-diam untuk pembukaan berikutnya.
Future<void> refreshSsrWalletCache(String orgId) async {
  try {
    final results = await Future.wait([
      WalletService().list(orgId),
      WalletService().balances(orgId).catchError((_) => <WalletBalance>[]),
    ]);
    WalletCache.store(orgId, results[0] as List<Wallet>, {
      for (final b in (results[1] as List<WalletBalance>)) b.walletId: b.balance,
    });
  } catch (_) {
    // best-effort: cache basi tetap dipakai, buka berikutnya coba lagi.
  }
}

/// Widget sheet bersatu. Publik supaya widget test bisa render
/// langsung tanpa backend (dompet/saldo disuntik).
class SsrEntrySheet extends StatefulWidget {
  final String orgId;
  final List<Wallet> wallets;
  final Map<String, double> balances;
  final SaasTransaction? editing;
  final String? initialType;
  final double? initialAmountIdr;
  final String? initialCategory;
  final String? initialWalletId;
  final String? initialNote;
  final String? initialTitle;
  final SsrEntryPrefill? initialPrefill;
  final bool autoScan;
  final SsrEntryMode? initialMode;

  const SsrEntrySheet({
    super.key,
    required this.orgId,
    required this.wallets,
    this.balances = const {},
    this.editing,
    this.initialType,
    this.initialAmountIdr,
    this.initialCategory,
    this.initialWalletId,
    this.initialNote,
    this.initialTitle,
    this.initialPrefill,
    this.autoScan = false,
    this.initialMode,
  });

  @override
  State<SsrEntrySheet> createState() => _SsrEntrySheetState();
}

class _SsrEntrySheetState extends State<SsrEntrySheet> {
  late SsrEntryFormState _f;
  final _titleC = TextEditingController();
  final _noteC = TextEditingController();
  final _quickC = TextEditingController();

  // Fokus field teks dipegang State + GlobalKey per field: pohon
  // sheet berubah saat keyboard sistem naik (header/tabs ikut
  // scroll, keypad <-> bar Simpan, mode layout bisa berganti) —
  // tanpa ini EditableText ter-unmount di tengah animasi keyboard,
  // fokus hilang, keyboard mental tertutup lagi (laporan +361).
  final _titleFocus = FocusNode();
  final _noteFocus = FocusNode();
  final _quickFocus = FocusNode();
  final _titleFieldKey = GlobalKey();
  final _noteFieldKey = GlobalKey();
  final _quickFieldKey = GlobalKey();
  bool _saving = false;
  bool _scanning = false;
  // Fase 1 +368: merchant hasil scan terakhir (untuk belajar alias
  // sesudah simpan terkonfirmasi) + penanda pilihan eksplisit user
  // yang tidak boleh ditimpa alias.
  String? _scanMerchant;
  bool _categoryTouched = false;
  bool _walletTouched = false;
  List<MerchantAlias> _aliases = const [];
  bool _saved = false;
  String? _formErr;
  String? _info;
  bool _draftRestored = false;

  // Ketik cepat: hasil baca ditahan sampai user menekan Pakai.
  Timer? _quickDeb;
  QuickInput? _quickParsed;
  String? _quickStatus;

  // Voice di dalam sheet (recognizer on-device -> bar ketik cepat).
  final _voice = VoiceNative();
  bool _listening = false;
  bool _voiceReady = false;
  Future<void>? _voiceInitFuture;
  int _voiceSession = 0;
  bool _gotFinal = false;
  String? _voiceErr;

  bool get _isEdit => widget.editing != null;
  int get _dec => kCurrencyDecimals(_f.currency);
  List<String> get _cats => appCategories.value;
  List<String> get _tagLabels => [
        tr('entry_tag_reimburse'),
        tr('entry_tag_split'),
        tr('entry_tag_cc'),
      ];

  Wallet? _walletById(String? id) {
    for (final w in widget.wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  Wallet? get _wallet => _walletById(_f.walletId);
  Wallet? get _toWallet => _walletById(_f.toWalletId);

  String get _draftKey => 'ssr_entry_draft_${widget.orgId}';

  @override
  void initState() {
    super.initState();
    _voiceInitFuture = _initVoiceOnce();
    _f = SsrEntryFormState();
    _initForm();
    // Fase 1 +368: pilihan awal dari pintu masuk = eksplisit,
    // alias scan tidak boleh menimpanya.
    _categoryTouched = _isEdit ||
        widget.initialCategory != null ||
        (widget.initialPrefill?.category?.isNotEmpty ?? false);
    _walletTouched = _isEdit ||
        widget.initialWalletId != null ||
        (widget.initialPrefill?.walletName?.trim().isNotEmpty ?? false);
    unawaited(() async {
      try {
        final aliases = await loadMerchantAliases();
        if (mounted) _aliases = aliases;
      } catch (_) {}
    }());
    _titleC.text = _f.title;
    _noteC.text = _f.note;
    if (widget.autoScan && !_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scan();
      });
    }
    final mode = widget.initialMode;
    if (mode != null && !_isEdit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (mode) {
          case SsrEntryMode.live:
            break;
          case SsrEntryMode.scanManual:
            _scan(ocrOnly: true);
          case SsrEntryMode.scanVision:
            _scan(visionOnly: true);
          case SsrEntryMode.voice:
            _toggleMic();
        }
      });
    }
    // Draft form tersimpan: hanya mode baru tanpa prefill apa pun,
    // supaya prefill pintu masuk tidak tertimpa draft lama.
    if (!_isEdit &&
        widget.initialPrefill == null &&
        widget.initialAmountIdr == null &&
        widget.initialNote == null &&
        !widget.autoScan) {
      unawaited(_restoreDraft());
    }
  }

  void _initForm() {
    final now = DateTime.now();
    _f.day = DateTime(now.year, now.month, now.day);
    _f.hour = now.hour;
    _f.minute = now.minute;
    final cats = _cats;
    _f.category = cats.contains('Belanja')
        ? 'Belanja'
        : (cats.isEmpty ? '' : cats.first);
    if (widget.wallets.isNotEmpty) {
      final chosen = widget.initialWalletId ??
          resolveDefaultWalletId(widget.wallets, defaultWalletId.value) ??
          sortSsrWallets(widget.wallets).first.id;
      _f.walletId = _walletById(chosen)?.id ?? widget.wallets.first.id;
      _f.currency = _wallet?.currency ?? 'IDR';
    }
    final e = widget.editing;
    if (e != null) {
      _f.type = e.type;
      final parsed = parseCategory(e.category ?? '');
      _f.category = parsed.top;
      _f.subcategory = parsed.sub ?? '';
      final legacy = parseLegacyNote(e.note);
      _f.title = e.title ?? legacy.title ?? '';
      _f.tags = [...(e.tags ?? legacy.tags)];
      _f.note = (e.title != null || e.tags != null)
          ? (e.note ?? '')
          : (legacy.note ?? '');
      _f.walletId = e.walletId ?? _f.walletId;
      _f.toWalletId = e.toWalletId;
      _f.day = DateTime.tryParse(e.date ?? '') ?? _f.day;
      final t = txCreatedAtTime(e.createdAt);
      if (t != null) {
        _f.useTime = true;
        _f.hour = t.hour;
        _f.minute = t.minute;
      }
      // Nominal asal eksak bila tersimpan; selain itu IDR kanonis
      // apa adanya (tidak ditafsir ulang ke mata uang dompet).
      if (e.currency != null && e.amountOriginal != null) {
        _f.currency = e.currency!;
        _f.digits =
            digitsFromMajor(e.amountOriginal!, dec: _dec);
      } else {
        _f.currency = 'IDR';
        _f.digits = digitsFromMajor(e.amount, dec: 0);
      }
      if (e.feeAmount != null && e.feeAmount! > 0) {
        _f.feeDigits = digitsFromMajor(e.feeAmount!, dec: _dec);
      }
      if (e.amountTo != null && e.amountTo! > 0) {
        final toDec = kCurrencyDecimals(_toWallet?.currency ?? 'IDR');
        _f.amountToDigits = digitsFromMajor(e.amountTo!, dec: toDec);
      }
      _f.amountTouched = false;
      return;
    }
    _f.type = widget.initialType ?? 'out';
    if (widget.initialCategory != null) {
      final parsed = parseCategory(widget.initialCategory!);
      _f.category = parsed.top;
      _f.subcategory = parsed.sub ?? '';
    }
    if (_f.isTransfer && _f.category != 'Transfer') {
      _f.category = 'Transfer';
      _f.subcategory = '';
    }
    _f.title = widget.initialTitle ?? '';
    _f.note = widget.initialNote ?? '';
    final p = widget.initialPrefill;
    if (p != null) {
      _f.type = p.type;
      if (p.category != null && p.category!.isNotEmpty) {
        final parsed = parseCategory(p.category!);
        _f.category = parsed.top;
        _f.subcategory = parsed.sub ?? '';
      }
      final wn = p.walletName?.trim().toLowerCase();
      if (wn != null && wn.isNotEmpty) {
        for (final w in widget.wallets) {
          if (w.name.toLowerCase() == wn) {
            _f.walletId = w.id;
            _f.currency = w.currency;
            break;
          }
        }
      }
      if (p.amountIdr > 0) {
        final major = CurrencyService.convertStrict(
              p.amountIdr,
              'IDR',
              _f.currency,
            ) ??
            p.amountIdr;
        _f.digits = digitsFromMajor(major, dec: _dec);
        _f.amountTouched = true;
      }
      if (p.title.isNotEmpty) _f.title = p.title;
      if (p.note.isNotEmpty) _f.note = p.note;
      if (p.dateTime != null) {
        _f.day = DateTime(
          p.dateTime!.year,
          p.dateTime!.month,
          p.dateTime!.day,
        );
        _f.hour = p.dateTime!.hour;
        _f.minute = p.dateTime!.minute;
      }
    } else if (widget.initialAmountIdr != null &&
        widget.initialAmountIdr! > 0) {
      final major = CurrencyService.convertStrict(
            widget.initialAmountIdr!,
            'IDR',
            _f.currency,
          ) ??
          widget.initialAmountIdr!;
      _f.digits = digitsFromMajor(major, dec: _dec);
      _f.amountTouched = true;
    }
  }

  Future<void> _restoreDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final draft = SsrEntryFormState.decodeDraft(
        prefs.getString(_draftKey),
      );
      if (draft == null || !draft.hasContent || !mounted) return;
      // Dompet draft yang sudah hilang tidak dipaksakan.
      if (_walletById(draft.walletId) == null) {
        draft.walletId = _f.walletId;
      }
      if (_walletById(draft.toWalletId) == null) draft.toWalletId = null;
      setState(() {
        _f = draft;
        _titleC.text = _f.title;
        _noteC.text = _f.note;
        _draftRestored = true;
      });
    } catch (_) {
      // best-effort: draft rusak = form kosong biasa.
    }
  }

  /// Draft form tersimpan saat sheet tertutup tanpa simpan.
  Future<void> _persistDraft() async {
    if (_saved || _isEdit) return;
    _f.title = _titleC.text;
    _f.note = _noteC.text;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_f.hasContent) {
        await prefs.setString(_draftKey, _f.encodeDraft());
      } else {
        await prefs.remove(_draftKey);
      }
    } catch (_) {
      // best-effort: gagal simpan draft tidak menghalangi tutup.
    }
  }

  Future<void> _clearDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
    } catch (_) {
      // best-effort.
    }
  }

  @override
  void dispose() {
    _quickDeb?.cancel();
    unawaited(_voice.stop());
    _titleC.dispose();
    _noteC.dispose();
    _quickC.dispose();
    _titleFocus.dispose();
    _noteFocus.dispose();
    _quickFocus.dispose();
    super.dispose();
  }

  // ---- Nominal ----
  double get _major => _f.calcMode
      ? (evalSsrExpr(_f.expr) ?? 0)
      : majorFromDigits(_f.digits, dec: _dec);

  /// Nominal IDR kanonis; null = kurs hilang (simpan ditolak jujur).
  /// Edit nominal tak disentuh = nominal lama persis.
  double? get _amountIdr {
    final e = widget.editing;
    if (e != null && !_f.amountTouched) return e.amount;
    return CurrencyService.toIdrStrict(_major, _f.currency);
  }

  double get _fee =>
      majorFromDigits(_f.feeDigits, dec: _dec);

  double? get _amountTo {
    if (!_f.isTransfer) return null;
    final toCur = _toWallet?.currency ?? 'IDR';
    if (toCur == _f.currency && _f.amountToDigits.isEmpty) return null;
    if (_f.amountToDigits.isEmpty) {
      // Beda mata uang tanpa isi manual: konversi kurs ketat.
      return CurrencyService.convertStrict(_major, _f.currency, toCur);
    }
    return majorFromDigits(
      _f.amountToDigits,
      dec: kCurrencyDecimals(toCur),
    );
  }

  String _grouped(String d) {
    if (d.isEmpty) return '0';
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i > 0 && (d.length - i) % 3 == 0) b.write('.');
      b.write(d[i]);
    }
    return b.toString();
  }

  String _digitsText(String digits, int dec) {
    if (dec <= 0) return _grouped(digits);
    final v = majorFromDigits(digits, dec: dec);
    final parts = v.toStringAsFixed(dec).split('.');
    return '${_grouped(parts[0])}.${parts[1]}';
  }

  String get _amountText {
    if (_f.target == SsrAmountTarget.fee) {
      return _digitsText(_f.feeDigits, _dec);
    }
    if (_f.target == SsrAmountTarget.amountTo) {
      return _digitsText(
        _f.amountToDigits,
        kCurrencyDecimals(_toWallet?.currency ?? 'IDR'),
      );
    }
    if (_f.calcMode) return _f.expr.isEmpty ? '0' : _f.expr;
    return _digitsText(_f.digits, _dec);
  }

  String get _currencySymbol {
    final code = _f.target == SsrAmountTarget.amountTo
        ? (_toWallet?.currency ?? 'IDR')
        : _f.currency;
    return currencyByCode(code).symbol.trim();
  }

  String _moneyLabel(double major, String code) =>
      formatMoney(major, code);

  // ---- Keypad / kalkulator ----
  void _pressDigit(String key) {
    setState(() {
      _formErr = null;
      if (_f.calcMode && _f.target == SsrAmountTarget.main) {
        _f.expr += key;
        _f.amountTouched = true;
      } else {
        _f.targetDigits = numpadAppend(_f.targetDigits, key);
      }
    });
  }

  void _pressDot() {
    setState(() {
      _formErr = null;
      if (_f.calcMode && _f.target == SsrAmountTarget.main) {
        if (!_f.expr.contains('.')) {
          _f.expr += _f.expr.isEmpty ? '0.' : '.';
        }
        _f.amountTouched = true;
      }
      // Buffer digit minor: desimal dari posisi digit, titik diabaikan.
    });
  }

  void _backspace() {
    setState(() {
      if (_f.calcMode && _f.target == SsrAmountTarget.main) {
        if (_f.expr.isNotEmpty) {
          _f.expr = _f.expr.substring(0, _f.expr.length - 1);
        }
        _f.amountTouched = true;
      } else {
        _f.targetDigits = numpadBackspace(_f.targetDigits);
      }
    });
  }

  void _clearTarget() {
    setState(() {
      if (_f.calcMode && _f.target == SsrAmountTarget.main) {
        _f.expr = '';
        _f.amountTouched = true;
      } else {
        _f.targetDigits = '';
      }
    });
  }

  bool _evaluateOrStay() {
    if (!_f.calcMode) return true;
    final v = evalSsrExpr(_f.expr);
    if (v == null || v.isNaN || v.isInfinite || v < 0) {
      _formErr = tr('entry_calc_err');
      return false;
    }
    _f.digits = digitsFromMajor(v, dec: _dec);
    _f.expr = '';
    _f.calcMode = false;
    _f.amountTouched = true;
    _formErr = null;
    return true;
  }

  void _toggleCalc() {
    setState(() {
      _formErr = null;
      _f.target = SsrAmountTarget.main;
      if (!_f.calcMode) {
        var s = majorFromDigits(_f.digits, dec: _dec).toString();
        if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
        _f.expr = _f.digits.isEmpty ? '' : s;
        _f.calcMode = true;
      } else {
        _evaluateOrStay();
      }
    });
  }

  void _pressOp(String op) {
    setState(() {
      _formErr = null;
      _f.target = SsrAmountTarget.main;
      if (!_f.calcMode) {
        // Masuk kalkulator dari nominal saat ini + operator.
        var s = majorFromDigits(_f.digits, dec: _dec).toString();
        if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
        _f.expr = _f.digits.isEmpty ? '' : s;
        _f.calcMode = true;
      }
      if (_f.expr.isEmpty) {
        if (op == '-') _f.expr = '-';
        return;
      }
      final last = _f.expr[_f.expr.length - 1];
      const ops = ['+', '-', '×', '÷'];
      if (ops.contains(last)) {
        _f.expr = _f.expr.substring(0, _f.expr.length - 1) + op;
      } else {
        _f.expr += op;
      }
      _f.amountTouched = true;
    });
  }

  // ---- Tipe / kategori ----
  void _switchType(String t) {
    if (_f.type == t) return;
    setState(() {
      final wasTransfer = _f.isTransfer;
      _f.type = t;
      _formErr = null;
      _f.target = SsrAmountTarget.main;
      if (t == 'transfer') {
        if (_f.category != 'Transfer') {
          _f.category = 'Transfer';
          _f.subcategory = '';
        }
        if (_f.toWalletId == _f.walletId) _f.toWalletId = null;
        _info = _isEdit ? tr('entry_type_changed') : null;
      } else if (wasTransfer) {
        if (_f.category == 'Transfer') {
          final cats = _cats;
          _f.category = cats.contains('Belanja')
              ? 'Belanja'
              : (cats.isEmpty ? '' : cats.first);
          _f.subcategory = '';
        }
        _info = _isEdit ? tr('entry_type_changed') : null;
      }
    });
  }

  List<String> get _subOptions =>
      subcategoryOptions(_f.category, current: _f.subcategory);

  Future<void> _openCategoryPicker() async {
    final pick = await showSsrCategoryPicker(
      context,
      categories: _f.isTransfer ? const ['Transfer'] : _cats,
      category: _f.category,
      subcategory: _f.subcategory,
    );
    if (pick == null || !mounted) return;
    setState(() {
      _f.category = pick.top;
      _f.subcategory = pick.sub;
      _categoryTouched = true;
      _formErr = null;
    });
  }

  Future<void> _addTag() async {
    final c = TextEditingController();
    final focus = FocusNode();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('entry_add_tag')),
        content: TextField(
          controller: c,
          focusNode: focus,
          autofocus: true,
          decoration: InputDecoration(hintText: tr('entry_tag_hint')),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(tr('entry_save')),
          ),
        ],
      ),
    );
    c.dispose();
    focus.dispose();
    final tag = value?.trim() ?? '';
    if (tag.isEmpty || !mounted) return;
    setState(() {
      if (!_f.hasTag(tag)) _f.tags.add(tag);
    });
  }

  // ---- Dompet & mata uang ----
  /// Ganti mata uang nominal dengan konversi jujur: angka
  /// sebelum/sesudah ditampilkan; kurs hilang = peringatan, batal.
  /// Return true bila mata uang jadi [code] (atau sudah sama).
  Future<bool> _changeCurrency(String code) async {
    if (code == _f.currency) return true;
    if (!_evaluateOrStay()) {
      setState(() {});
      return false;
    }
    final major = _major;
    if (major <= 0) {
      setState(() {
        _f.currency = code;
        _f.digits = '';
        _f.feeDigits = '';
      });
      return true;
    }
    final converted =
        CurrencyService.convertStrict(major, _f.currency, code);
    if (converted == null) {
      await showSsrFxMissing(context, currencyCode: code);
      return false;
    }
    final ok = await showSsrFxConfirm(
      context,
      beforeLabel: _moneyLabel(major, _f.currency),
      afterLabel: _moneyLabel(converted, code),
    );
    if (!ok || !mounted) return false;
    setState(() {
      final feeConverted = _fee > 0
          ? CurrencyService.convertStrict(_fee, _f.currency, code)
          : null;
      _f.currency = code;
      _f.digits = digitsFromMajor(converted, dec: _dec);
      _f.feeDigits = feeConverted == null
          ? ''
          : digitsFromMajor(feeConverted, dec: _dec);
      _f.amountTouched = true;
      _formErr = null;
    });
    return true;
  }

  Future<void> _pickCurrency() async {
    if (_f.target == SsrAmountTarget.amountTo) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) {
        final en = localeCode.value == 'en';
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final c in supportedCurrencies)
                ListTile(
                  title: Text('${c.code} · ${c.symbol.trim()}'),
                  subtitle: Text(en ? c.nameEn : c.nameId),
                  selected: c.code == _f.currency,
                  onTap: () => Navigator.pop(ctx, c.code),
                ),
            ],
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    await _changeCurrency(picked);
  }

  Future<void> _pickWallet({required bool to}) async {
    if (widget.wallets.isEmpty) return;
    final picked = await showSsrWalletPicker(
      context,
      wallets: widget.wallets,
      balances: widget.balances,
      selectedId: to ? _f.toWalletId : _f.walletId,
    );
    if (picked == null || !mounted) return;
    if (to) {
      setState(() {
        _f.toWalletId = picked;
        _formErr = null;
        // Nominal terima lama tak lagi cocok mata uang tujuan baru.
        _f.amountToDigits = '';
      });
      return;
    }
    final w = _walletById(picked);
    setState(() {
      _f.walletId = picked;
      _walletTouched = true;
      _formErr = null;
    });
    // Mata uang mengikuti dompet asal — lewat konversi jujur bila
    // nominal sudah terisi; user boleh batal (mata uang tetap).
    if (w != null && w.currency != _f.currency) {
      await _changeCurrency(w.currency);
    }
  }

  void _swapWallets() {
    setState(() {
      final a = _f.walletId;
      _f.walletId = _f.toWalletId;
      _f.toWalletId = a;
      _f.amountToDigits = '';
      _formErr = null;
    });
    final w = _wallet;
    if (w != null && w.currency != _f.currency) {
      unawaited(_changeCurrency(w.currency));
    }
  }

  // ---- Tanggal/jam ----
  Future<void> _pickDateTime() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _f.day,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _f.hour, minute: _f.minute),
    );
    if (!mounted) return;
    setState(() {
      _f.day = d;
      if (t != null) {
        _f.hour = t.hour;
        _f.minute = t.minute;
        _f.useTime = true;
      }
    });
  }

  String get _dateLabel {
    final m = _f.day.month.toString().padLeft(2, '0');
    final time =
        '${_f.hour.toString().padLeft(2, '0')}:${_f.minute.toString().padLeft(2, '0')}';
    return '${_f.day.day} ${tr('s$m')} · $time';
  }

  // ---- Ketik cepat ----
  void _onQuickChanged(String v) {
    _quickDeb?.cancel();
    _quickDeb = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _parseQuick(v);
    });
  }

  void _parseQuick(String v) {
    if (v.trim().isEmpty) {
      setState(() {
        _quickParsed = null;
        _quickStatus = null;
      });
      return;
    }
    final parsed = parseQuickInput(
      v,
      categories: _cats,
      wallets: [for (final w in widget.wallets) w.name],
    );
    // Fase 1 +368: transkrip suara/ketik cepat menyebut merchant
    // -> alias mengisi kategori/dompet yang masih kosong.
    final q = parsed == null
        ? null
        : () {
            final filled = applyAliasHint(
              text: v,
              aliases: _aliases,
              categories: _cats,
              wallets: [for (final w in widget.wallets) w.name],
              category: parsed.category,
              wallet: parsed.walletName,
            );
            return QuickInput(
              amount: parsed.amount,
              type: parsed.type,
              category: filled.category,
              walletName: filled.wallet,
              note: parsed.note,
            );
          }();
    setState(() {
      _quickParsed = q;
      if (q == null) {
        _quickStatus = tr('tx_quick_no');
      } else {
        final typeLabel = q.type == 'in'
            ? tr('tx_in')
            : (q.type == 'transfer' ? tr('tx_transfer') : tr('tx_out'));
        final what =
            (q.category == null || q.category!.isEmpty) ? q.note : q.category!;
        _quickStatus = tr('entry_quick_read').replaceFirst(
          '{a}',
          '$typeLabel · $what · ${amt(q.amount)}'
          '${q.walletName == null ? '' : ' · ${q.walletName}'}',
        );
      }
    });
  }

  void _applyQuick() {
    final q = _quickParsed;
    if (q == null) return;
    setState(() {
      _f.type = q.type;
      _f.calcMode = false;
      _f.expr = '';
      _f.target = SsrAmountTarget.main;
      final major =
          CurrencyService.convertStrict(q.amount, 'IDR', _f.currency) ??
              q.amount;
      _f.digits = digitsFromMajor(major, dec: _dec);
      _f.amountTouched = true;
      if (q.category != null && q.category!.isNotEmpty) {
        _f.category = q.category!;
        _f.subcategory = '';
      }
      if (_f.isTransfer) {
        _f.category = 'Transfer';
        _f.subcategory = '';
      }
      if (q.walletName != null) {
        final hit = matchWalletName(
          q.walletName!,
          [for (final w in widget.wallets) w.name],
        );
        if (hit != null) {
          for (final w in widget.wallets) {
            if (w.name == hit) {
              _f.walletId = w.id;
              break;
            }
          }
        }
      }
      if (q.note.trim().isNotEmpty) {
        _noteC.text = q.note;
        _f.note = q.note;
      }
      _formErr = null;
    });
  }

  // ---- Voice di dalam sheet ----
  Future<void> _initVoiceOnce() async {
    var ok = false;
    try {
      ok = await _voice.isAvailable();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _voiceReady = ok);
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _voice.stop();
      if (!_gotFinal) await Future.delayed(voiceStopGrace);
      _voiceSession++;
      if (mounted) setState(() => _listening = false);
      return;
    }
    await _voiceInitFuture;
    if (!mounted) return;
    if (!_voiceReady) {
      setState(() => _quickStatus = tr('vc_error'));
      return;
    }
    PermissionStatus st;
    try {
      st = await Permission.microphone.request();
    } catch (_) {
      if (mounted) setState(() => _quickStatus = tr('vc_error'));
      return;
    }
    if (!st.isGranted) {
      if (mounted) setState(() => _quickStatus = tr('vc_denied'));
      return;
    }
    if (!mounted) return;
    final session = ++_voiceSession;
    setState(() {
      _listening = true;
      _gotFinal = false;
      _quickStatus = tr('vc_listening');
    });
    void onVoiceResult(String words, bool finalResult) {
      if (!mounted || session != _voiceSession) return;
      _quickC.text = normalizeSpoken(words);
      _onQuickChanged(_quickC.text);
      if (finalResult) {
        _gotFinal = true;
        setState(() => _listening = false);
      }
    }

    final attempts = voiceLocaleAttempts('id-ID');
    var started = false;
    Future<void> startAttempt(int i) async {
      if (!mounted || session != _voiceSession || i >= attempts.length) {
        return;
      }
      final ok = await _voice.start(
        localeId: attempts[i],
        onResult: onVoiceResult,
        onError: (code) {
          if (!mounted || session != _voiceSession) return;
          if (voiceShouldRetryLocale(
            code,
            hasCaption: _quickC.text.trim().isNotEmpty,
            attempt: i,
            totalAttempts: attempts.length,
          )) {
            startAttempt(i + 1);
            return;
          }
          _voiceErr = code;
          setState(() {
            _listening = false;
            _quickStatus = tr(voiceErrorKey(code));
          });
        },
        onStatus: (s) {
          if (!mounted || session != _voiceSession) return;
          if (s == 'done') {
            setState(() {
              _listening = false;
              if (_quickC.text.trim().isEmpty) {
                _quickStatus = tr('vc_hear');
              }
            });
          }
        },
      );
      if (ok) {
        started = true;
      } else if (i < attempts.length - 1) {
        await startAttempt(i + 1);
      }
    }

    await startAttempt(0);
    if (!started && mounted) {
      final diag = formatMicDiagnostic(_voiceErr, null);
      final offlineHint = netOnline.value ? '' : ' · ${tr('vc_offline')}';
      setState(() {
        _listening = false;
        _quickStatus =
            '${tr('vc_error_detail').replaceFirst('{d}', diag)}$offlineHint';
      });
    }
  }

  // ---- Scan struk (vision AI + OCR on-device + draft tersimpan) ----
  Future<void> _scan({bool ocrOnly = false, bool visionOnly = false}) async {
    var wantDrafts = false;
    var useOcr = ocrOnly;
    final src = await showGlassDialog<ImageSource>(
      context: context,
      title: Text(tr('rcp_scan')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('mode_vision_s')),
          const SizedBox(height: 8),
          Text(
            tr('rcp_consent'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      actions: [
        if (!ocrOnly) ...[
          TextButton(
            onPressed: () => Navigator.pop(context, ImageSource.camera),
            child: Text('${tr('entry_scan_vision')} · ${tr('rcp_camera')}'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ImageSource.gallery),
            child: Text('${tr('entry_scan_vision')} · ${tr('rcp_gallery')}'),
          ),
        ],
        if (!visionOnly) ...[
          TextButton(
            onPressed: () {
              useOcr = true;
              Navigator.pop(context, ImageSource.camera);
            },
            child: Text('${tr('entry_scan_ocr')} · ${tr('rcp_camera')}'),
          ),
          TextButton(
            onPressed: () {
              useOcr = true;
              Navigator.pop(context, ImageSource.gallery);
            },
            child: Text('${tr('entry_scan_ocr')} · ${tr('rcp_gallery')}'),
          ),
        ],
        TextButton(
          onPressed: () {
            wantDrafts = true;
            Navigator.pop(context);
          },
          child: Text(tr('scan_drafts')),
        ),
      ],
    );
    if (wantDrafts) {
      await _openScanDrafts();
      return;
    }
    if (src == null || !mounted) return;
    if (useOcr) {
      await _runOcrScan(source: src);
    } else {
      await _runVisionScan(() => scanReceiptVision(src));
    }
  }

  Future<void> _openScanDrafts() async {
    final picked = await Navigator.of(context).push<ReceiptData>(
      MaterialPageRoute(builder: (_) => const ScanDraftListScreen()),
    );
    if (picked == null || !mounted) return;
    final data = await applyFxConversion(picked);
    if (!mounted) return;
    final scanNote = await buildScanNoteFor(data);
    if (!mounted) return;
    _applyScan(data, null, scanNote: scanNote);
    final warns = await validateReceiptData(data);
    unawaited(recordScanAmount(data));
    if (warns.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(warns.map((w) => w.message).join('\n'))),
      );
    }
  }

  Future<void> _finishScan(
    ReceiptData raw,
    String? aiCategory,
  ) async {
    final outcome = await reviewScanDraft(context, raw);
    if (!mounted) return;
    if (outcome.savedDraft) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('scan_draft_saved'))),
      );
      return;
    }
    if (outcome.data == null) return;
    final data = await applyFxConversion(outcome.data!);
    if (!mounted) return;
    final scanNote = await buildScanNoteFor(data);
    if (!mounted) return;
    _applyScan(data, aiCategory, scanNote: scanNote);
    final warns = await validateReceiptData(data);
    unawaited(recordScanAmount(data));
    if (warns.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(warns.map((w) => w.message).join('\n'))),
      );
    }
  }

  Future<void> _runVisionScan(
    Future<({ReceiptData data, String provider, String? category})?>
        Function() op,
  ) async {
    setState(() {
      _scanning = true;
      _formErr = null;
    });
    try {
      final out = await op();
      if (!mounted) return;
      setState(() => _scanning = false);
      if (out == null) return;
      await _finishScan(out.data, out.category);
    } on VisionScanException catch (e) {
      if (!mounted) return;
      setState(() => _scanning = false);
      if (e.trKey == 'q_ai_exceeded') {
        await requirePro(context, tr('q_ai_exceeded'));
        return;
      }
      final msg =
          e.detail == null ? tr(e.trKey) : '${tr(e.trKey)}\n${e.detail}';
      final act = await showScanErrorSheet(context, message: msg);
      if (!mounted) return;
      if (act == ScanErrorAction.retry && lastVisionPhotoBytes != null) {
        await _runVisionScan(
          () => scanReceiptVisionBytes(
            lastVisionPhotoBytes!,
            mimeType: lastVisionPhotoMime ?? 'image/jpeg',
          ),
        );
      } else if (act == ScanErrorAction.replace) {
        await _scan();
      } else {
        lastVisionPhotoBytes = null;
        lastVisionPhotoMime = null;
        setState(() => _formErr = msg);
      }
    }
  }

  Future<void> _runOcrScan({ImageSource? source, List<int>? bytes}) async {
    setState(() {
      _scanning = true;
      _formErr = null;
    });
    try {
      final r = bytes != null
          ? await scanReceiptBytes(bytes)
          : await scanReceipt(source!);
      if (!mounted) return;
      setState(() => _scanning = false);
      if (r == null) return;
      await _finishScan(r, null);
    } on ReceiptScanException catch (e) {
      if (!mounted) return;
      setState(() => _scanning = false);
      final msg =
          e.detail == null ? tr(e.trKey) : '${tr(e.trKey)}\n${e.detail}';
      final act = await showScanErrorSheet(context, message: msg);
      if (!mounted) return;
      if (act == ScanErrorAction.retry && lastOcrPhotoBytes != null) {
        await _runOcrScan(bytes: lastOcrPhotoBytes);
      } else if (act == ScanErrorAction.replace) {
        await _scan(ocrOnly: true);
      } else {
        lastOcrPhotoBytes = null;
        setState(() => _formErr = msg);
      }
    }
  }

  /// Prefill dari hasil struk; hasil baca sudah lewat review
  /// terstruktur, user tetap menekan Simpan sendiri.
  void _applyScan(ReceiptData r, String? aiCategory, {String? scanNote}) {
    // Fase 1 +368: merchant struk dicocokkan ke alias lokal
    // (jalur server/manual/OCR sama). Alias = nilai awal kategori
    // + dompet, tetap bisa diubah user sebelum Simpan.
    final merchant = (r.merchant ?? '').trim();
    _scanMerchant = merchant.isEmpty ? null : merchant;
    final aliasHit =
        merchant.isEmpty ? null : findAliasFor(merchant, _aliases);
    setState(() {
      if (aliasHit != null && !_walletTouched) {
        final walName = aliasWalletFor(
            aliasHit, [for (final w in widget.wallets) w.name]);
        if (walName != null) {
          for (final w in widget.wallets) {
            if (w.name == walName) {
              _f.walletId = w.id;
              _f.currency = w.currency;
              break;
            }
          }
        }
      }
      if (r.amount != null && r.amount! > 0) {
        _f.type = 'out';
        _f.calcMode = false;
        _f.expr = '';
        _f.target = SsrAmountTarget.main;
        final major =
            CurrencyService.convertStrict(r.amount!, 'IDR', _f.currency) ??
                r.amount!;
        _f.digits = digitsFromMajor(major, dec: _dec);
        _f.amountTouched = true;
      }
      if (r.date != null) _f.day = r.date!;
      final dt = r.detailText;
      _noteC.text = scanNote ??
          ((dt != null && dt.trim().isNotEmpty) ? dt : receiptNote(r));
      _f.note = _noteC.text;
      if ((r.merchant ?? '').trim().isNotEmpty &&
          _titleC.text.trim().isEmpty) {
        _titleC.text = r.merchant!.trim();
        _f.title = _titleC.text;
      }
      final cats = _cats;
      var sel = _categoryTouched
          ? _f.category
          : (cats.contains('Belanja')
              ? 'Belanja'
              : (cats.isEmpty ? '' : cats.first));
      final aliasCat =
          aliasHit == null ? null : aliasCategoryFor(aliasHit, cats);
      final aiCat = aiCategory?.trim();
      if (!_categoryTouched && aliasCat != null) {
        sel = aliasCat;
      } else if (!_categoryTouched &&
          aiCat != null &&
          aiCat.isNotEmpty &&
          cats.any((c) => c.trim().toLowerCase() == aiCat.toLowerCase())) {
        sel = cats
            .firstWhere((c) => c.trim().toLowerCase() == aiCat.toLowerCase());
      } else if (!_categoryTouched) {
        final sug = suggestReceiptCategory(
          merchant: r.merchant,
          items: r.items,
          categories: cats,
        );
        if (sug != null) sel = sug;
      }
      _f.category = sel;
      if (!_categoryTouched) _f.subcategory = '';
      _info = tr('entry_quick_read').replaceFirst(
        '{a}',
        '${tr('rcp_scan')} · ${r.amount == null ? '-' : amt(r.amount!)}',
      );
    });
  }

  // ---- Simpan / hapus ----
  String? get _saveHelper {
    if (_major <= 0) return tr('entry_helper_amount');
    if (_f.walletId == null) return tr('entry_helper_wallet');
    if (_f.isTransfer && _f.toWalletId == null) {
      return tr('entry_helper_towallet');
    }
    if (_f.isTransfer && _f.toWalletId == _f.walletId) {
      return tr('entry_helper_same');
    }
    return null;
  }

  bool get _saveEnabled => _saveHelper == null && !_saving;

  List<String> get _warnings {
    final out = <String>[];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_f.day.isAfter(today)) out.add(tr('entry_warn_future'));
    // Saldo tak cukup: peringatan, bukan blokir.
    final w = _wallet;
    final bal = w == null ? null : widget.balances[w.id];
    if (w != null && bal != null && _f.type != 'in' && _major > 0) {
      final outflow = CurrencyService.convertStrict(
        _major + _fee,
        _f.currency,
        w.currency,
      );
      if (outflow != null && outflow > bal) {
        out.add(tr('entry_warn_balance'));
      }
    }
    return out;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_evaluateOrStay()) {
      setState(() {});
      return;
    }
    final amountIdr = _amountIdr;
    if (amountIdr == null) {
      setState(() => _formErr = tr('tx_err_fx_missing'));
      return;
    }
    final invalid = validateTxInput(
      amount: amountIdr,
      walletId: _f.walletId,
      type: _f.type,
      toWalletId: _f.toWalletId,
    );
    if (invalid != null) {
      setState(() => _formErr = invalid);
      return;
    }
    if (_f.category.contains('>') || _f.subcategory.contains('>')) {
      setState(() => _formErr = tr('sub_sep_err'));
      return;
    }
    setState(() {
      _saving = true;
      _formErr = null;
    });
    _f.title = _titleC.text.trim();
    _f.note = _noteC.text.trim();
    final category = resolveCategoryValue(_f.category, _f.subcategory);
    final result = await persistSsrTxWithId(
      orgId: widget.orgId,
      type: _f.type,
      amountIdr: amountIdr,
      walletId: _f.walletId,
      toWalletId: _f.isTransfer ? _f.toWalletId : null,
      category: category,
      title: _f.title.isEmpty ? null : _f.title,
      tags: _f.tags.isEmpty ? null : List.of(_f.tags),
      note: _f.note.isEmpty ? null : _f.note,
      day: _f.day,
      time: TimeOfDay(hour: _f.hour, minute: _f.minute),
      useTime: _f.useTime,
      editingId: widget.editing?.id,
      currency: _f.currency,
      amountOriginal: _major,
      amountTo: _amountTo,
      // fee_amount = mata uang dompet asal (semantik tahap 1);
      // ketikan fee mengikuti mata uang sheet, konversi ketat.
      feeAmount: _fee > 0
          ? (CurrencyService.convertStrict(
                _fee,
                _f.currency,
                _wallet?.currency ?? _f.currency,
              ) ??
              _fee)
          : null,
    );
    if (!mounted) return;
    if (result.error != null) {
      setState(() {
        _saving = false;
        _formErr = result.error;
      });
      return;
    }
    _saved = true;
    // Fase 1 +368: transaksi scan terkonfirmasi mengajarkan alias
    // (merchant -> kategori/dompet final user), sama jalur chat.
    // Alias hanya hint; simpan tetap keputusan user di atas.
    final scanMerchant = _scanMerchant;
    if (scanMerchant != null && !_isEdit && _f.type == 'out') {
      try {
        await upsertMerchantAlias(
          sourceText: scanMerchant,
          category: category,
          wallet: _wallet?.name,
        );
        unawaited(syncMerchantAliases());
      } catch (_) {}
    }
    await _clearDraft();
    if (result.id != null) {
      await _linkSplit(result.id!, amountIdr);
    }
    if (!mounted) return;
    Navigator.pop(context, 'saved');
  }

  /// Chip Split menaut Patungan: buat/perbarui entitas patungan
  /// ber-txId transaksi ini (total + judul ikut transaksi).
  /// Peserta diatur di layar Patungan. Tamu: penanda saja.
  Future<void> _linkSplit(String txId, double amountIdr) async {
    final splitLabel = tr('entry_tag_split');
    final isSplit = _f.tags.any(
      (t) =>
          t.toLowerCase() == splitLabel.toLowerCase() ||
          t == 'Split Bill' ||
          t == 'Bagi tagihan',
    );
    if (!isSplit || widget.orgId == guestOrgId) return;
    try {
      final myId = SupabaseConfig.client.auth.currentUser?.id ?? '';
      if (myId.isEmpty) return;
      final splits = await loadSplits();
      final i = splits.indexWhere((s) => s.txId == txId);
      final title = _f.title.isNotEmpty
          ? _f.title
          : (_f.category.isEmpty ? splitLabel : _f.category);
      if (i >= 0) {
        final old = splits[i];
        splits[i] = SplitBill(
          id: old.id,
          title: title,
          txId: txId,
          total: amountIdr,
          payerId: old.payerId,
          shares: old.shares,
          settled: old.settled,
        );
      } else {
        if (splits.length >= maxSplits) return;
        splits.add(
          SplitBill(
            id: 'split-$txId',
            title: title,
            txId: txId,
            total: amountIdr,
            payerId: myId,
            shares: [SplitShare(userId: myId, amount: amountIdr)],
            settled: const {},
          ),
        );
      }
      await saveSplits(splits);
    } catch (_) {
      // best-effort: transaksi sudah tersimpan, tautan gagal tidak
      // boleh menggagalkan simpan; chip tag tetap terbaca saat edit.
    }
  }

  Future<void> _delete() async {
    final e = widget.editing;
    if (e == null || _saving) return;
    final name = _titleC.text.trim().isNotEmpty
        ? _titleC.text.trim()
        : (e.title ?? e.category ?? tr('entry_title_edit'));
    final ok = await showSsrDeleteConfirm(
      context,
      name: name,
      amountLabel: amt(e.amount),
      walletName: _wallet?.name ?? '-',
    );
    if (!ok || !mounted) return;
    setState(() {
      _saving = true;
      _formErr = null;
    });
    final err = await deleteSsrTx(orgId: widget.orgId, txId: e.id);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _formErr = err;
      });
      return;
    }
    _saved = true;
    Navigator.pop(context, 'deleted');
  }

  // ---- UI ----
  Widget _fieldBox({
    required String label,
    required Widget child,
    VoidCallback? onTap,
    bool active = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final box = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: ssrFieldDecoration(context, active: active),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: scheme.onSurfaceVariant,
            ),
          ),
          child,
        ],
      ),
    );
    if (onTap == null) return box;
    return GestureDetector(onTap: onTap, child: box);
  }

  Widget _titleDateRow(SsrEntryLayout layout) {
    final titleField = _fieldBox(
      label: tr('entry_title_label'),
      child: TextField(
        key: _titleFieldKey,
        controller: _titleC,
        focusNode: _titleFocus,
        decoration: InputDecoration(
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          isDense: true,
          hintText: tr('entry_title_hint'),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
        ),
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
    final dateField = _fieldBox(
      label: tr('entry_date_label'),
      onTap: _pickDateTime,
      child: Row(
        children: [
          const SsrEntryIcon('calendar', size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _dateLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (layout.stackFields) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          titleField,
          const SizedBox(height: 8),
          dateField,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleField),
        const SizedBox(width: 8),
        Expanded(child: dateField),
      ],
    );
  }

  Widget _noteField() {
    return _fieldBox(
      label: tr('entry_note_label'),
      child: TextField(
        key: _noteFieldKey,
        controller: _noteC,
        focusNode: _noteFocus,
        maxLines: 3,
        minLines: 1,
        decoration: InputDecoration(
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          isDense: true,
          hintText: tr('entry_note_hint'),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
        ),
        style: const TextStyle(fontSize: 14),
      ),
    );
  }

  Widget _transferExtras() {
    final scheme = Theme.of(context).colorScheme;
    final toCur = _toWallet?.currency ?? 'IDR';
    final showAmountTo = toCur != _f.currency;
    Widget mini(String label, String value, SsrAmountTarget target) {
      return Expanded(
        child: _fieldBox(
          label: label,
          active: _f.target == target,
          onTap: () => setState(() => _f.target = target),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        mini(
          '${tr('entry_fee')} (${_f.currency})',
          _digitsText(_f.feeDigits, _dec),
          SsrAmountTarget.fee,
        ),
        if (showAmountTo) ...[
          const SizedBox(width: 8),
          mini(
            '${tr('entry_amount_to')} ($toCur)',
            _f.amountToDigits.isEmpty
                ? (_amountTo == null
                    ? '-'
                    : _moneyLabel(_amountTo!, toCur))
                : _digitsText(
                    _f.amountToDigits,
                    kCurrencyDecimals(toCur),
                  ),
            SsrAmountTarget.amountTo,
          ),
        ],
      ],
    );
  }

  Widget _walletSection() {
    final scheme = Theme.of(context).colorScheme;
    if (widget.wallets.isEmpty) {
      return SsrEntryBanner(
        message: tr('entry_no_wallet'),
        isError: false,
      );
    }
    if (_f.isTransfer) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SsrWalletRow(
            wallet: _wallet,
            label: tr('entry_from_wallet'),
            placeholder: tr('txv_wallet'),
            balances: widget.balances,
            error: _f.walletId != null &&
                _f.walletId == _f.toWalletId,
            onTap: () => _pickWallet(to: false),
          ),
          Center(
            child: Material(
              color: scheme.onSurface,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _swapWallets,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: SsrEntryIcon(
                      'swap',
                      size: 22,
                      forceWhite:
                          scheme.brightness == Brightness.light,
                      forceBlack:
                          scheme.brightness == Brightness.dark,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SsrWalletRow(
            wallet: _toWallet,
            label: tr('entry_to_wallet'),
            placeholder: tr('txv_towallet'),
            balances: widget.balances,
            error: _f.walletId != null &&
                _f.walletId == _f.toWalletId,
            onTap: () => _pickWallet(to: true),
          ),
          const SizedBox(height: 8),
          SsrTransferCategoryChips(
            options: subcategoriesFor('Transfer'),
            subcategory: _f.subcategory,
            onSubcategory: (s) => setState(() => _f.subcategory = s),
            onOpenPicker: _openCategoryPicker,
          ),
          const SizedBox(height: 8),
          _transferExtras(),
        ],
      );
    }
    return SsrWalletRow(
      wallet: _wallet,
      label: tr('tx_f_wallet'),
      placeholder: tr('txv_wallet'),
      balances: widget.balances,
      selected: _wallet != null,
      onTap: () => _pickWallet(to: false),
    );
  }

  Widget _formColumn(SsrEntryLayout layout) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_isEdit) ...[
          SsrQuickBar(
            key: _quickFieldKey,
            controller: _quickC,
            focusNode: _quickFocus,
            readText: _quickStatus,
            canApply: _quickParsed != null,
            onChanged: _onQuickChanged,
            onApply: _applyQuick,
          ),
          const SizedBox(height: 12),
        ],
        if (_draftRestored) ...[
          Row(
            children: [
              Expanded(
                child: SsrEntryBanner(
                  message: tr('entry_draft_restored'),
                  isError: false,
                ),
              ),
              TextButton(
                onPressed: () async {
                  await _clearDraft();
                  if (!mounted) return;
                  setState(() {
                    _draftRestored = false;
                    _f = SsrEntryFormState(
                      category: _cats.contains('Belanja')
                          ? 'Belanja'
                          : (_cats.isEmpty ? '' : _cats.first),
                      walletId: widget.wallets.isEmpty
                          ? null
                          : sortSsrWallets(widget.wallets).first.id,
                    );
                    _f.currency = _wallet?.currency ?? 'IDR';
                    _titleC.clear();
                    _noteC.clear();
                  });
                },
                child: Text(tr('entry_draft_discard')),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (_formErr != null) ...[
          SsrEntryBanner(message: _formErr!),
          const SizedBox(height: 12),
        ],
        if (_info != null) ...[
          SsrEntryBanner(message: _info!, isError: false),
          const SizedBox(height: 12),
        ],
        if (!_f.isTransfer)
          SsrCategoryRow(
            categories: _cats,
            category: _f.category,
            subcategory: _f.subcategory,
            subOptions: _subOptions,
            tags: _f.tags,
            tagLabels: _tagLabels,
            tileSize: layout.categoryTile,
            onCategory: (c) => setState(() {
              _f.category = c;
              _categoryTouched = true;
              if (!subcategoriesFor(c).contains(_f.subcategory)) {
                _f.subcategory = '';
              }
            }),
            onSubcategory: (s) => setState(() => _f.subcategory = s),
            onTagToggle: (t) => setState(() => _f.toggleTag(t)),
            onOpenPicker: _openCategoryPicker,
            onAddTag: _addTag,
          ),
        if (!layout.twoColumn) ...[
          const SizedBox(height: 16),
          SsrAmountSection(
            amountText: _amountText,
            currencySymbol: _currencySymbol,
            baseFontSize: layout.amountFontSize,
            calcMode: _f.calcMode,
            error: _formErr != null && _major <= 0,
            onPickCurrency: _pickCurrency,
            onToggleCalc: _toggleCalc,
          ),
        ],
        const SizedBox(height: 14),
        _titleDateRow(layout),
        const SizedBox(height: 8),
        _noteField(),
        const SizedBox(height: 12),
        _walletSection(),
        for (final w in _warnings) ...[
          const SizedBox(height: 8),
          SsrEntryBanner(message: w, isError: false),
        ],
        if (_isEdit) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _saving ? null : _delete,
            icon: const SsrEntryIcon('trash', size: 20, red: true),
            label: Text(
              tr('tx_delete'),
              style: const TextStyle(color: Color(0xFFC0392B)),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              side: BorderSide(
                color: const Color(0xFFC0392B).withValues(alpha: 0.4),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr('entry_delete_hint'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _keypadBlock(SsrEntryLayout layout) {
    final scheme = Theme.of(context).colorScheme;
    final helper = _saveHelper;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (helper != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              helper,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        SsrAmountKeypad(
          keyHeight: layout.keyHeight,
          calcMode: _f.calcMode,
          saving: _saving,
          saveEnabled: _saveEnabled,
          saveLabel:
              _f.isTransfer ? tr('tx_transfer') : tr('entry_save'),
          onDigit: _pressDigit,
          onDot: _pressDot,
          onBackspace: _backspace,
          onClear: _clearTarget,
          onOperator: _pressOp,
          onEquals: () => setState(() => _evaluateOrStay()),
          onSave: _save,
        ),
      ],
    );
  }

  /// Bar Simpan sticky di atas keyboard sistem (keypad sembunyi).
  Widget _keyboardSaveBar() {
    final scheme = Theme.of(context).colorScheme;
    final summary =
        '${_f.isTransfer ? tr('tx_transfer') : (_f.type == 'in' ? tr('tx_in') : tr('tx_out'))}'
        ' · $_currencySymbol $_amountText'
        '${_wallet == null ? '' : ' · ${_wallet!.name}'}';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          top: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _saveHelper ?? summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Material(
            color: _saveEnabled
                ? scheme.onSurface
                : scheme.outlineVariant,
            borderRadius: BorderRadius.circular(99),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: _saveEnabled ? _save : null,
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Center(
                    child: _saving
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: scheme.surface,
                            ),
                          )
                        : Text(
                            _f.isTransfer
                                ? tr('tx_transfer')
                                : tr('entry_save'),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: scheme.surface,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final keyboardUp = media.viewInsets.bottom > 0;
    final title = _isEdit
        ? tr('entry_title_edit')
        : (_f.isTransfer
            ? tr('entry_title_transfer')
            : tr('entry_title_new'));
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_persistDraft());
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: Stack(
          children: [
            const TxBgWatermark(),
            LayoutBuilder(
              builder: (context, constraints) {
                // Tinggi acuan layout = tinggi sheet penuh, bukan
                // sisa di atas keyboard: mode layout tidak boleh
                // berganti (mis. jatuh ke dua-kolom landscape)
                // hanya karena keyboard sistem naik.
                final layout = resolveSsrEntryLayout(
                  width: constraints.maxWidth,
                  height:
                      constraints.maxHeight + media.viewInsets.bottom,
                  textScale: media.textScaler.scale(1),
                );
                final header = Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: layout.margin),
                  child: SsrEntryHeader(
                    title: title,
                    subtitle: tr('entry_subtitle'),
                    compact: layout.compactHeight,
                    showHandle: !layout.isDialog,
                    onClose: () => Navigator.pop(context),
                  ),
                );
                final tabs = Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: layout.margin),
                  child: SsrTypeTabs(
                    type: _f.type,
                    onChanged: _switchType,
                    onMic: _toggleMic,
                    onScan: () => _scan(),
                    listening: _listening,
                    scanning: _scanning,
                  ),
                );
                if (layout.twoColumn) {
                  return Column(
                    children: [
                      header,
                      const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 384,
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(
                                  layout.margin,
                                  4,
                                  8,
                                  12,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SsrTypeTabs(
                                      type: _f.type,
                                      onChanged: _switchType,
                                      onMic: _toggleMic,
                                      onScan: () => _scan(),
                                      listening: _listening,
                                      scanning: _scanning,
                                    ),
                                    const SizedBox(height: 12),
                                    _formColumn(layout),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 264,
                              // Kolom kanan ikut scroll: area pendek
                              // (keyboard naik/landscape) tidak overflow.
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(
                                  8,
                                  4,
                                  layout.margin,
                                  12,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SsrAmountSection(
                                      amountText: _amountText,
                                      currencySymbol: _currencySymbol,
                                      baseFontSize:
                                          layout.amountFontSize,
                                      calcMode: _f.calcMode,
                                      error:
                                          _formErr != null && _major <= 0,
                                      onPickCurrency: _pickCurrency,
                                      onToggleCalc: _toggleCalc,
                                    ),
                                    const SizedBox(height: 12),
                                    if (keyboardUp)
                                      _keyboardSaveBar()
                                    else
                                      _keypadBlock(layout),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                // Keyboard naik: header+tabs ikut scroll supaya area
                // sempit di atas keyboard tidak overflow; bar Simpan
                // tetap sticky di bawah.
                final content = keyboardUp
                    ? Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  header,
                                  const SizedBox(height: 10),
                                  tabs,
                                  const SizedBox(height: 8),
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: layout.margin,
                                    ),
                                    child: _formColumn(layout),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          _keyboardSaveBar(),
                        ],
                      )
                    : Column(
                  children: [
                    header,
                    const SizedBox(height: 10),
                    tabs,
                    const SizedBox(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          layout.margin,
                          4,
                          layout.margin,
                          4,
                        ),
                        child: _formColumn(layout),
                      ),
                    ),
                    if (layout.mode == SsrEntryLayoutMode.compact &&
                        !keyboardUp)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          tr('entry_scroll_hint'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (keyboardUp)
                      _keyboardSaveBar()
                    else
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          layout.margin - 4,
                          0,
                          layout.margin - 4,
                          media.viewPadding.bottom > 0 ? 4 : 8,
                        ),
                        child: _keypadBlock(layout),
                      ),
                  ],
                );
                if (layout.contentMaxWidth == null) return content;
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: layout.contentMaxWidth!,
                    ),
                    child: content,
                  ),
                );
              },
            ),
            if (_saving)
              const Positioned.fill(
                child: AbsorbPointer(child: SizedBox.expand()),
              ),
          ],
        ),
      ),
    );
  }
}
