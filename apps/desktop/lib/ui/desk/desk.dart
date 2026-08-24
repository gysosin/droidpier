import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_tokens.dart';
import 'control_center.dart';
import 'desk_widgets.dart';
import 'dock.dart';
import 'menu_bar.dart';

/// The desk — the product's home screen.
///
/// A desktop environment should look inhabited, so this is a real desktop:
/// wallpaper, a menu bar pinned to the top, widgets living permanently on the
/// surface, and a centred floating dock. The two products people will compare
/// this to agree on the pattern — macOS Sonoma keeps widgets on the desktop and
/// lets them recede when you are working, and One UI 8 centres the launcher and
/// lets the taskbar dissolve into the wallpaper.
///
/// [focused] is that recede: when an Android window has focus, the widgets drop
/// back so the desk stops competing with the app the person is actually using.
class Desk extends StatefulWidget {
  const Desk({
    required this.snapshot,
    required this.now,
    required this.onOpenLauncher,
    required this.onMediaAction,
    required this.onFocusWindow,
    required this.onCloseWindow,
    required this.onToggleControl,
    required this.onToggleClipboardSync,
    required this.onSetVolume,
    super.key,
  });

  final OpenDexSnapshot snapshot;
  final DateTime now;
  final VoidCallback onOpenLauncher;
  final ValueChanged<MediaAction> onMediaAction;
  final ValueChanged<String> onFocusWindow;
  final ValueChanged<String> onCloseWindow;
  final void Function(DeviceControl control, bool enabled) onToggleControl;
  final ValueChanged<bool> onToggleClipboardSync;
  final void Function(String stream, int value) onSetVolume;

  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  bool _controlsOpen = false;

  OpenDexSnapshot get snapshot => widget.snapshot;
  DateTime get now => widget.now;

  bool get _focused =>
      snapshot.windows.any((WindowSessionState w) => w.isFocused);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const _Wallpaper(),
        Column(
          children: <Widget>[
            DeskMenuBar(
              telemetry: snapshot.telemetry,
              now: now,
              linked: snapshot.recovery.phase == RecoveryPhase.idle,
              onOpenControls: () =>
                  setState(() => _controlsOpen = !_controlsOpen),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(DexSpace.xxl),
                child: Align(
                  alignment: Alignment.topLeft,
                  // Bounded so the widgets form a block on the left edge rather
                  // than a strip across the top: a row of cards spanning the
                  // window reads as a toolbar, which is not what a widget is.
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 524),
                    child: Wrap(
                      spacing: DexSpace.lg,
                      runSpacing: DexSpace.lg,
                      children: <Widget>[
                        Entrance(
                          order: 1,
                          child: ClockWidget(now: now, recessive: _focused),
                        ),
                        Entrance(
                          order: 2,
                          child: NowPlayingWidget(
                            media: snapshot.media,
                            onAction: widget.onMediaAction,
                            recessive: _focused,
                          ),
                        ),
                        Entrance(
                          order: 3,
                          child: PhoneWidget(
                            telemetry: snapshot.telemetry,
                            recessive: _focused,
                          ),
                        ),
                        Entrance(
                          order: 4,
                          child: NotificationsWidget(
                            notifications: snapshot.notifications,
                            status: snapshot.notificationStatus,
                            now: now,
                            recessive: _focused,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Entrance(
              order: 5,
              rise: 18,
              child: Dock(
                windows: snapshot.windows,
                onOpenLauncher: widget.onOpenLauncher,
                onFocus: widget.onFocusWindow,
                onClose: widget.onCloseWindow,
              ),
            ),
          ],
        ),
        if (_controlsOpen) ...<Widget>[
          // Click anywhere else to dismiss, as a menu-bar popover should.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _controlsOpen = false),
            ),
          ),
          Positioned(
            top: 34,
            right: DexSpace.sm,
            child: Entrance(
              rise: 6,
              child: ControlCenter(
                telemetry: snapshot.telemetry,
                clipboard: snapshot.clipboard,
                onToggleControl: widget.onToggleControl,
                onToggleClipboardSync: widget.onToggleClipboardSync,
                onSetVolume: widget.onSetVolume,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The wallpaper.
///
/// Drawn rather than shipped as an image: it stays sharp at any window size,
/// adds nothing to the bundle, and follows the theme. Deep graphite with two
/// slow light sources — the amber the instrument casts, and a cold counter-light
/// so the ground never reads as brown.
class _Wallpaper extends StatelessWidget {
  const _Wallpaper();

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[const Color(0xFF0C1017), const Color(0xFF070A0E)]
              : <Color>[const Color(0xFFF7F9FB), const Color(0xFFEAEEF3)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: -260,
            right: -160,
            child: _Glow(
              color: c.signal,
              alpha: isDark ? 0.13 : 0.09,
              size: 820,
            ),
          ),
          Positioned(
            bottom: -300,
            left: -220,
            child: _Glow(
              color: c.trace,
              alpha: isDark ? 0.09 : 0.07,
              size: 760,
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.alpha, required this.size});

  final Color color;
  final double alpha;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
