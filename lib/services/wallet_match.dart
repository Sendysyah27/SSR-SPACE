/// Pencocokan dompet untuk pelacakan notifikasi — SATU sumber kebenaran.
///
/// Dipakai jalur live ([NotifTrack.resolveWalletId]) DAN tampilan layar
/// "Pelacakan otomatis" (`_autoMatchLabel`), supaya keduanya tidak pernah
/// berbeda pendapat soal "dompet cocok".
///
/// Murni Dart (tanpa import flutter) agar bisa dites dengan `dart` polos.
///
/// Aturan produk yang dikunci (audit Blu vs BCA, 1 Des 2026):
/// Blu adalah bank digital TERPISAH dari BCA — satu dompet = satu rekening.
/// Dompet bernama "Blue Bca" cocok untuk label BCA DAN Blu sekaligus
/// (keduanya `contains`), jadi pemakaian [matchWalletName] saja tidak
/// cukup: pemanggil WAJIB cek [walletClaimConflict] dan menahan insert
/// (kembalikan null) bila satu dompet diklaim 2+ label.
///
/// [matchWalletName] mengembalikan **id** dompet (bukan nama), atau null.
library;

/// Alias label app -> potongan nama dompet yang dicari (putaran 3).
///
/// - `'mybca'` TIDAK punya alias ke `'bca'` lagi: myBCA tidak boleh
///   menumpang dompet BCA.
/// - `'blu'` hanya `['blu']`: frasa `'bca digital'` dihapus, terlalu dekat
///   dengan `'bca'` sehingga dompet BCA bisa dicocokkan ke Blu.
const Map<String, List<String>> walletAliases = {
  'livin mandiri': ['mandiri'],
  'blu': ['blu'],
  'gopay': ['gopay', 'gojek'],
  'shopeepay': ['shopee'],
};

/// Cocokkan [label] app (mis. `'BCA'`, `'Blu'`, `'myBCA'`) ke satu dompet.
///
/// Tiga putaran, sesuai urutan:
/// 1. Nama persis (case-insensitive): dompet bernama "BCA" selalu menang
///    untuk label BCA atas dompet "Blue Bca".
/// 2. Nama dompet mengandung label (`contains`): "Blue Bca" mengandung
///    `'bca'` dan `'blu'`.
/// 3. Alias ([walletAliases]): nama dompet mengandung salah satu alias
///    label itu.
///
/// Mengembalikan id dompet yang cocok, atau null bila tidak ada.
String? matchWalletName(
  String label,
  List<({String id, String name})> wallets,
) {
  final target = label.trim().toLowerCase();
  if (target.isEmpty || wallets.isEmpty) return null;
  // Putaran 1 — nama persis.
  for (final w in wallets) {
    if (w.name.trim().toLowerCase() == target) return w.id;
  }
  // Putaran 2 — nama dompet mengandung label.
  for (final w in wallets) {
    final n = w.name.toLowerCase();
    if (n.isNotEmpty && n.contains(target)) return w.id;
  }
  // Putaran 3 — alias.
  for (final key in walletAliases[target] ?? const <String>[]) {
    final k = key.toLowerCase();
    for (final w in wallets) {
      if (w.name.toLowerCase().contains(k)) return w.id;
    }
  }
  return null;
}

/// True bila dompet hasil match [label] ini JUGA cocok untuk label lain.
///
/// Dipakai untuk mendeteksi corong dompet (mis. dompet "Blue Bca" cocok
/// untuk BCA dan Blu sekaligus). [allLabels] = semua label app terpantau
/// ([watchedApps] di `notif_parse.dart`); label itu sendiri dilewati.
/// Bila true, pemanggil harus menahan insert dan meminta pemetaan
/// eksplisit, bukan diam-diam memilih dompet itu.
bool walletClaimConflict(
  String label,
  List<({String id, String name})> wallets,
  List<String> allLabels,
) {
  final mine = matchWalletName(label, wallets);
  if (mine == null) return false;
  final target = label.trim().toLowerCase();
  for (final other in allLabels) {
    if (other.trim().toLowerCase() == target) continue;
    if (matchWalletName(other, wallets) == mine) return true;
  }
  return false;
}
