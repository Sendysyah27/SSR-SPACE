import 'dart:convert';

/// State form SSR Entry Sheet: satu sumber kebenaran untuk semua
/// mode (baru/edit/transfer/tamu/draft) dan semua pintu masuk.
/// Murni Dart (tanpa widget) supaya draft + kalkulator bisa diuji.

/// Target keypad: nominal utama, biaya admin, atau nominal diterima.
enum SsrAmountTarget { main, fee, amountTo }

class SsrEntryFormState {
  String type; // 'out' | 'in' | 'transfer'
  String category;
  String subcategory;
  List<String> tags;
  String digits;
  bool calcMode;
  String expr;
  String currency;
  String? walletId;
  String? toWalletId;
  DateTime day;
  int hour;
  int minute;
  bool useTime;
  String title;
  String note;
  String feeDigits;
  String amountToDigits;
  SsrAmountTarget target;

  /// Nominal disentuh user sejak sheet dibuka (edit: false = nominal
  /// lama dipakai persis, tanpa round-trip kurs).
  bool amountTouched;

  SsrEntryFormState({
    this.type = 'out',
    this.category = '',
    this.subcategory = '',
    List<String>? tags,
    this.digits = '',
    this.calcMode = false,
    this.expr = '',
    this.currency = 'IDR',
    this.walletId,
    this.toWalletId,
    DateTime? day,
    this.hour = 0,
    this.minute = 0,
    this.useTime = false,
    this.title = '',
    this.note = '',
    this.feeDigits = '',
    this.amountToDigits = '',
    this.target = SsrAmountTarget.main,
    this.amountTouched = false,
  })  : tags = tags ?? <String>[],
        day = day ?? DateTime.now();

  bool get isTransfer => type == 'transfer';

  bool hasTag(String label) =>
      tags.any((t) => t.toLowerCase() == label.toLowerCase());

  void toggleTag(String label) {
    final i =
        tags.indexWhere((t) => t.toLowerCase() == label.toLowerCase());
    if (i >= 0) {
      tags.removeAt(i);
    } else {
      tags.add(label);
    }
  }

  /// Buffer digit target keypad aktif.
  String get targetDigits => switch (target) {
        SsrAmountTarget.main => digits,
        SsrAmountTarget.fee => feeDigits,
        SsrAmountTarget.amountTo => amountToDigits,
      };

  set targetDigits(String v) {
    switch (target) {
      case SsrAmountTarget.main:
        digits = v;
        amountTouched = true;
      case SsrAmountTarget.fee:
        feeDigits = v;
      case SsrAmountTarget.amountTo:
        amountToDigits = v;
    }
  }

  /// Ada isi berarti (untuk draft tersimpan saat sheet tertutup).
  bool get hasContent =>
      digits.isNotEmpty ||
      expr.isNotEmpty ||
      title.trim().isNotEmpty ||
      note.trim().isNotEmpty ||
      feeDigits.isNotEmpty ||
      amountToDigits.isNotEmpty ||
      tags.isNotEmpty;

  Map<String, dynamic> toDraftJson() => {
        'type': type,
        'category': category,
        'subcategory': subcategory,
        'tags': tags,
        'digits': digits,
        'currency': currency,
        'walletId': walletId,
        'toWalletId': toWalletId,
        'day': day.toIso8601String(),
        'hour': hour,
        'minute': minute,
        'useTime': useTime,
        'title': title,
        'note': note,
        'feeDigits': feeDigits,
        'amountToDigits': amountToDigits,
      };

  String encodeDraft() => jsonEncode(toDraftJson());

  /// Urai draft tersimpan; rusak/absen -> null (form kosong biasa).
  static SsrEntryFormState? decodeDraft(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      String s(String k) => (m[k] ?? '').toString();
      final type = s('type');
      return SsrEntryFormState(
        type: const {'out', 'in', 'transfer'}.contains(type) ? type : 'out',
        category: s('category'),
        subcategory: s('subcategory'),
        tags: [
          for (final t in (m['tags'] as List? ?? const []))
            if (t.toString().trim().isNotEmpty) t.toString().trim(),
        ],
        digits: s('digits'),
        currency: s('currency').isEmpty ? 'IDR' : s('currency'),
        walletId: s('walletId').isEmpty ? null : s('walletId'),
        toWalletId: s('toWalletId').isEmpty ? null : s('toWalletId'),
        day: DateTime.tryParse(s('day')) ?? DateTime.now(),
        hour: (m['hour'] as num?)?.toInt() ?? 0,
        minute: (m['minute'] as num?)?.toInt() ?? 0,
        useTime: m['useTime'] == true,
        title: s('title'),
        note: s('note'),
        feeDigits: s('feeDigits'),
        amountToDigits: s('amountToDigits'),
        amountTouched: true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Evaluasi ekspresi aritmetika sederhana: angka desimal + operator
/// `+ - × ÷` (juga terima `*` `/`). Presedensi standar: `×`/`÷` dulu,
/// lalu `+`/`-`. Mendukung minus unary di awal atau setelah operator.
/// Null bila ekspresi tak valid (termasuk bagi nol).
double? evalSsrExpr(String expr) {
  bool isOp(String t) =>
      t == '+' || t == '-' || t == '−' || t == '×' || t == '÷' || t == '*' || t == '/';
  final toks = <String>[];
  final buf = StringBuffer();
  void flush() {
    if (buf.isNotEmpty) {
      toks.add(buf.toString());
      buf.clear();
    }
  }

  for (var i = 0; i < expr.length; i++) {
    final ch = expr[i];
    if (isOp(ch)) {
      if ((ch == '-' || ch == '−') &&
          buf.isEmpty &&
          (toks.isEmpty || isOp(toks.last))) {
        buf.write('-');
        continue;
      }
      flush();
      toks.add(ch);
    } else if ((ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) ||
        ch == '.') {
      buf.write(ch);
    } else if (ch == ' ' || ch == ',') {
      continue;
    } else {
      return null;
    }
  }
  flush();
  if (toks.isEmpty) return null;

  final vals = <double>[];
  final ops = <String>[];
  for (final t in toks) {
    if (isOp(t)) {
      ops.add(t);
    } else {
      final v = double.tryParse(t);
      if (v == null) return null;
      vals.add(v);
    }
  }
  if (vals.isEmpty || vals.length != ops.length + 1) return null;

  var i = 0;
  while (i < ops.length) {
    final op = ops[i];
    if (op == '×' || op == '*' || op == '÷' || op == '/') {
      final a = vals[i];
      final b = vals[i + 1];
      double r;
      if (op == '×' || op == '*') {
        r = a * b;
      } else {
        if (b == 0) return null;
        r = a / b;
      }
      vals[i] = r;
      vals.removeAt(i + 1);
      ops.removeAt(i);
    } else {
      i++;
    }
  }
  var acc = vals[0];
  for (var j = 0; j < ops.length; j++) {
    final op = ops[j];
    if (op == '+') {
      acc += vals[j + 1];
    } else if (op == '-' || op == '−') {
      acc -= vals[j + 1];
    } else {
      return null;
    }
  }
  return acc;
}

/// Prefill dari luar sheet (draft suara, hasil scan OCR, share):
/// nominal IDR + field yang terbaca. Ditampilkan apa adanya di form,
/// user tetap yang menekan Simpan.
class SsrEntryPrefill {
  final double amountIdr;
  final String type;
  final String? category;
  final String? walletName;
  final String title;
  final String note;
  final DateTime? dateTime;

  const SsrEntryPrefill({
    required this.amountIdr,
    this.type = 'out',
    this.category,
    this.walletName,
    this.title = '',
    this.note = '',
    this.dateTime,
  });
}
