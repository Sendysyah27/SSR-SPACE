import 'package:flutter/material.dart';
import 'package:ssr_space/utils/strings.dart';
import 'package:ssr_space/widgets/entry/parts/ssr_entry_header.dart';

/// Bar ketik cepat: input + hasil baca jujur sebelum draft
/// diterapkan (tombol Pakai), tidak menimpa isi pengguna diam-diam.
class SsrQuickBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? readText;
  final bool canApply;
  final ValueChanged<String> onChanged;
  final VoidCallback onApply;

  const SsrQuickBar({
    super.key,
    required this.controller,
    this.focusNode,
    required this.readText,
    required this.canApply,
    required this.onChanged,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: ssrFieldDecoration(context, radius: 99),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: tr('entry_quick_hint'),
              hintStyle: TextStyle(color: scheme.onSurfaceVariant),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        if (readText != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const SsrEntryIcon('check', size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  readText!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (canApply)
                TextButton(
                  onPressed: onApply,
                  child: Text(tr('entry_quick_apply')),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
