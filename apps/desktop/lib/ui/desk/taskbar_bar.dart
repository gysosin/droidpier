
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_glass.dart';
import '../apps/app_glyph.dart';
import '../theme/glass.dart';
import '../theme/dex_tokens.dart';
import '../workspace/window_model.dart';

/// The taskbar, after the Meridian Desk reference.
///
/// An `[Apps]` button, then a dock-style strip of running apps shown as their
/// launcher icons with a running dot beneath each — the name lives in the
/// tooltip. Icons keep the strip compact however many apps are open.
class TaskbarBar extends StatelessWidget {
  const TaskbarBar({
    required this.windows,
    required this.minimised,
    required this.onOpenLauncher,
    required this.onFocus,
    required this.onClose,
    required this.trailing,
    this.media,
    this.onMediaAction,
    super.key,
  });

  final List<WorkspaceWindow> windows;
  final Set<String> minimised;
  final VoidCallback onOpenLauncher;
  final ValueChanged<String> onFocus;
  final ValueChanged<String> onClose;

  /// The system tray, which sits at the opposite end.
  final Widget trailing;

  /// The currently playing media, folded into the bar the way the DEX OS
  /// reference does — art, title and transport ride the dock rather than a
  /// separate desk card. Null (or unavailable playback) hides the strip.
  final MediaState? media;
  final ValueChanged<MediaAction>? onMediaAction;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final List<WorkspaceWindow> live = windows
        .where(
          (WorkspaceWindow w) => w.session.status != WindowSessionStatus.closed,
        )
        .toList();

    // The media strip rides the dock only when the desk is wide enough to hold
    // it beside the apps and tray; on a narrow window it would push the
    // content-sized pill past the screen edge.
    final bool showMedia =
        media != null &&
        media!.playback != PlaybackState.unavailable &&
        onMediaAction != null &&
        MediaQuery.sizeOf(context).width >= 900;

    // A floating dock, not a full-width bar. It sits above the bottom edge as a
    // rounded glass pill sized to its contents — apps button, the running apps,
    // then the tray — so the desk reads as a Wayland-style floating UI rather
    // than a taskbar with edge-to-edge lines. GlassPanel already drops its blur
    // while a window streams (GlassBlurScope), so this needs no special-casing.
    return Padding(
      padding: const EdgeInsets.only(bottom: DexSpace.md),
      child: GlassPanel(
        radius: 22,
        // Borderless: the dock reads as a clean floating pill, separated from
        // the desk by its shadow alone rather than a hairline edge.
        stroke: Colors.transparent,
        padding: const EdgeInsets.symmetric(
          horizontal: DexSpace.sm,
          vertical: DexSpace.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _AppsButton(onPressed: onOpenLauncher, colors: c),
            if (showMedia) ...<Widget>[
              const SizedBox(width: DexSpace.sm),
              _MediaMini(media: media!, onAction: onMediaAction!, colors: c),
            ],
            if (live.isNotEmpty) ...<Widget>[
              const SizedBox(width: DexSpace.sm),
              // Bounded so a dozen open apps scroll inside the dock rather than
              // stretching it across the screen.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      for (int i = 0; i < live.length; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: DexSpace.xs),
                        _TaskEntry(
                          window: live[i],
                          minimised: minimised.contains(live[i].id),
                          colors: c,
                          onFocus: () => onFocus(live[i].id),
                          onClose: () => onClose(live[i].id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(width: DexSpace.sm),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _AppsButton extends StatelessWidget {
  const _AppsButton({required this.onPressed, required this.colors});

  final VoidCallback onPressed;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final DexGlass glass = DexGlass.of(context);
    return Semantics(
      button: true,
      label: 'Your apps',
      child: Tooltip(
        message: 'Your apps',
        child: HoverLift(
          builder: (BuildContext context, bool hovered) => InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: DexDuration.micro,
              curve: DexMotion.arrive,
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: DexSpace.md),
              decoration: BoxDecoration(
                color: hovered
                    ? colors.signal.withValues(alpha: 0.85)
                    : glass.fillStrong,
                borderRadius: BorderRadius.circular(DexRadius.card),
                border: Border.all(
                  color: hovered ? colors.signal : glass.stroke,
                  width: DexStroke.hairline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.apps, size: 17, color: colors.text),
                  const SizedBox(width: DexSpace.sm),
                  Text('Apps', style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Now playing, folded into the dock: album art, the title and artist, and a
/// prev / play-pause / next transport — the DEX OS reference carries media in
/// the bar rather than in a desk card.
class _MediaMini extends StatelessWidget {
  const _MediaMini({
    required this.media,
    required this.onAction,
    required this.colors,
  });

  final MediaState media;
  final ValueChanged<MediaAction> onAction;
  final DexColors colors;

  bool get _playing => media.playback == PlaybackState.playing;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final DexGlass glass = DexGlass.of(context);

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(
        horizontal: DexSpace.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: glass.fill,
        borderRadius: BorderRadius.circular(DexRadius.card),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _MiniArt(media: media, colors: colors),
          const SizedBox(width: DexSpace.sm),
          // Title and artist, bounded so a long track name cannot stretch the
          // whole dock across the screen.
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  media.title ?? 'Nothing playing',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelLarge?.copyWith(color: colors.text),
                ),
                if (media.artist != null)
                  Text(
                    media.artist!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall?.copyWith(color: colors.muted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: DexSpace.xs),
          _MiniTransport(
            icon: Icons.skip_previous,
            label: 'Previous track',
            onPressed: () => onAction(MediaAction.previous),
            colors: colors,
          ),
          _MiniTransport(
            icon: _playing ? Icons.pause : Icons.play_arrow,
            label: _playing ? 'Pause' : 'Play',
            accent: true,
            onPressed: () => onAction(MediaAction.playPause),
            colors: colors,
          ),
          _MiniTransport(
            icon: Icons.skip_next,
            label: 'Next track',
            onPressed: () => onAction(MediaAction.next),
            colors: colors,
          ),
        ],
      ),
    );
  }
}

class _MiniArt extends StatelessWidget {
  const _MiniArt({required this.media, required this.colors});

  final MediaState media;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    const double size = 34;
    final Widget fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.raised,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(Icons.music_note, size: 16, color: colors.muted),
    );
    final List<int>? art = media.artwork;
    if (art == null || art.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.memory(
        Uint8List.fromList(art),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class _MiniTransport extends StatelessWidget {
  const _MiniTransport({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.colors,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final DexColors colors;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(DexRadius.control),
          child: SizedBox(
            width: 34,
            height: 40,
            child: Icon(
              icon,
              size: 18,
              color: accent ? colors.signal : colors.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// One running app: its launcher icon, and a dot that says it is running.
class _TaskEntry extends StatelessWidget {
  const _TaskEntry({
    required this.window,
    required this.minimised,
    required this.colors,
    required this.onFocus,
    required this.onClose,
  });

  final WorkspaceWindow window;
  final bool minimised;
  final DexColors colors;
  final VoidCallback onFocus;
  final VoidCallback onClose;

  Color get _dot => switch (window.session.status) {
    WindowSessionStatus.failed => colors.fault,
    WindowSessionStatus.reconnecting => colors.signal,
    // Minimised still runs, so it keeps a dot, dimmed. Removing it would
    // say "closed", which is a lie.
    _ when minimised => colors.muted.withValues(alpha: 0.5),
    _ => colors.signal,
  };

  String get _note => minimised
      ? ' — minimised'
      : switch (window.session.status) {
          WindowSessionStatus.starting => ' — opening',
          WindowSessionStatus.reconnecting => ' — reconnecting',
          WindowSessionStatus.failed => ' — failed',
          WindowSessionStatus.suspended => ' — paused',
          _ => '',
        };

  @override
  Widget build(BuildContext context) {
    final bool active = window.isFocused && !minimised;
    final DexGlass glass = DexGlass.of(context);
    return Semantics(
      button: true,
      selected: active,
      label:
          '${minimised ? 'Restore' : 'Focus'} '
          '${window.session.application.label}$_note, hold to close',
      child: Tooltip(
        message:
            '${window.session.application.label}$_note'
            '\nHold to close',
        child: HoverLift(
          builder: (BuildContext context, bool hovered) => InkWell(
            onTap: onFocus,
            // Close on a deliberate long-press, not on right-click. Right-click
            // closing an app from the taskbar was an easy, destructive misfire;
            // right-click belongs to the app (Back), not to killing it.
            onLongPress: onClose,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: DexDuration.micro,
              curve: DexMotion.arrive,
              height: 44,
              width: 48,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: DexSpace.xs),
              decoration: BoxDecoration(
                color: active
                    ? colors.signal.withValues(alpha: 0.28)
                    : hovered
                    ? glass.fillStrong
                    : glass.fill,
                borderRadius: BorderRadius.circular(DexRadius.card),
                border: Border.all(
                  color: window.session.status == WindowSessionStatus.failed
                      ? colors.fault
                      : active
                      ? colors.signal
                      : hovered
                      ? glass.strokeStrong
                      : glass.stroke,
                  width: DexStroke.hairline,
                ),
              ),
              // Icon-only, like a dock: the app's launcher icon identifies it,
              // its name lives in the tooltip, and the dot underneath says it is
              // running. A running-app strip of icons stays compact no matter how
              // many are open, where names would crowd each other out.
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppGlyph(app: window.session.application, size: 24),
                  const SizedBox(height: 3),
                  Container(
                    width: 5,
                    height: 5,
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

/// The system tray, trimmed to the DEX OS reference: settings, the clock, and a
/// fullscreen toggle. Volume, radios, battery, notifications and the mirror
/// were pulled out of the chrome — Settings is the one hub now.
class SystemTray extends StatelessWidget {
  const SystemTray({
    required this.now,
    required this.onOpenSettings,
    required this.onToggleFullscreen,
    required this.fullscreenActive,
    super.key,
  });

  final DateTime now;
  final VoidCallback onOpenSettings;
  final VoidCallback onToggleFullscreen;
  final bool fullscreenActive;

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final int h = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final String m = now.minute.toString().padLeft(2, '0');
    final String ap = now.hour < 12 ? 'AM' : 'PM';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _TrayButton(
          icon: Icons.settings_outlined,
          label: 'Settings',
          onPressed: onOpenSettings,
          colors: c,
        ),
        const SizedBox(width: DexSpace.xs),
        // The clock: two lines, time over date, right-aligned like the
        // reference. Tapping it opens Settings too, so the whole cluster is a
        // single target.
        InkWell(
          onTap: onOpenSettings,
          borderRadius: BorderRadius.circular(DexRadius.card),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DexSpace.md,
              vertical: DexSpace.xs,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                SwapText(
                  '$h:$m $ap',
                  style: DexTheme.data(c, size: 12, color: c.text),
                ),
                Text(
                  '${now.day} ${_months[now.month - 1]}',
                  style: DexTheme.data(c, size: 10),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: DexSpace.xs),
        _TrayButton(
          icon: fullscreenActive
              ? Icons.fullscreen_exit
              : Icons.fullscreen,
          label: fullscreenActive ? 'Exit fullscreen' : 'Fullscreen',
          onPressed: onToggleFullscreen,
          colors: c,
        ),
      ],
    );
  }
}

/// A round, icon-only tray button — the quiet, uniform control the reference
/// tray is made of.
class _TrayButton extends StatelessWidget {
  const _TrayButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.colors,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final DexGlass glass = DexGlass.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: HoverLift(
          builder: (BuildContext context, bool hovered) => InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(DexRadius.card),
            child: AnimatedContainer(
              duration: DexDuration.micro,
              curve: DexMotion.arrive,
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: hovered ? glass.fillStrong : Colors.transparent,
                borderRadius: BorderRadius.circular(DexRadius.card),
              ),
              child: Icon(icon, size: 18, color: colors.text),
            ),
          ),
        ),
      ),
    );
  }
}
