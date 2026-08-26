import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_glass.dart';
import '../apps/app_glyph.dart';
import '../theme/glass.dart';
import '../theme/dex_tokens.dart';
import '../util/app_display_name.dart';
import '../workspace/window_model.dart';

/// The taskbar, after the Meridian Desk reference.
///
/// Bottom-left and labelled — `[Apps] [Files •] [Browser •]` — rather than a
/// centred row of icons. The reference is explicit about this and it is the
/// better choice for the product: an Android app's icon is often unfamiliar on
/// a desktop, so the name carries recognition that the icon cannot.
class TaskbarBar extends StatelessWidget {
  const TaskbarBar({
    required this.windows,
    required this.minimised,
    required this.onOpenLauncher,
    required this.onFocus,
    required this.onClose,
    required this.trailing,
    super.key,
  });

  final List<WorkspaceWindow> windows;
  final Set<String> minimised;
  final VoidCallback onOpenLauncher;
  final ValueChanged<String> onFocus;
  final ValueChanged<String> onClose;

  /// The system tray, which sits at the opposite end.
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final List<WorkspaceWindow> live = windows
        .where(
          (WorkspaceWindow w) => w.session.status != WindowSessionStatus.closed,
        )
        .toList();

    final DexGlass glass = DexGlass.of(context);

    // Not a [GlassPanel]: the taskbar is flush to three edges, so it takes a
    // single top hairline rather than a rounded border, and no shadow — a
    // shadow on a flush edge reads as a seam.
    //
    // Blur is dropped while a window streams (GlassBlurScope): this bar spans
    // the full width directly over the video, so its BackdropFilter re-blurs the
    // whole stream every frame otherwise. A flatter, more opaque fill stands in.
    final bool blur = GlassBlurScope.of(context);
    return ClipRect(
      child: _MaybeBlur(
        blur: blur,
        sigma: glass.blur,
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(
            horizontal: DexSpace.md,
            vertical: DexSpace.sm,
          ),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.black.withValues(alpha: blur ? 0.30 : 0.68)
                : Colors.white.withValues(alpha: blur ? 0.62 : 0.90),
            border: Border(
              top: BorderSide(color: glass.stroke, width: DexStroke.hairline),
            ),
          ),
          child: Row(
            children: <Widget>[
              _AppsButton(onPressed: onOpenLauncher, colors: c),
              const SizedBox(width: DexSpace.sm),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: live.length,
                  separatorBuilder: (BuildContext _, int _) =>
                      const SizedBox(width: DexSpace.sm),
                  itemBuilder: (BuildContext context, int i) => _TaskEntry(
                    window: live[i],
                    minimised: minimised.contains(live[i].id),
                    colors: c,
                    onFocus: () => onFocus(live[i].id),
                    onClose: () => onClose(live[i].id),
                  ),
                ),
              ),
              const SizedBox(width: DexSpace.md),
              trailing,
            ],
          ),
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

/// One running app: name, and a dot that says it is running.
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
          '${window.session.application.label}$_note, right-click to close',
      child: Tooltip(
        message:
            '${window.session.application.label}$_note'
            '\nRight-click to close',
        child: HoverLift(
          builder: (BuildContext context, bool hovered) => InkWell(
            onTap: onFocus,
            onSecondaryTap: onClose,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: DexDuration.micro,
              curve: DexMotion.arrive,
              height: 40,
              constraints: const BoxConstraints(maxWidth: 190),
              padding: const EdgeInsets.symmetric(horizontal: DexSpace.md),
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // The app's real launcher icon leads the entry, so a running
                  // app is recognised by its icon the way it is on any desktop
                  // — not by a package name that often is not the app's name.
                  AppGlyph(app: window.session.application, size: 22),
                  const SizedBox(width: DexSpace.sm),
                  Flexible(
                    child: Text(
                      isPlaceholderLabel(
                        window.session.application.label,
                        window.session.application.packageName,
                      )
                          ? displayNameFor(
                              window.session.application.packageName,
                            )
                          : window.session.application.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: active ? colors.text : colors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: DexSpace.sm),
                  Container(
                    width: 6,
                    height: 6,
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

/// The system tray: the reference puts input, theme, alerts and the clock at
/// the far right of the same bar.
class SystemTray extends StatelessWidget {
  const SystemTray({
    required this.now,
    required this.telemetry,
    required this.linked,
    required this.onOpenControls,
    required this.onTogglePhone,
    required this.phoneVisible,
    required this.onOpenNotifications,
    required this.notificationCount,
    super.key,
  });

  final DateTime now;
  final DeviceTelemetry telemetry;
  final bool linked;
  final VoidCallback onOpenControls;

  /// Shows and hides the mirrored phone. It lives in the tray rather than the
  /// desk because the phone is a *device* the desk is connected to, which is
  /// what the rest of the tray is about.
  final VoidCallback onTogglePhone;
  final bool phoneVisible;

  /// Opens the notification centre. The desk widget shows three and a count;
  /// this is the way to the rest of them.
  final VoidCallback onOpenNotifications;
  final int notificationCount;

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final int h = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final String m = now.minute.toString().padLeft(2, '0');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Bell(count: notificationCount, onPressed: onOpenNotifications),
        const SizedBox(width: DexSpace.sm),
        _PhoneToggle(visible: phoneVisible, onPressed: onTogglePhone),
        const SizedBox(width: DexSpace.sm),
        Semantics(
          button: true,
          label: 'Phone controls and clock',
          child: Tooltip(
            message: 'Phone controls',
            child: InkWell(
              onTap: onOpenControls,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                // Horizontal only: the two-line clock is already taller than the
                // taskbar's content box, and vertical padding overflowed it.
                padding: const EdgeInsets.symmetric(horizontal: DexSpace.md),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (telemetry.wifiEnabled ?? false) ...<Widget>[
                      Icon(Icons.wifi, size: 15, color: c.muted),
                      const SizedBox(width: DexSpace.sm),
                    ],
                    if (telemetry.batteryPercentage != null) ...<Widget>[
                      if (telemetry.charging)
                        Icon(Icons.bolt, size: 14, color: c.signal),
                      Text(
                        '${telemetry.batteryPercentage}%',
                        style: DexTheme.data(c, size: 11),
                      ),
                      const SizedBox(width: DexSpace.sm),
                    ],
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: linked ? c.signal : c.fault,
                      ),
                    ),
                    const SizedBox(width: DexSpace.md),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        SwapText(
                          '$h:$m',
                          style: DexTheme.data(c, size: 12, color: c.text),
                        ),
                        Text(
                          '${now.day} ${_months[now.month - 1]}',
                          style: DexTheme.data(c, size: 10),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows and hides the mirrored phone.
class _PhoneToggle extends StatelessWidget {
  const _PhoneToggle({required this.visible, required this.onPressed});

  final bool visible;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final DexGlass glass = DexGlass.of(context);
    final String label = visible ? 'Hide the phone' : 'Show the phone';

    return Semantics(
      button: true,
      toggled: visible,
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
                color: visible
                    ? c.signal.withValues(alpha: 0.28)
                    : hovered
                    ? glass.fillStrong
                    : glass.fill,
                borderRadius: BorderRadius.circular(DexRadius.card),
                border: Border.all(
                  color: visible
                      ? c.signal
                      : hovered
                      ? glass.strokeStrong
                      : glass.stroke,
                  width: DexStroke.hairline,
                ),
              ),
              child: Icon(
                Icons.smartphone,
                size: 17,
                color: visible ? c.text : c.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the notification centre, and says how many are waiting.
class _Bell extends StatelessWidget {
  const _Bell({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final DexGlass glass = DexGlass.of(context);
    final String label = count == 0
        ? 'Notifications, none waiting'
        : count == 1
        ? 'Notifications, 1 waiting'
        : 'Notifications, $count waiting';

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
                color: hovered ? glass.fillStrong : glass.fill,
                borderRadius: BorderRadius.circular(DexRadius.card),
                border: Border.all(
                  color: hovered ? glass.strokeStrong : glass.stroke,
                  width: DexStroke.hairline,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Icon(
                    count == 0 ? Icons.notifications_none : Icons.notifications,
                    size: 17,
                    color: count == 0 ? c.muted : c.text,
                  ),
                  if (count > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: c.signal,
                          shape: BoxShape.circle,
                        ),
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

/// Wraps [child] in a backdrop blur only when [blur] is true.
///
/// The taskbar spans the full width over the video, so its blur is switched off
/// while a window streams — a full-width BackdropFilter re-blurs the whole
/// stream every frame otherwise.
class _MaybeBlur extends StatelessWidget {
  const _MaybeBlur({
    required this.blur,
    required this.sigma,
    required this.child,
  });

  final bool blur;
  final double sigma;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!blur) return child;
    return BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    );
  }
}
