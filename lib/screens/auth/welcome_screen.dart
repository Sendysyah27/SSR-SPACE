import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ssr_space/screens/auth/auth_screen.dart';
import 'package:ssr_space/screens/auth/feature_intro_screen.dart';
import 'package:ssr_space/screens/guest/guest_home_screen.dart';
import 'package:ssr_space/services/fondasi_aman.dart';
import 'package:ssr_space/services/guest_store.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ssr_space/services/session_service.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/primary_button.dart';

/// Pintu masuk pengguna baru (P0-3): SATU layar sambutan menggantikan
/// consent 4 halaman + intro fitur 4 slide sebelum nilai pertama.
/// Tiga nilai inti + persetujuan ringkas, lalu pilihan:
/// "Mulai catat" (mode tamu, tanpa daftar) atau Masuk/Daftar.
class WelcomeScreen extends StatefulWidget {
  final SessionService session;
  const WelcomeScreen({super.key, required this.session});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _agree = false;
  bool _busy = false;

  Future<void> _recordConsent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('consent_v1', DateTime.now().toIso8601String());
    await markIntroSeen();
  }

  Future<void> _startGuest() async {
    if (!_agree || _busy) return;
    setState(() => _busy = true);
    await _recordConsent();
    await setGuestMode(true);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => GuestHomeScreen(session: widget.session),
      ),
    );
  }

  Future<void> _goAuth() async {
    if (!_agree || _busy) return;
    setState(() => _busy = true);
    await _recordConsent();
    if (!mounted) return;
    Navigator.pushReplacement(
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
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Text(
                tr('au_title'),
                style: TextStyle(
                  color: secondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                tr('wl_title'),
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 32,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 28),
              for (final key in ['wl_v1', 'wl_v2', 'wl_v3']) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle, size: 20, color: scheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(key),
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              const Spacer(),
              InkWell(
                onTap: () => setState(() => _agree = !_agree),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _agree,
                        onChanged: (v) => setState(() => _agree = v ?? false),
                      ),
                      Expanded(
                        child: Text(
                          tr('wl_consent'),
                          style: TextStyle(color: secondary, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse(privacyPolicyUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(tr('wl_privacy')),
                ),
              ),
              PrimaryButton(
                label: tr('wl_start'),
                loading: _busy,
                onPressed: _agree ? _startGuest : null,
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  tr('wl_start_hint'),
                  style: TextStyle(color: secondary, fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: TextButton(
                  onPressed: _agree ? _goAuth : null,
                  child: Text(tr('wl_login')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
