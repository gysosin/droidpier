import 'package:flutter/material.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// One block in the side panel. A mono eyebrow, then the content.
///
/// Sections are the panel's only structural device, so they stay identical:
/// the reader learns the rhythm once.
class PanelSection extends StatelessWidget {
  const PanelSection({
    required this.title,
    required this.child,
    this.trailing,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(DexSpace.lg),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: c.line, width: DexStroke.hairline),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                title.toUpperCase(),
                style: DexTheme.data(
                  c,
                  size: 10,
                  color: c.muted,
                ).copyWith(letterSpacing: 1.6),
              ),
              const Spacer(),
              ?trailing,
            ],
          ),
          const SizedBox(height: DexSpace.md),
          child,
        ],
      ),
    );
  }
}
