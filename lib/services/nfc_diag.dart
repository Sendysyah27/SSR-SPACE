// DIAGNOSTIK SEMENTARA (build 2.84.0+314) — hapus bersama markernya di
// build fix. Hanya label langkah; TANPA nominal/UID/URL/path-data.
import 'dart:io';

void nfcDiag(String label) {
  try {
    final f = File('/sdcard/ssr-nfc-diag.log');
    f.writeAsStringSync('[$label]\n', mode: FileMode.append);
  } catch (_) {
    // best-effort: diagnostik tak boleh jadi sumber crash baru.
  }
}
