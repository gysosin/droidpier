import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import 'panel_section.dart';

/// Shared clipboard.
///
/// Shows what would paste right now, so the person can tell at a glance whether
/// the copy they just made actually crossed over.
class ClipboardCard extends StatelessWidget {
  const ClipboardCard({
    required this.clipboard,
    required this.onToggleSync,
    super.key,
  });

  final ClipboardState clipboard;
  final ValueChanged<bool> onToggleSync;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    return PanelSection(
      title: 'Clipboard',
      trailing: Semantics(
        toggled: clipboard.syncEnabled,
        label: 'Share clipboard between phone and desk',
        child: Switch(
          value: clipboard.syncEnabled,
          onChanged: onToggleSync,
          activeThumbColor: c.signal,
        ),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(DexSpace.md),
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(DexRadius.card),
          border: Border.all(color: c.line, width: DexStroke.hairline),
        ),
        child: switch (clipboard.kind) {
          ClipboardKind.empty => Text(
            clipboard.syncEnabled
                ? 'Copy something on either device.'
                : 'Sharing is off.',
            style: t.bodyMedium?.copyWith(color: c.muted),
          ),
          ClipboardKind.text => Text(
            clipboard.text ?? '',
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            // Clipboard text is literal content: show it in mono so
            // whitespace and lookalike characters are visible.
            style: DexTheme.data(c, size: 12, color: c.text),
          ),
          ClipboardKind.image => Row(
            children: <Widget>[
              Icon(Icons.image, size: 16, color: c.muted),
              const SizedBox(width: DexSpace.sm),
              Text(
                'An image is ready to paste',
                style: t.bodyMedium?.copyWith(color: c.text),
              ),
            ],
          ),
        },
      ),
    );
  }
}
