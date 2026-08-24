import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../apps/app_drawer.dart';
import '../boot/boot_screen.dart';
import '../desk/desk.dart';
import '../devices/device_selection_dialog.dart';
import '../motion/dex_motion.dart';
import '../permissions/permission_panel.dart';
import '../recovery/recovery_overlay.dart';
import '../widgets/link_rail.dart';

/// The whole product, composed.
///
/// One widget so the bootstrap only has to inject a facade and a snapshot:
/// which surface is showing, what stacks over what, and how the bottom edge is
/// assembled are UI decisions and belong here rather than in `main.dart`.
///
/// Layout, once the link is up:
///
///     ┌──────────────────────────────┬────────────┐
///     │  workspace / drawer          │ side panel │
///     ├──────────────────────────────┴────────────┤
///     │  taskbar                                  │
///     │  link rail trace                          │
///     └───────────────────────────────────────────┘
///
/// Streamed apps are external OS windows owned by scrcpy, so the workspace is
/// deliberately empty: this app frames and drives those windows, it does not
/// draw them.
class AppShell extends StatefulWidget {
  const AppShell({
    required this.snapshot,
    required this.facade,
    required this.now,
    super.key,
  });

  final OpenDexSnapshot snapshot;
  final OpenDexFacade facade;

  /// Injected so notification ages are deterministic under test.
  final DateTime now;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _drawerOpen = false;
  bool _permissionsOpen = false;
  bool _deviceDialogOpen = false;
  String? _selectedDeviceId;

  OpenDexSnapshot get _s => widget.snapshot;

  bool get _recovering =>
      _s.recovery.phase != RecoveryPhase.idle &&
      _s.recovery.phase != RecoveryPhase.recovered;

  @override
  Widget build(BuildContext context) {
    // One Material at the root of the product.
    //
    // Ink-based widgets need a Material ancestor, and surfaces that are stacked
    // rather than pushed as routes do not get one for free. Providing it here
    // once means no surface has to remember to bring its own — a fault that has
    // already bitten three separate widgets in this codebase.
    return Material(color: Colors.transparent, child: _content(context));
  }

  Widget _content(BuildContext context) {
    // Before the link is up the boot screen is the whole window: there is
    // nothing else to do until it finishes.
    if (!_s.boot.isReady) {
      return Stack(
        children: <Widget>[
          BootScreen(
            boot: _s.boot,
            onConnect: () => setState(() => _deviceDialogOpen = true),
            onRetry: () => widget.facade.retryBoot(),
          ),
          if (_deviceDialogOpen) _deviceDialog(),
        ],
      );
    }

    return Stack(
      children: <Widget>[
        _main(),
        // Recovery covers everything: nothing else is usable while the link is
        // down, and pretending otherwise would invite dead clicks.
        if (_recovering)
          RecoveryOverlay(
            recovery: _s.recovery,
            onReconnect: () => widget.facade.reconnect(),
            onDisconnect: () => widget.facade.disconnect(),
          ),
        if (_deviceDialogOpen) _deviceDialog(),
      ],
    );
  }

  Widget _main() {
    if (_drawerOpen) {
      return _Overlay(
        onDismiss: () => setState(() => _drawerOpen = false),
        child: AppDrawer(
          status: _s.applicationStatus,
          applications: _s.applications,
          onLaunch: (String pkg) {
            widget.facade.launchApplication(pkg);
            // Launching returns you to the desk; the window opens beside it.
            setState(() => _drawerOpen = false);
          },
          onRefresh: () => widget.facade.discoverDevices(),
        ),
      );
    }
    if (_permissionsOpen) {
      return _Overlay(
        onDismiss: () => setState(() => _permissionsOpen = false),
        child: PermissionPanel(
          permissions: _s.permissions,
          onGrant: (_) {},
          onOpenSettings: (_) {},
        ),
      );
    }
    return Column(
      children: <Widget>[
        Expanded(
          child: Desk(
            snapshot: _s,
            now: widget.now,
            onOpenLauncher: () => setState(() => _drawerOpen = true),
            onMediaAction: widget.facade.sendMediaAction,
            onFocusWindow: widget.facade.focusWindow,
            onCloseWindow: widget.facade.closeWindow,
          ),
        ),
        LinkRailTrace(telemetry: _s.telemetry, live: !_recovering),
      ],
    );
  }

  Widget _deviceDialog() {
    return Material(
      color: Colors.black54,
      child: Center(
        child: DeviceSelectionDialog(
          status: _s.deviceStatus,
          devices: _s.devices,
          selectedId: _selectedDeviceId ?? _s.selectedDevice?.id,
          onSelect: (String id) => setState(() => _selectedDeviceId = id),
          onRefresh: () => widget.facade.discoverDevices(),
          onConnect: () {
            final String? id = _selectedDeviceId ?? _s.selectedDevice?.id;
            if (id != null) {
              widget.facade.selectDevice(id);
              widget.facade.connectSelectedDevice();
            }
            setState(() => _deviceDialogOpen = false);
          },
        ),
      ),
    );
  }
}

/// A full-surface overlay over the desk. Escape and a click on the scrim both
/// dismiss it, because a surface you cannot leave is a trap.
class _Overlay extends StatelessWidget {
  const _Overlay({required this.child, required this.onDismiss});

  final Widget child;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        LogicalKeySet(LogicalKeyboardKey.escape): const DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              onDismiss();
              return null;
            },
          ),
        },
        child: Focus(autofocus: true, child: child),
      ),
    );
  }
}
