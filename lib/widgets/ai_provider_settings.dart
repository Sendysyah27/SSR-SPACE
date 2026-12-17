import 'package:flutter/material.dart';
import 'package:ssr_space/services/ai_key_store.dart';
import 'package:ssr_space/theme/app_theme.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/tx_type_selector.dart';

/// Pengaturan provider AI (9router/Server/Zen + key/base/model
/// 9router). Sejak 2.88.10+330 HANYA tampil di Pengaturan Mang AI;
/// layar chat bersih, chip provider di sana cuma label status.
/// Perilaku simpan sama persis dengan sheet lama di chat.
class AiProviderSettings extends StatefulWidget {
  const AiProviderSettings({super.key});

  @override
  State<AiProviderSettings> createState() => _AiProviderSettingsState();
}

class _AiProviderSettingsState extends State<AiProviderSettings> {
  final _baseC = TextEditingController();
  final _modelC = TextEditingController();
  final _keyC = TextEditingController();
  String _pick = 'server';
  bool _hasKey = false;
  bool _loaded = false;
  bool _saving = false;
  String _err = '';
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _baseC.dispose();
    _modelC.dispose();
    _keyC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final storedKey = await readNineKey();
    final baseUrl = await nineBaseUrl();
    final modelName = await nineModel();
    var pick = await aiProviderId();
    if (pick != 'nine' && pick != 'zen' && pick != 'server') {
      pick = 'nine';
    }
    if (!mounted) return;
    setState(() {
      _pick = pick;
      _hasKey = storedKey != null;
      _baseC.text = baseUrl;
      _modelC.text = modelName;
      _loaded = true;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_pick == 'nine' && !_hasKey && _keyC.text.trim().isEmpty) {
      setState(() => _err = tr('ai_nine_need_key'));
      return;
    }
    setState(() {
      _saving = true;
      _err = '';
      _saved = false;
    });
    try {
      await setAiProviderId(_pick);
      if (_pick == 'nine') {
        // Base + model disimpan DULU: writeNineKey mengikat kunci ke
        // base yang aktif saat disimpan (lihat ai_key_store.dart).
        await setNineBaseUrl(
          _baseC.text.trim().isEmpty
              ? defaultNineBaseUrl
              : _baseC.text.trim(),
        );
        await setNineModel(
          _modelC.text.trim().isEmpty
              ? defaultNineModel
              : _modelC.text.trim(),
        );
        if (_keyC.text.trim().isNotEmpty) {
          await writeNineKey(_keyC.text);
          _keyC.clear();
          _hasKey = true;
        }
      }
      if (mounted) setState(() => _saved = true);
    } catch (_) {
      if (mounted) setState(() => _err = tr('ai_prov_save_fail'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: SsrSpace.md),
        child: LinearProgressIndicator(),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SsrSegmented<String>(
          expand: true,
          segments: [
            ('nine', tr('ai_prov_nine_short')),
            ('server', tr('ai_prov_server_short')),
            ('zen', tr('ai_prov_zen_short')),
          ],
          selected: _pick,
          onChanged: (s) => setState(() {
            _pick = s;
            _err = '';
            _saved = false;
          }),
        ),
        if (_pick == 'nine') ...[
          const SizedBox(height: SsrSpace.sm),
          Text(
            tr('ai_nine_hint'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: SsrSpace.sm),
          TextField(
            controller: _keyC,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: tr('ai_nine_key'),
              hintText: _hasKey ? tr('ai_nine_key_hint') : null,
            ),
          ),
          const SizedBox(height: SsrSpace.sm),
          TextField(
            controller: _baseC,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('ai_nine_base'),
              hintText: defaultNineBaseUrl,
            ),
          ),
          const SizedBox(height: SsrSpace.sm),
          TextField(
            controller: _modelC,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('ai_nine_model'),
              hintText: defaultNineModel,
            ),
          ),
          if (_hasKey)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(tr('ai_nine_clear')),
                onPressed: () async {
                  await clearNineKey();
                  if (!mounted) return;
                  setState(() {
                    _hasKey = false;
                    _err = '';
                    _saved = false;
                  });
                },
              ),
            ),
        ],
        if (_err.isNotEmpty) ...[
          const SizedBox(height: SsrSpace.xs),
          Text(
            _err,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
        if (_saved) ...[
          const SizedBox(height: SsrSpace.xs),
          Text(
            tr('ai_prov_saved'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: SsrSpace.sm),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(tr('ai_prov_save')),
        ),
      ],
    );
  }
}
