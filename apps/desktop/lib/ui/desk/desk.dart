import 'package:flutter/material.dart';
import '../theme/glass.dart';
import 'package:flutter/services.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_tokens.dart';
import '../widgets/bench_backdrop.dart';
import '../workspace/window_model.dart';
import 'control_center.dart';
import 'desk_icons.dart';
import 'desk_widgets.dart';
import 'notification_center.dart';
import 'phone_mirror.dart';
import 'taskbar_bar.dart';

/// The desk — the product's home screen.
///
/// A desktop environment should look inhabited, so this is a real desktop:
/// wallpaper, widgets docked down the right edge, and a taskbar along the
/// bottom carrying the apps button, the running windows and the tray. The
/// arrangement follows the operator's `Meridian Desk` reference rather than a
/// direction invented here.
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
    required this.onOpenSettings,
    required this.onLaunchApplication,
    required this.onDismissNotification,
    required this.onActivateNotification,
    required this.onDismissAllNotifications,
    required this.workspace,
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
  final VoidCallback onOpenSettings;

  /// Launching from the mirrored phone goes through the same path as launching
  /// from the drawer — there is one way to start an app, not two.
  final ValueChanged<AndroidApplication> onLaunchApplication;

  /// Notification actions. The phone owns the list; these ask it to change and
  /// resolve when it has answered.
  final Future<void> Function(String id) onDismissNotification;
  final Future<void> Function(String id) onActivateNotification;
  final Future<void> Function() onDismissAllNotifications;

  /// The window compositor, painted between the desk's furniture and its
  /// taskbar.
  ///
  /// The desk used to be the workspace's `emptyChild`, which put every app
  /// window *above* the taskbar, tray and phone mirror — maximise an app and
  /// the taskbar was gone until you moved the window. Hosting the workspace
  /// here instead lets the desk order its own layers, and lets the taskbar
  /// reserve the work area so a window cannot be dragged underneath it.
  final Widget workspace;

  /// Passed through to the dock so a minimised window can be restored from it.
  final List<WorkspaceWindow> windows;
  final Set<String> minimisedWindows;

  @override
  State<Desk> createState() => _DeskState();
}

class _DeskState extends State<Desk> {
  bool _controlsOpen = false;
  // The phone mirror does not start shown. It is a decorative preview, not a
  // live view of the real phone, so auto-opening it read as a broken mirror —
  // the operator asked for it not to start on its own. It can still be opened
  // from the tray when a real live mirror lands.
  bool _mirrorOpen = false;
  bool _notificationsOpen = false;

  /// The band reserved at the bottom for the floating dock, so a maximised
  /// window stays above it rather than running underneath. Covers the dock's
  /// glass (~52) plus its float margin (~12) with a small gap.
  static const double _taskbarHeight = 72;
  static const double _mirrorWidth = 208;
  static const double _widgetColumnWidth = 300;

  /// Whether the desk is wide enough to show the mirror beside the widgets.
  ///
  /// The mirror is `Positioned`, so when the window is narrow it does not
  /// overflow and complain — it silently slides under the widget column and
  /// over the desk icons. Nothing in the test suite could see that. Below this
  /// width the phone is the first thing to go: the widgets carry the same
  /// battery and radio state in less room.
  static bool _roomForMirror(BuildContext context) =>
      MediaQuery.sizeOf(context).width >=
      _widgetColumnWidth +
          _mirrorWidth +
          // The desk icons own the left edge; without counting them the mirror
          // clears the widget column and lands on top of the icons instead.
          DeskIcons.tileWidth +
          DexSpace.xxl * 2;

  OpenDexSnapshot get snapshot => widget.snapshot;
  DateTime get now => widget.now;

  /// Whether an Android window has focus, so the widgets should recede.
  ///
  /// Only a window that is actually streaming counts. A window spends its first
  /// moments in `starting`, and during recovery it passes through
  /// `reconnecting` — taking focus on and off as it goes. Every one of those
  /// transitions used to fade all four widgets between full and half opacity,
  /// which reads as the desk blinking.
  /// Whether any window is actually delivering video right now.
  ///
  /// Distinct from [_focused]: an unfocused window still streams, and it is the
  /// streaming — not the focus — that makes a blur above it expensive.
  bool get _streaming => snapshot.windows.any(
    (WindowSessionState w) =>
        w.status == WindowSessionStatus.streaming && w.surface != null,
  );

  bool get _focused => snapshot.windows.any(
    (WindowSessionState w) =>
        w.isFocused && w.status == WindowSessionStatus.streaming,
  );

  @override
  Widget build(BuildContext context) {
    // Layer order, deliberately: wallpaper, desk furniture, the phone, then
    // app windows over all of that, then the taskbar over the windows, then
    // the popovers the taskbar opens. Every desktop keeps its taskbar on top;
    // this one did not, because the desk was the workspace's background.
    //
    // While a window streams, blur across the whole desk is switched off. A
    // BackdropFilter re-blurs its backdrop every frame the backdrop changes, so
    // dozens of glass panels over a live 60 fps texture re-blur the scene
    // continuously — which read as the desk flickering. Flat translucent glass
    // is nearly indistinguishable at these alphas and costs nothing.
    return GlassBlurScope(
      enabled: !_streaming,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const DexWallpaper(),
        Column(
          children: <Widget>[
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: DeskIcons(
                      applications: snapshot.applications,
                      onLaunch: widget.onLaunchApplication,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      0,
                      DexSpace.lg,
                      DexSpace.lg,
                      DexSpace.lg,
                    ),
                    child: SizedBox(
                      width: _widgetColumnWidth,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Entrance(
                              order: 1,
                              child: ClockWidget(now: now, recessive: _focused),
                            ),
                            const SizedBox(height: DexSpace.md),
                            Entrance(
                              order: 2,
                              child: NowPlayingWidget(
                                media: snapshot.media,
                                onAction: widget.onMediaAction,
                                recessive: _focused,
                              ),
                            ),
                            const SizedBox(height: DexSpace.md),
                            Entrance(
                              order: 3,
                              child: PhoneWidget(
                                telemetry: snapshot.telemetry,
                                device: snapshot.selectedDevice,
                                recessive: _focused,
                              ),
                            ),
                            const SizedBox(height: DexSpace.md),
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
                ],
              ),
            ),
            // Reserves the taskbar's height so desk furniture never sits under
            // it. The taskbar itself is painted later, above the windows.
            const SizedBox(height: _taskbarHeight),
          ],
        ),
        // App windows: over the desk's furniture, under its taskbar, and inset
        // by the taskbar's height so one cannot be dragged out of reach.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: _taskbarHeight,
          child: widget.workspace,
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Entrance(
            order: 5,
            rise: 18,
            child: TaskbarBar(
              windows: widget.windows,
              minimised: widget.minimisedWindows,
              onOpenLauncher: widget.onOpenLauncher,
              onFocus: widget.onFocusWindow,
              onClose: widget.onCloseWindow,
              trailing: SystemTray(
                now: now,
                telemetry: snapshot.telemetry,
                // The tray dot claimed "linked" whenever recovery was
                // idle, which is also true before the agent has ever
                // connected. It has to mean the phone can actually be
                // commanded, or it is telling people the opposite of the
                // truth right when they need it.
                linked:
                    snapshot.recovery.phase == RecoveryPhase.idle &&
                    snapshot.agentStatus == AgentConnectionStatus.connected,
                onOpenControls: () =>
                    setState(() => _controlsOpen = !_controlsOpen),
                onOpenNotifications: () =>
                    setState(() => _notificationsOpen = true),
                notificationCount: snapshot.notifications.length,
                phoneVisible: _mirrorOpen,
                onTogglePhone: () => setState(() => _mirrorOpen = !_mirrorOpen),
              ),
            ),
          ),
        ),
        if (_mirrorOpen && _roomForMirror(context))
          Positioned(
            // Beside the widget column, not under it: stacking them cost two
            // widgets off the bottom of the screen.
            right: _widgetColumnWidth + DexSpace.lg + DexSpace.md,
            bottom: _taskbarHeight + DexSpace.md,
            child: Entrance(
              order: 4,
              rise: 12,
              child: PhoneMirror(
                width: _mirrorWidth,
                overVideo: _streaming,
                snapshot: snapshot,
                now: now,
                onClose: () => setState(() => _mirrorOpen = false),
                onLaunch: widget.onLaunchApplication,
              ),
            ),
          ),
        if (_notificationsOpen)
          // A surface that only closes by clicking outside it is a dead end
          // for anyone using the keyboard.
          Focus(
            autofocus: true,
            onKeyEvent: (FocusNode _, KeyEvent event) {
              if (event is KeyDownEvent &&
                  event.logicalKey == LogicalKeyboardKey.escape) {
                setState(() => _notificationsOpen = false);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: NotificationCenter(
              notifications: snapshot.notifications,
              status: snapshot.notificationStatus,
              applications: snapshot.applications,
              now: now,
              onClose: () => setState(() => _notificationsOpen = false),
              onDismiss: widget.onDismissNotification,
              onActivate: widget.onActivateNotification,
              onDismissAll: widget.onDismissAllNotifications,
              onOpenPermissions: () {
                setState(() => _notificationsOpen = false);
                widget.onOpenPermissions();
              },
            ),
          ),
        if (_controlsOpen) ...<Widget>[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _controlsOpen = false),
            ),
          ),
          // Anchored above the tray, which is where it opens from.
          Positioned(
            bottom: _taskbarHeight + 6,
            right: DexSpace.md,
            child: Entrance(
              rise: 6,
              child: ControlCenter(
                telemetry: snapshot.telemetry,
                clipboard: snapshot.clipboard,
                connectionKind: snapshot.selectedDevice?.connectionKind,
                agentStatus: snapshot.agentStatus,
                onToggleControl: widget.onToggleControl,
                onToggleClipboardSync: widget.onToggleClipboardSync,
                onSetVolume: widget.onSetVolume,
                onManagePhones: () {
                  setState(() => _controlsOpen = false);
                  widget.onManagePhones();
                },
                onOpenPermissions: () {
                  setState(() => _controlsOpen = false);
                  widget.onOpenPermissions();
                },
                onOpenSettings: () {
                  setState(() => _controlsOpen = false);
                  widget.onOpenSettings();
                },
              ),
            ),
          ),
        ],
        ],
      ),
    );
  }
}
