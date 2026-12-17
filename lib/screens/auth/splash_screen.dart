import 'package:flutter/material.dart';
import 'package:ssr_space/utils/diag_log.dart';
import 'package:app_links/app_links.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/services/pin_link_verify.dart';
import 'package:ssr_space/services/share_intake.dart';
import 'package:ssr_space/services/supabase_config.dart';
import 'package:ssr_space/services/session_service.dart';
import 'package:ssr_space/theme/app_icons.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/screens/auth/onboarding_screen.dart';
import 'package:ssr_space/screens/auth/feature_intro_screen.dart';
import 'package:ssr_space/screens/auth/lock_screen.dart';
import 'package:ssr_space/screens/auth/set_password_screen.dart';
import 'package:ssr_space/screens/shell/main_shell.dart';
import 'package:ssr_space/screens/auth/welcome_screen.dart';
import 'package:ssr_space/screens/guest/guest_home_screen.dart';
import 'package:ssr_space/screens/auth/force_update_screen.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:ssr_space/services/min_version_service.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:uuid/uuid.dart';
import 'package:ssr_space/screens/auth/intro_consent_screen.dart';
import 'package:ssr_space/screens/workspace/org_switcher_screen.dart';
import 'package:ssr_space/widgets/primary_button.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/state_views.dart';

class SplashScreen extends StatefulWidget {
  final SessionService session;
  final bool skipAuth;
  const SplashScreen({super.key, required this.session, this.skipAuth = false});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool failed = false;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
    _boot();
  }

  Future<void> _go(Widget w) async {
    if (!mounted) return;
    DiagLog.write('DIAG Splash _go ke ${w.runtimeType}');
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => w));
  }

  /// Tampilkan intro di atas splash, tunggu selesai (pop), lalu lanjut
  /// boot normal (cek workspace aktif -> buat/pilih -> Beranda).
  Future<void> _goIntroAndWait() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FeatureIntroScreen(
          onDone: () {
            if (mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }

  Future<void> _boot() async {
    setState(() => failed = false);
    try {
      // P0-1 kill-switch: versi di bawah minimum server -> wajib
      // update. Fail-open saat offline tanpa cache wajib.
      final mv = await checkMinVersion();
      if (!mounted) return;
      if (mv.blocked) {
        await _go(ForceUpdateScreen(
          minVersionName: mv.minVersionName,
          updateUrl: mv.updateUrl,
        ));
        return;
      }
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) return;
      // Link awal (mis. ketukan email lupa-password): tukar dulu sebelum
      // cek sesi — stream AppLinks bisa datang setelah boot lewat.
      try {
        final initial = await AppLinks().getInitialLink();
        if (initial != null) await PinLinkVerify.consume(initial);
      } catch (_) {}
      // Dingin quick-entry/share: titipkan ke antrean prefs SEDINI
      // mungkin (mencakup cabang PIN/lock di bawah). Tanpa sheet —
      // context splash mati setelah pushReplacement; MainShell
      // mengonsumsi + membuka sheet di bingkai pertama / tiap resume.
      await ShareIntake.stashCold();
      if (passwordRecovery.value) {
        await _go(SetPasswordScreen(session: widget.session));
        return;
      }
      if (SupabaseConfig.isConfigured) {
        if (!widget.skipAuth &&
            SupabaseConfig.client.auth.currentSession == null) {
          // P0-3: pengguna baru -> 1 layar sambutan (atau langsung
          // mode tamu bila sudah memilih Mulai catat sebelumnya).
          if (await guestModeActive()) {
            await _go(GuestHomeScreen(session: widget.session));
          } else {
            await _go(WelcomeScreen(session: widget.session));
          }
          return;
        }
      }
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getString('consent_v1') ?? '').isEmpty) {
        await _go(
          IntroConsentScreen(
            session: widget.session,
            skipAuth: widget.skipAuth,
          ),
        );
        return;
      }
      // Intro fitur terbaru: sekali saja (baru maupun lama), sebelum
      // buat/pilih workspace. Selesai -> lanjut alur normal di bawah.
      if (!await introSeen()) {
        await _goIntroAndWait();
        if (!mounted) return;
      }
      if (SupabaseConfig.isConfigured) {
        if ((prefs.getString('active_org_id') ?? '').isEmpty) {
          // Pengguna baru terdaftar: workspace + dompet Kas dibuatkan
          // otomatis, PIN tidak jadi gerbang (ditawarkan belakangan).
          // Pengguna lama tanpa workspace tetap ke pemilih seperti dulu.
          if (widget.session.isFirstRun && await _autoSetupNewUser(prefs)) {
            // lanjut ke MainShell di bawah
          } else {
            await _go(OrgSwitcherScreen(session: widget.session));
            return;
          }
        }
      }
      if (!mounted) return;
      if (widget.session.isFirstRun) {
        await _go(OnboardingScreen(session: widget.session));
        return;
      } else if (widget.session.hasPin) {
        await _go(LockScreen(session: widget.session));
        return;
      }
      await _go(MainShell(session: widget.session));
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  /// Setup otomatis pengguna baru: pakai workspace yang sudah ada
  /// (mis. undangan keluarga) atau buat workspace pribadi + Kas.
  /// Gagal apa pun -> false, pemanggil jatuh ke OrgSwitcher lama.
  Future<bool> _autoSetupNewUser(SharedPreferences prefs) async {
    try {
      final c = SupabaseConfig.client;
      final user = c.auth.currentUser;
      if (user == null) return false;
      final rows = await c
          .from('org_members')
          .select('org_id, organizations(id, name)')
          .eq('user_id', user.id);
      String orgId;
      String orgName;
      if (rows.isNotEmpty) {
        final org = rows.first['organizations'] as Map?;
        orgId = (org?['id'] ?? rows.first['org_id']).toString();
        orgName = (org?['name'] ?? '-').toString();
      } else {
        orgId = const Uuid().v4();
        orgName = 'Ruangku';
        await c.from('organizations').insert({
          'id': orgId,
          'name': orgName,
          'created_by': user.id,
        });
        await c.from('org_members').insert({
          'org_id': orgId,
          'user_id': user.id,
          'role': 'owner',
        });
        await WalletService().create(orgId, 'Kas', 'cash');
      }
      await prefs.setString('active_org_id', orgId);
      await prefs.setString('active_org_name', orgName);
      final email = user.email ?? '';
      final name = email.contains('@') ? email.split('@').first : 'Pengguna';
      await widget.session.completeOnboarding(name);
      if (!widget.session.hasPin) {
        await prefs.setBool('pin_offer_pending', true);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: DribTokens.bgOf(context),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: SsrSpace.xxl),
                  child: !failed
                      ? _SplashLoading(visible: _visible)
                      : _SplashError(onRetry: _boot),
                ),
              ),
            ),
            if (!failed) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0
                            ? scheme.primary
                            : DribTokens.borderOf(context),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 26),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bagian splash saat boot: wordmark + tagline (fade-in) + indikator muat.
class _SplashLoading extends StatelessWidget {
  final bool visible;
  const _SplashLoading({required this.visible});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: SsrMotion.base,
          curve: SsrMotion.curve,
          child: Column(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: DribTokens.borderOf(context),
                    width: 0.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  'SSR',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              const SizedBox(height: SsrSpace.lg),
              Text(
                tr('au_title'),
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: SsrSpace.md),
              Text(
                tr('sp_tagline'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DribTokens.secondaryOf(context),
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: SsrSpace.xxl),
        LoadingView(label: tr('sp_loading')),
      ],
    );
  }
}

/// Bagian splash saat gagal: ikon offline + pesan + tombol coba lagi.
class _SplashError extends StatelessWidget {
  final VoidCallback onRetry;
  const _SplashError({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DuoIcon(
          AppIcons.cloudOff,
          size: 40,
          color: DribTokens.secondaryOf(context),
        ),
        const SizedBox(height: SsrSpace.md),
        Text(
          tr('sp_err'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: SsrSpace.lg),
        PrimaryButton(label: tr('retry'), onPressed: onRetry),
      ],
    );
  }
}
