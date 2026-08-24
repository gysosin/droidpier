import 'package:flutter/material.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// Widget sizes, following the desktop convention people already know from
/// macOS and DeX: small is a glance, medium is a glance plus a control, large
/// is a short list.
enum DeskCardSize {
  small(160, 160),
  medium(340, 160),
  large(340, 260);

  const DeskCardSize(this.width, this.height);

  final double width;
  final double height;
}

/// A desk widget.
///
/// Both macOS Sonoma and One UI 8 land on the same behaviour: widgets sit on
/// the wallpaper permanently and *recede* when the person is working in an app,
/// rather than competing with it. [recessive] is that state — the card keeps
/// its shape and loses its contrast, so the desk stays readable without
/// shouting.
class DeskCard extends StatelessWidget {
  const DeskCard({
    required this.label,
    required this.child,
    this.size = DeskCardSize.small,
    this.recessive = false,
    this.trailing,
    super.key,
  });

  final String label;
  final Widget child;
  final DeskCardSize size;
  final bool recessive;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedOpacity(
      duration: DexDuration.standard,
      curve: DexMotion.arrive,
      opacity: recessive ? 0.45 : 1,
      child: Container(
        width: size.width,
        height: size.height,
        padding: const EdgeInsets.all(DexSpace.md),
        decoration: BoxDecoration(
          // Frosted over the wallpaper rather than a solid panel: the desk
          // should read through it.
          color: c.surface.withValues(alpha: isDark ? 0.55 : 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.05),
            width: DexStroke.hairline,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  label.toUpperCase(),
                  style: DexTheme.data(
                    c,
                    size: 9,
                    color: c.muted,
                  ).copyWith(letterSpacing: 1.4),
                ),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: DexSpace.sm),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
