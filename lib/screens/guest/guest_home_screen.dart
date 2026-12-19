import 'package:flutter/material.dart';
import 'package:ssr_space/models/transaction.dart';
import 'package:ssr_space/screens/auth/auth_screen.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/session_service.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/mask.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/drib_card.dart';
import 'package:ssr_space/widgets/entry/ssr_entry_sheet.dart';
import 'package:ssr_space/widgets/tx_row.dart';

/// Beranda mode tamu (P0-3): catat + lihat + ubah/hapus transaksi
/// lokal, dompet Kas otomatis ada, banner ajakan daftar. Fitur cloud
/// (auto-track, budget, laporan, workspace) menunggu akun — batas
/// jujur mode coba, bukan app penuh diam-diam.
class GuestHomeScreen extends StatefulWidget {
  final SessionService session;
  const GuestHomeScreen({super.key, required this.session});

  @override
  State<GuestHomeScreen> createState() => _GuestHomeScreenState();
}

class _GuestHomeScreenState extends State<GuestHomeScreen> {
  GuestStore? _store;
  List<SaasTransaction> _txs = [];
  double _balance = 0;
  Map<String, String> _walletNames = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = await GuestStore.open();
    if (!mounted) return;
    setState(() {
      _store = store;
      _txs = store.transactions();
      _balance = store.totalBalance;
      _walletNames = {for (final w in store.wallets()) w.id: w.name};
    });
  }

  Future<void> _catat([SaasTransaction? editing]) async {
    final wasEmpty = _txs.isEmpty;
    final ok = await showSsrEntrySheet(context, editing: editing);
    if (!ok || !mounted) return;
    await _load();
    if (wasEmpty && editing == null && mounted) {
      // PIN/sinkron ditawarkan SETELAH catat pertama, bukan gerbang.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('gs_first_done'))),
      );
    }
  }

  Future<void> _register() async {
    await setGuestMigrationPending(true);
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AuthScreen(session: widget.session)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final secondary = DribTokens.secondaryOf(context);
    return Scaffold(
      backgroundColor: DribTokens.bgOf(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(tr('gs_title')),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _catat(),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          children: [
            DribCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('gs_balance'),
                    style: TextStyle(color: secondary, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    amt(_balance),
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            DribCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('gs_banner'),
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: _register,
                    child: Text(tr('gs_register')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_store == null)
              const Center(child: CircularProgressIndicator())
            else if (_txs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 48),
                child: Column(
                  children: [
                    Text(
                      tr('gs_empty_t'),
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('gs_empty_s'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: secondary, fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _catat(),
                      icon: const Icon(Icons.add),
                      label: Text(tr('wl_start')),
                    ),
                  ],
                ),
              )
            else
              for (final tx in _txs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TxRow(
                    tx: tx,
                    poster: true,
                    walletName: _walletNames[tx.walletId],
                    currentUserId: 'guest',
                    onTap: () => _catat(tx),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
