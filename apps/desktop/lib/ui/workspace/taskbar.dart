import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// Taskbar — the bench's channel strip.
///
/// Every running app is a channel with its own state, so a window that is
/// starting, reconnecting, or has failed says so in place rather than looking
/// identical to a healthy one. Sits directly above the collapsed Link Rail, so
/// the bottom edge reads as one instrument: what is running, and whether the
/// link carrying it is alive.
class Taskbar extends StatelessWidget {
  const Taskbar({
    required this.windows,
    required this.onFocus,
    required this.onClose,
    required this.onOpenDrawer,
    super.key,
  });

  final List<WindowSessionState> windows;
  final ValueChanged<String> onFocus;
  final ValueChanged<String> onClose;
  final VoidCallback onOpenDrawer;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    // Closed sessions are history, not channels.
    final List<WindowSessionState> live = windows
        .where((WindowSessionState w) => w.status != WindowSessionStatus.closed)
        .toList();

    return Material(
      color: c.surface.withValues(alpha: 0.9),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: DexSpace.md),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: c.line, width: DexStroke.hairline),
          ),
        ),
        child: Row(
          children: <Widget>[
            _DrawerButton(onPressed: onOpenDrawer, colors: c),
            const SizedBox(width: DexSpace.md),
            Expanded(
              child: live.isEmpty
                  ? _EmptyHint(colors: c)
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: live.length,
                      separatorBuilder: (BuildContext _, int _) =>
                          const SizedBox(width: DexSpace.sm),
                      itemBuilder: (BuildContext context, int i) => _Channel(
                        session: live[i],
                        colors: c,
                        onFocus: () => onFocus(live[i].id),
                        onClose: () => onClose(live[i].id),
                      ),
                    ),
            ),
            const SizedBox(width: DexSpace.md),
            Text(
              live.isEmpty ? 'no windows' : '${live.length} open',
              style: DexTheme.data(c, size: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerButton extends StatelessWidget {
  const _DrawerButton({required this.onPressed, required this.colors});

  final VoidCallback onPressed;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Your apps',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(DexRadius.control),
        child: Container(
          width: DexHit.primary,
          height: DexHit.primary,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DexRadius.control),
            border: Border.all(color: colors.line, width: DexStroke.hairline),
          ),
          child: Icon(Icons.apps, size: 18, color: colors.text),
        ),
      ),
    );
  }
}

/// One running window.
class _Channel extends StatelessWidget {
  const _Channel({
    required this.session,
    required this.colors,
    required this.onFocus,
    required this.onClose,
  });

  final WindowSessionState session;
  final DexColors colors;
  final VoidCallback onFocus;
  final VoidCallback onClose;

  /// Status in the person's words, and the colour that carries it.
  (String?, Color) get _state => switch (session.status) {
    WindowSessionStatus.streaming => (null, colors.signal),
    WindowSessionStatus.starting => ('opening…', colors.muted),
    WindowSessionStatus.suspended => ('paused', colors.muted),
    WindowSessionStatus.reconnecting => ('reconnecting…', colors.signal),
    WindowSessionStatus.failed => ('failed', colors.fault),
    WindowSessionStatus.closed => ('closed', colors.muted),
  };

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final (String? note, Color tint) = _state;
    final bool failed = session.status == WindowSessionStatus.failed;

    return Semantics(
      selected: session.isFocused,
      button: true,
      label:
          'Focus ${session.application.label}${note == null ? '' : ', $note'}',
      child: HoverLift(
        builder: (BuildContext context, bool hovered) => InkWell(
          onTap: onFocus,
          borderRadius: BorderRadius.circular(DexRadius.control),
          child: AnimatedContainer(
            duration: DexDuration.micro,
            curve: DexMotion.arrive,
            constraints: const BoxConstraints(minWidth: 132, maxWidth: 208),
            padding: const EdgeInsets.symmetric(
              horizontal: DexSpace.md,
              vertical: DexSpace.sm,
            ),
            decoration: BoxDecoration(
              color: session.isFocused
                  ? colors.raised
                  : hovered
                  ? colors.raised.withValues(alpha: 0.6)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(DexRadius.control),
              border: Border.all(
                color: failed
                    ? colors.fault
                    : session.isFocused
                    ? colors.signal
                    : hovered
                    ? colors.muted
                    : colors.line,
                width: DexStroke.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // Focus indicator: the channel that has the keyboard.
                Container(
                  width: 3,
                  height: 18,
                  decoration: BoxDecoration(
                    color: session.isFocused ? tint : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: DexSpace.sm),
                Flexible(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        session.application.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelLarge?.copyWith(
                          color: session.isFocused ? colors.text : colors.muted,
                        ),
                      ),
                      if (note != null)
                        Text(
                          note,
                          style: DexTheme.data(colors, size: 10, color: tint),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: DexSpace.xs),
                _CloseButton(onPressed: onClose, colors: colors),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed, required this.colors});

  final VoidCallback onPressed;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Close',
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(DexRadius.control),
        // Draws at 13 px; the target is comfortably larger than the floor.
        child: SizedBox(
          width: DexHit.comfortable,
          height: DexHit.comfortable,
          child: Icon(Icons.close, size: 13, color: colors.muted),
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.colors});

  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        'Open an app to put it on the desk.',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: colors.muted),
      ),
    );
  }
}
