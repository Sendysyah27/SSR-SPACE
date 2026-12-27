import 'package:flutter/material.dart';

import 'package:ssr_space/services/ai_context.dart';
import 'package:ssr_space/services/ai_finance_profile.dart';
import 'package:ssr_space/services/ai_memory.dart';
import 'package:ssr_space/services/ai_memory_sync.dart';
import 'package:ssr_space/services/ai_merchant_alias.dart';
import 'package:ssr_space/services/ai_persona.dart';
import 'package:ssr_space/services/app_settings.dart';
import 'package:ssr_space/services/wallet_service.dart';
import 'package:ssr_space/utils/org_prefs.dart';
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
  AiFinanceProfile _profile = const AiFinanceProfile();
  String? _defaultWalletName;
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
    final profile = await loadAiFinanceProfile();
    // Dompet utama dirujuk dari konsep dompet default yang sudah
    // ada (app_settings.defaultWalletId), bukan konsep baru (+371).
    String? defaultWalletName;
    try {
      final orgId = await activeOrgId();
      if (orgId.isNotEmpty && defaultWalletId.value.isNotEmpty) {
        final wallets = await WalletService()
            .list(orgId)
            .timeout(const Duration(seconds: 5));
        for (final w in wallets) {
          if (w.id == defaultWalletId.value) defaultWalletName = w.name;
        }
      }
    } catch (_) {}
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
      _profile = profile;
      _defaultWalletName = defaultWalletName;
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

  bool get _english => localeCode.value == 'en';

  Future<void> _saveProfile(AiFinanceProfile p) async {
    await saveAiFinanceProfile(p);
    await _reload();
  }

  /// Dialog pilihan satu dari daftar label; return indeks terpilih.
  Future<int?> _pickOption(String title, List<String> labels) {
    return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (var i = 0; i < labels.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(labels[i]),
                  onTap: () => Navigator.pop(ctx, i),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('ai_cancel')),
          ),
        ],
      ),
    );
  }

  Future<void> _editPayday() async {
    final labels = [
      tr('ai_prof_payday_end'),
      for (var d = 1; d <= 31; d++)
        tr('ai_prof_payday_day').replaceFirst('{d}', '$d'),
    ];
    final i = await _pickOption(tr('ai_prof_payday'), labels);
    if (i == null || !mounted) return;
    await _saveProfile(
      AiFinanceProfile(
        paydayDay: i == 0 ? null : i,
        paydayEndOfMonth: i == 0,
        incomePattern: _profile.incomePattern,
        savingsTargetAmount: _profile.savingsTargetAmount,
        savingsTargetPercent: _profile.savingsTargetPercent,
        budgetStyle: _profile.budgetStyle,
        fixedExpenses: _profile.fixedExpenses,
      ),
    );
  }

  Future<void> _editIncome() async {
    final i = await _pickOption(tr('ai_prof_income'), [
      tr('ai_prof_income_tetap'),
      tr('ai_prof_income_tidak'),
    ]);
    if (i == null || !mounted) return;
    await _saveProfile(
      _profile.mergedWith(
        AiFinanceProfile(incomePattern: i == 0 ? 'tetap' : 'tidak_tetap'),
      ),
    );
  }

  Future<void> _editBudgetStyle() async {
    final i = await _pickOption(tr('ai_prof_budget'), [
      tr('ai_prof_budget_ketat'),
      tr('ai_prof_budget_santai'),
      tr('ai_prof_budget_lihat'),
    ]);
    if (i == null || !mounted) return;
    await _saveProfile(
      _profile.mergedWith(
        AiFinanceProfile(
          budgetStyle: const ['ketat', 'santai', 'lihat_dulu'][i],
        ),
      ),
    );
  }

  Future<void> _editTarget() async {
    var percent = _profile.savingsTargetPercent != null;
    final c = TextEditingController(
      text:
          (_profile.savingsTargetAmount ?? _profile.savingsTargetPercent)
              ?.toString() ??
          '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(tr('ai_prof_target')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: SsrSpace.xs,
                children: [
                  ChoiceChip(
                    label: Text(tr('ai_prof_target_amount')),
                    selected: !percent,
                    onSelected: (_) => setLocal(() => percent = false),
                  ),
                  ChoiceChip(
                    label: Text(tr('ai_prof_target_percent')),
                    selected: percent,
                    onSelected: (_) => setLocal(() => percent = true),
                  ),
                ],
              ),
              const SizedBox(height: SsrSpace.sm),
              TextField(
                controller: c,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: tr('ai_prof_target_hint'),
                  suffixText: percent ? '%' : null,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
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
      ),
    );
    final digits = c.text.replaceAll(RegExp(r'[^0-9]'), '');
    c.dispose();
    if (ok != true || !mounted) return;
    final value = int.tryParse(digits);
    if (value == null || value <= 0) return;
    await _saveProfile(
      AiFinanceProfile(
        paydayDay: _profile.paydayDay,
        paydayEndOfMonth: _profile.paydayEndOfMonth,
        incomePattern: _profile.incomePattern,
        savingsTargetAmount: percent ? null : value,
        savingsTargetPercent: percent ? value : null,
        budgetStyle: _profile.budgetStyle,
        fixedExpenses: _profile.fixedExpenses,
      ),
    );
  }

  /// Kosongkan satu bidang profil; bidang lain utuh.
  Future<void> _clearProfileField(String field) async {
    final p = _profile;
    await _saveProfile(
      AiFinanceProfile(
        paydayDay: field == 'payday' ? null : p.paydayDay,
        paydayEndOfMonth: field == 'payday' ? false : p.paydayEndOfMonth,
        incomePattern: field == 'income' ? null : p.incomePattern,
        savingsTargetAmount: field == 'target'
            ? null
            : p.savingsTargetAmount,
        savingsTargetPercent: field == 'target'
            ? null
            : p.savingsTargetPercent,
        budgetStyle: field == 'budget' ? null : p.budgetStyle,
        fixedExpenses: field == 'fixed' ? '' : p.fixedExpenses,
      ),
    );
  }

  Future<void> _confirmDeleteProfile() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('ai_prof_delete_t')),
        content: Text(tr('ai_prof_delete_s')),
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
    await clearAiFinanceProfile();
    await _reload();
  }

  /// Satu baris bidang profil: label + nilai/kosong, ketuk untuk
  /// ubah, ikon hapus kecil untuk kosongkan bidang itu saja.
  Widget _profileTile({
    required String field,
    required IconData icon,
    required String labelKey,
    required VoidCallback onTap,
  }) {
    final value = aiProfileFieldValue(_profile, field, english: _english);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 20, color: DribTokens.secondaryOf(context)),
      title: Text(
        tr(labelKey),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: DribTokens.inkOf(context),
        ),
      ),
      subtitle: Text(
        value ?? tr('ai_set_empty'),
        style: TextStyle(
          fontSize: 11.5,
          color: DribTokens.secondaryOf(context),
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, size: 20),
              tooltip: tr('ai_prof_clear_field'),
              onPressed: () => _clearProfileField(field),
            ),
          const Icon(Icons.edit_outlined, size: 20),
        ],
      ),
      onTap: onTap,
    );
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
          _section(tr('ai_prof_t'), [
            Text(
              tr('ai_prof_s'),
              style: TextStyle(
                fontSize: 11.5,
                color: DribTokens.secondaryOf(context),
              ),
            ),
            if (_profile.isEmpty) ...[
              const SizedBox(height: SsrSpace.sm),
              Text(
                tr('ai_prof_empty'),
                style: TextStyle(
                  fontSize: 12.5,
                  color: DribTokens.secondaryOf(context),
                ),
              ),
            ],
            _profileTile(
              field: 'payday',
              icon: Icons.calendar_month_outlined,
              labelKey: 'ai_prof_payday',
              onTap: _editPayday,
            ),
            _profileTile(
              field: 'income',
              icon: Icons.payments_outlined,
              labelKey: 'ai_prof_income',
              onTap: _editIncome,
            ),
            _profileTile(
              field: 'target',
              icon: Icons.savings_outlined,
              labelKey: 'ai_prof_target',
              onTap: _editTarget,
            ),
            _profileTile(
              field: 'budget',
              icon: Icons.account_balance_wallet_outlined,
              labelKey: 'ai_prof_budget',
              onTap: _editBudgetStyle,
            ),
            _profileTile(
              field: 'fixed',
              icon: Icons.receipt_long_outlined,
              labelKey: 'ai_prof_fixed',
              onTap: () => _askText(
                tr('ai_prof_fixed'),
                _profile.fixedExpenses,
                (v) => saveAiFinanceProfile(
                  _profile.mergedWith(
                    AiFinanceProfile(fixedExpenses: v.trim()),
                  ),
                ),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.wallet_outlined,
                size: 20,
                color: DribTokens.secondaryOf(context),
              ),
              title: Text(
                tr('st_def_wallet'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DribTokens.inkOf(context),
                ),
              ),
              subtitle: Text(
                '${_defaultWalletName ?? tr('st_def_wallet_none')}\n'
                '${tr('ai_prof_wallet_s')}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: DribTokens.secondaryOf(context),
                ),
              ),
            ),
            if (!_profile.isEmpty)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
                onPressed: _confirmDeleteProfile,
                child: Text(tr('ai_prof_delete')),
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
