import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../workspace/window_model.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// The dock.
///
/// Centred rather than left-aligned, following One UI 8, and floating clear of
/// the bottom edge like macOS so the desk reads as continuing underneath it.
/// Running windows appear as dock items with a focus dot beneath, which is the
/// convention people already know from both.
class Dock extends StatelessWidget {
  const Dock({
    required this.windows,
    required this.minimised,
    required this.onOpenLauncher,
    required this.onFocus,
    required this.onClose,
    super.key,
  });

  final List<WorkspaceWindow> windows;

  /// Ids of windows currently minimised. A minimised entry restores on click
  /// rather than merely focusing — focusing something that is not on screen
  /// does nothing a person can see, which is how the round trip was broken.
  final Set<String> minimised;
  final VoidCallback onOpenLauncher;
  final ValueChanged<String> onFocus;
  final ValueChanged<String> onClose;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final List<WorkspaceWindow> live = windows
        .where(
          (WorkspaceWindow w) => w.session.status != WindowSessionStatus.closed,
        )
        .toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: DexSpace.md),
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DexSpace.sm,
              vertical: DexSpace.sm,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.white.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.09)
                    : Colors.black.withValues(alpha: 0.06),
                width: DexStroke.hairline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _LauncherButton(onPressed: onOpenLauncher, colors: c),
                if (live.isNotEmpty) ...<Widget>[
                  Container(
                    width: DexStroke.hairline,
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: DexSpace.sm),
                    color: c.line,
                  ),
                  for (final WorkspaceWindow w in live)
                    _DockItem(
                      session: w.session,
                      minimised: minimised.contains(w.id),
                      colors: c,
                      onFocus: () => onFocus(w.id),
                      onClose: () => onClose(w.id),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LauncherButton extends StatelessWidget {
  const _LauncherButton({required this.onPressed, required this.colors});

  final VoidCallback onPressed;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Your apps',
      child: HoverLift(
        builder: (BuildContext context, bool hovered) => InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: DexDuration.micro,
            curve: DexMotion.arrive,
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: hovered
                  ? colors.signal.withValues(alpha: 0.18)
                  : colors.signal.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: colors.signal.withValues(alpha: hovered ? 0.75 : 0.35),
                width: DexStroke.hairline,
              ),
            ),
            child: Icon(Icons.apps, size: 22, color: colors.signal),
          ),
        ),
      ),
    );
  }
}

/// One running window in the dock. The dot beneath is the running indicator
/// both macOS and DeX use, so it needs no explanation.
class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.session,
    required this.minimised,
    required this.colors,
    required this.onFocus,
    required this.onClose,
  });

  final WindowSessionState session;
  final bool minimised;
  final DexColors colors;
  final VoidCallback onFocus;
  final VoidCallback onClose;

  Color get _dot => switch (session.status) {
    WindowSessionStatus.failed => colors.fault,
    WindowSessionStatus.reconnecting => colors.signal,
    _ => session.isFocused ? colors.signal : colors.muted,
  };

  String get _initial => session.application.label.trim().isEmpty
      ? '?'
      : session.application.label.trim()[0].toUpperCase();

  @override
  Widget build(BuildContext context) {
    final String status = minimised
        ? ' — minimised'
        : switch (session.status) {
            WindowSessionStatus.starting => ' — opening',
            WindowSessionStatus.reconnecting => ' — reconnecting',
            WindowSessionStatus.failed => ' — failed',
            WindowSessionStatus.suspended => ' — paused',
            _ => '',
          };

    return Semantics(
      button: true,
      selected: session.isFocused,
      label:
          '${minimised ? 'Restore' : 'Focus'} '
          '${session.application.label}$status, right-click to close',
      child: Tooltip(
        message: '${session.application.label}$status\nRight-click to close',
        child: HoverLift(
          builder: (BuildContext context, bool hovered) => InkWell(
            onTap: onFocus,
            // Right-click closes, the macOS dock convention. It is the only
            // way to close a window — the launcher lists installed apps, not
            // running ones — so the tooltip and the spoken label both say so
            // rather than leaving it to be discovered.
            onSecondaryTap: onClose,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedContainer(
                    duration: DexDuration.micro,
                    curve: DexMotion.arrive,
                    width: 46,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hovered || session.isFocused
                          ? colors.raised
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: session.status == WindowSessionStatus.failed
                            ? colors.fault
                            : hovered || session.isFocused
                            ? colors.line
                            : Colors.transparent,
                        width: DexStroke.hairline,
                      ),
                    ),
                    child: Text(
                      _initial,
                      style: DexTheme.data(
                        colors,
                        size: 15,
                        color: session.isFocused ? colors.text : colors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _dot,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
