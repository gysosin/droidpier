import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_tokens.dart';
import '../widgets/bench_backdrop.dart';
import '../workspace/window_model.dart';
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
    required this.onManagePhones,
    required this.onOpenPermissions,
    required this.windows,
    required this.minimisedWindows,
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
  final VoidCallback onManagePhones;
  final VoidCallback onOpenPermissions;

  /// Passed through to the dock so a minimised window can be restored from it.
  final List<WorkspaceWindow> windows;
  final Set<String> minimisedWindows;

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
        const DexWallpaper(),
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
                windows: widget.windows,
                minimised: widget.minimisedWindows,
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
                // The transport the selected phone is on decides whether the
                // Wi-Fi control is safe to offer at all.
                connectionKind: snapshot.selectedDevice?.connectionKind,
                onToggleControl: widget.onToggleControl,
                onToggleClipboardSync: widget.onToggleClipboardSync,
                onSetVolume: widget.onSetVolume,
                // Closing the popover is part of the action: leaving it open
                // behind a full surface means the next click on the status
                // cluster dismisses it instead of opening it.
                onManagePhones: () {
                  setState(() => _controlsOpen = false);
                  widget.onManagePhones();
                },
                onOpenPermissions: () {
                  setState(() => _controlsOpen = false);
                  widget.onOpenPermissions();
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}
