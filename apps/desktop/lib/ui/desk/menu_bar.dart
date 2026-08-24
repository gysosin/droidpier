import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import '../widgets/bench_backdrop.dart';

/// The desk's menu bar.
///
/// Thin, translucent, and pinned to the top edge — the convention every desktop
/// user already has. Identity on the left, the phone's live state and the clock
/// on the right, which is where people look for them.
class DeskMenuBar extends StatelessWidget {
  const DeskMenuBar({
    required this.telemetry,
    required this.now,
    required this.linked,
    this.onOpenPermissions,
    this.onOpenControls,
    super.key,
  });

  final DeviceTelemetry telemetry;
  final DateTime now;
  final bool linked;
  final VoidCallback? onOpenPermissions;

  /// Pressed when the status cluster is clicked. The popover itself is owned
  /// by the desk, not by an overlay: an overlay renders outside this subtree,
  /// which makes it invisible to a golden and therefore unreviewable.
  final VoidCallback? onOpenControls;

  static String clock(DateTime t) {
    final int h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final String m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: DexSpace.md),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withValues(alpha: 0.35)
            : Colors.white.withValues(alpha: 0.55),
        border: Border(
          bottom: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.06),
            width: DexStroke.hairline,
          ),
        ),
      ),
      child: Row(
        children: <Widget>[
          const DexMark(size: 15),
          const SizedBox(width: DexSpace.sm),
          Text(
            'Open Android DEX',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: c.text, fontSize: 12),
          ),
          const Spacer(),
          _StatusCluster(
            telemetry: telemetry,
            linked: linked,
            colors: c,
            onOpenControls: onOpenControls,
          ),
          const SizedBox(width: DexSpace.md),
          SwapText(
            clock(now),
            style: DexTheme.data(c, size: 11, color: c.text),
          ),
        ],
      ),
    );
  }
}

/// The status cluster: radios, battery and the link dot.
///
/// Pressing it opens the control centre, which is where a desktop user expects
/// these controls to live.
class _StatusCluster extends StatelessWidget {
  const _StatusCluster({
    required this.telemetry,
    required this.linked,
    required this.colors,
    required this.onOpenControls,
  });

  final DeviceTelemetry telemetry;
  final bool linked;
  final DexColors colors;
  final VoidCallback? onOpenControls;

  @override
  Widget build(BuildContext context) {
    final Widget cluster = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (telemetry.wifiEnabled ?? false) ...<Widget>[
          Icon(Icons.wifi, size: 13, color: colors.muted),
          const SizedBox(width: DexSpace.sm),
        ],
        if (telemetry.batteryPercentage != null) ...<Widget>[
          if (telemetry.charging)
            Icon(Icons.bolt, size: 12, color: colors.signal),
          Text(
            '${telemetry.batteryPercentage}%',
            style: DexTheme.data(colors, size: 11, color: colors.muted),
          ),
          const SizedBox(width: DexSpace.sm),
        ],
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: linked ? colors.signal : colors.fault,
          ),
        ),
      ],
    );

    if (onOpenControls == null) {
      return cluster;
    }

    return Semantics(
      button: true,
      label: 'Phone controls',
      child: Tooltip(
        message: 'Phone controls',
        child: InkWell(
          onTap: onOpenControls,
          borderRadius: BorderRadius.circular(DexRadius.control),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DexSpace.sm,
              vertical: 4,
            ),
            child: cluster,
          ),
        ),
      ),
    );
  }
}
