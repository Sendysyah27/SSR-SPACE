import 'package:flutter/material.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/primary_button.dart';
import 'package:url_launcher/url_launcher.dart';

/// Layar wajib update (min-version kill-switch P0-1). Data lokal
/// tidak dihapus; pengguna diarahkan mengunduh versi terbaru.
class ForceUpdateScreen extends StatelessWidget {
  final String minVersionName;
  final String updateUrl;
  const ForceUpdateScreen({
    super.key,
    this.minVersionName = '',
    this.updateUrl = '',
  });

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
              Icon(Icons.system_update, size: 44, color: scheme.primary),
              const SizedBox(height: 20),
              Text(
                tr('fu_title'),
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 28,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                minVersionName.isEmpty
                    ? tr('fu_body')
                    : '${tr('fu_body')} (${tr('fu_min')} $minVersionName)',
                style: TextStyle(color: secondary, fontSize: 15, height: 1.5),
              ),
              const Spacer(),
              PrimaryButton(
                label: tr('fu_button'),
                onPressed: updateUrl.isEmpty
                    ? null
                    : () => launchUrl(
                          Uri.parse(updateUrl),
                          mode: LaunchMode.externalApplication,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
