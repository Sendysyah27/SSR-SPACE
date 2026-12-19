import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ssr_space/services/catat_link.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/utils/org_prefs.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/screens/lainnya/nfc_cards_screen.dart';
import 'package:ssr_space/widgets/entry/ollo_entry_sheet.dart';
import 'package:ssr_space/widgets/tx_input_sheet.dart';
import 'package:ssr_space/widgets/entry/voice_draft_sheet.dart';

/// Mode catat tanpa PIN (+353, verdict Sendy 19 Des 04:36 WIB).
///
/// Dibuka HANYA dari CatatActivity (translucent, task terpisah,
/// excludeFromRecents) lewat rute awal /catat-voice, /catat-scan,
/// /catat-out, /catat-in, /catat-transfer, atau /catat-nfc (+355).
/// Layout transaksi melayang di atas launcher; selesai simpan atau
/// batal = activity ditutup, kembali ke launcher. Tidak ada navigasi
/// ke Beranda/data lain dari sini, saldo tidak ditampilkan, dan app
/// utama tetap terkunci PIN. Sheet suara rekaman-saja +336 dan scan
/// struk existing dipakai ulang persis.
class CatatOnlyScreen extends StatefulWidget {
  final String action; // catatAction* (voice/scan/out/in/transfer/nfc)
  const CatatOnlyScreen({super.key, required this.action});

  @override
  State<CatatOnlyScreen> createState() => _CatatOnlyScreenState();
}

class _CatatOnlyScreenState extends State<CatatOnlyScreen> {
  bool _started = false;
  bool _closing = false;
  String? _blocked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    await SystemNavigator.pop();
  }

  Future<void> _run() async {
    if (_started || !mounted) return;
    _started = true;
    // Sesi existing dipakai untuk simpan; tanpa sesi dan bukan tamu,
    // jangan buka sheet yang pasti gagal simpan — pesan jujur + tutup.
    final orgId = await activeOrgId();
    final hasSession = !SupabaseConfig.isConfigured ||
        SupabaseConfig.client.auth.currentSession != null;
    if (!mounted) return;
    if (orgId.isEmpty || (!hasSession && !await guestModeActive())) {
      setState(() => _blocked = tr('catat_need_login'));
      return;
    }
    if (!mounted) return;
    // +355: form/alur existing dipakai ulang persis — Keluar/Masuk/
    // transfer = openTxInputSheet yang sama dengan tombol widget
    // sebelumnya, NFC = NfcCardsScreen(autoScan) yang sama.
    switch (widget.action) {
      case catatActionVoice:
        await openOlloVoiceFlow(context);
      case catatActionScan:
        await showOlloEntrySheet(context, autoScan: true);
      case catatActionNfc:
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const NfcCardsScreen(autoScan: true),
          ),
        );
      default: // out | in | transfer
        await openTxInputSheet(context, initialType: widget.action);
    }
    if (!mounted) return;
    // Beri jeda singkat agar snackbar hasil simpan sempat terbaca,
    // lalu tutup activity: kembali ke launcher, bukan Beranda.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await _close();
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blocked;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: blocked == null
            ? const SizedBox.expand()
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Material(
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(blocked, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => unawaited(_close()),
                            child: Text(tr('close')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
