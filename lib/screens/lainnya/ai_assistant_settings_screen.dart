import 'package:flutter/material.dart';

import 'package:ssr_space/services/ai_context.dart';
import 'package:ssr_space/services/ai_memory.dart';
import 'package:ssr_space/services/ai_memory_sync.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/ai_persona.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/theme/dribbble_tokens.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/ai_provider_settings.dart';
import 'package:ssr_space/widgets/drib_card.dart';
import 'package:ssr_space/widgets/nav_tile.dart';

// Layar Pengaturan Asisten khusus (batch 285 tahap D, pola route
// /ai-assistant/settings SSR): mengumpulkan personalisasi + izin
// akses data + ringkasan memori yang sebelumnya tersebar di sheet
// Memori AI ke satu layar, dibuka dari header Mode Asisten. Kunci
// prefs TIDAK berubah (tanpa migrasi data).

class AiAssistantSettingsScreen extends StatefulWidget {
  const AiAssistantSettingsScreen({super.key});

  @override
  State<AiAssistantSettingsScreen> createState() =>
      _AiAssistantSettingsScreenState();
}

class _AiAssistantSettingsScreenState
    extends State<AiAssistantSettingsScreen> {
  AiPersonaPrefs _persona = const AiPersonaPrefs();
  bool _dataChoice = false;
  List<String> _facts = const [];
  List<String> _summaries = const [];
  List<MerchantAlias> _aliases = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    // Tarik memori terbaru dari HP lain dulu (+369) supaya daftar
    // yang tampil hasil gabung; timeout 8 dtk, offline tetap tampil
    // lokal. Sync yang timeout lanjut di latar (tidak dibatalkan).
    try {
      await syncAiMemory().timeout(const Duration(seconds: 8));
    } catch (_) {
      // best-effort: sync lambat/gagal = tampilkan memori lokal.
    }
    final persona = await loadAiPersona();
    final facts = await loadAiMemory();
    final summaries = await loadAiSummaries();
    // Fase 1 +368: daftar kebiasaan merchant (alias) untuk
    // dilihat/dihapus user. Tersering dulu.
    final aliases = await loadMerchantAliases()
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0
            ? byCount
            : b.lastUsed.compareTo(a.lastUsed);
      });
    bool choice = false;
    try {
      choice = await aiDataChoice() ?? false;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _persona = persona;
      _facts = facts;
      _summaries = summaries;
      _aliases = aliases;
      _dataChoice = choice;
    });
  }

  Future<void> _askText(String title, String initial,
      Future<void> Function(String) onSave) async {
    final c = TextEditingController(text: initial);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: tr('ai_set_empty'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('ai_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('save')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await onSave(c.text);
      await _reload();
    }
  }

  Future<void> _confirmDeleteAlias(MerchantAlias a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('chat_mem_alias_del_t')),
        content: Text(
            tr('chat_mem_alias_del_s').replaceFirst('{m}', a.key)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(tr('ai_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('ai_del_ok')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await removeMerchantAlias(a.key);
    await _reload();
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : DribTokens.navy,
          ),
        ),
        const SizedBox(height: SsrSpace.sm),
        DribCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
        const SizedBox(height: SsrSpace.md),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DribTokens.bgOf(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const SsrBackButton(),
        title: Text(
          tr('ai_aset_title'),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : DribTokens.navy,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(SsrSpace.md),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: SsrSpace.md),
            child: Text(
              tr('chat_mem_sync_s'),
              style: TextStyle(
                fontSize: 11.5,
                color: DribTokens.secondaryOf(context),
              ),
            ),
          ),
          _section(tr('ai_prov_t'), const [AiProviderSettings()]),
          _section(tr('ai_set_persona'), [
            Wrap(
              spacing: SsrSpace.xs,
              children: [
                for (final e in kAiPersonaStyles.entries)
                  ChoiceChip(
                    label: Text(tr('ai_persona_${e.key}')),
                    selected: _persona.persona == e.key,
                    selectedColor: Theme.of(context).colorScheme.primary,
                    checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                    side: const BorderSide(color: DribTokens.border),
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _persona.persona == e.key
                          ? Theme.of(context).colorScheme.onPrimary
                          : DribTokens.secondaryOf(context),
                    ),
                    onSelected: (_) async {
                      await saveAiPersona(
                          _persona.copyWith(persona: e.key));
                      await _reload();
                    },
                  ),
              ],
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  gradient: DribTokens.balanceGradient,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome,
                    size: 19, color: Colors.white),
              ),
              title: Text(
                tr('ai_set_nickname'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DribTokens.inkOf(context),
                ),
              ),
              subtitle: Text(
                _persona.nickname.isEmpty
                    ? tr('ai_set_empty')
                    : _persona.nickname,
                style: TextStyle(
                  fontSize: 11.5,
                  color: DribTokens.secondaryOf(context),
                ),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _askText(
                tr('ai_set_nickname'),
                _persona.nickname,
                (v) => saveAiPersona(
                    _persona.copyWith(nickname: v.trim())),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                tr('ai_set_custom'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DribTokens.inkOf(context),
                ),
              ),
              subtitle: Text(
                _persona.customInstruction.isEmpty
                    ? tr('ai_set_empty')
                    : _persona.customInstruction,
                style: TextStyle(
                  fontSize: 11.5,
                  color: DribTokens.secondaryOf(context),
                ),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _askText(
                tr('ai_set_custom'),
                _persona.customInstruction,
                (v) => saveAiPersona(
                    _persona.copyWith(customInstruction: v.trim())),
              ),
            ),
          ]),
          _section(tr('ai_aset_data'), [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                tr('ai_aset_data'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DribTokens.inkOf(context),
                ),
              ),
              subtitle: Text(
                tr('ai_aset_data_s'),
                style: TextStyle(
                  fontSize: 11.5,
                  color: DribTokens.secondaryOf(context),
                ),
              ),
              value: _dataChoice,
              onChanged: (v) async {
                try {
                  await setAiDataChoice(v);
                } catch (_) {}
                if (mounted) setState(() => _dataChoice = v);
              },
            ),
          ]),
          _section(tr('chat_mem_facts_t'), [
            if (_facts.isEmpty)
              Text(tr('chat_mem_empty'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DribTokens.secondaryOf(context),
                  )),
            for (var i = 0; i < _facts.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _facts[i],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DribTokens.inkOf(context),
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    await removeAiMemory(_facts[i]);
                    await _reload();
                  },
                ),
              ),
            ],
          ]),
          _section(tr('chat_mem_alias_t'), [
            Text(
              tr('chat_mem_alias_s'),
              style: TextStyle(
                fontSize: 11.5,
                color: DribTokens.secondaryOf(context),
              ),
            ),
            const SizedBox(height: SsrSpace.sm),
            if (_aliases.isEmpty)
              Text(tr('chat_mem_alias_empty'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DribTokens.secondaryOf(context),
                  )),
            for (var i = 0; i < _aliases.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _aliases[i].key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: DribTokens.inkOf(context),
                  ),
                ),
                subtitle: Text(
                  [
                    if ((_aliases[i].category ?? '').isNotEmpty)
                      _aliases[i].category!,
                    if ((_aliases[i].wallet ?? '').isNotEmpty)
                      _aliases[i].wallet!,
                    '${_aliases[i].count}x',
                  ].join(' \u2022 '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: DribTokens.secondaryOf(context),
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () => _confirmDeleteAlias(_aliases[i]),
                ),
              ),
            ],
          ]),
          _section(tr('chat_mem_sum_t'), [
            if (_summaries.isEmpty)
              Text(tr('chat_mem_empty'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DribTokens.secondaryOf(context),
                  )),
            for (var i = 0; i < _summaries.length; i++) ...[
              if (i > 0)
                const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _summaries[i],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: DribTokens.inkOf(context),
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: () async {
                    await removeAiSummary(_summaries[i]);
                    await _reload();
                  },
                ),
              ),
            ],
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                side: BorderSide(
                    color: Theme.of(context).colorScheme.error),
              ),
              onPressed: () async {
                await clearAiMemory();
                await clearAiSummaries();
                await _reload();
              },
              child: Text(tr('chat_mem_clear')),
            ),
          ]),
        ],
      ),
    );
  }
}
