import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ssr_space/utils/strings.dart';

/// +364: konfirmasi 2x back untuk keluar app, HANYA di root shell.
///
/// Dipasang membungkus MainShell (satu-satunya route root sesudah
/// unlock). Dialog/sheet/sub-route di atasnya mengonsumsi back lebih
/// dulu secara otomatis; CatatActivity overlay punya PopScope sendiri;
/// LockScreen dikecualikan (back = keluar, bukan double-back).
/// Back pertama: pesan singkat. Back kedua <2 dtk: keluar.
/// Lewat jendela: timer reset, back berikutnya mulai dari awal lagi.
class DoubleBackGuard extends StatefulWidget {
  final Widget child;

  /// Suntik untuk tes; default keluar app sungguhan.
  final VoidCallback? onExit;

  /// Suntik jam untuk tes jendela 2 detik.
  final DateTime Function()? now;

  const DoubleBackGuard({super.key, required this.child, this.onExit, this.now});

  @override
  State<DoubleBackGuard> createState() => _DoubleBackGuardState();
}

class _DoubleBackGuardState extends State<DoubleBackGuard> {
  DateTime? _lastBack;
  static const window = Duration(seconds: 2);

  void _handleBack() {
    final now = (widget.now ?? DateTime.now)();
    final last = _lastBack;
    if (last != null && now.difference(last) < window) {
      _lastBack = null;
      (widget.onExit ?? SystemNavigator.pop)();
      return;
    }
    _lastBack = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(tr('back_exit_hint')),
          duration: window,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: widget.child,
    );
  }
}
