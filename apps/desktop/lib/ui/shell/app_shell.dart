import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../apps/app_drawer.dart';
import '../boot/boot_screen.dart';
import '../devices/device_selection_dialog.dart';
import '../motion/dex_motion.dart';
import '../panel/side_panel.dart';
import '../permissions/permission_panel.dart';
import '../recovery/recovery_overlay.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import '../widgets/bench_backdrop.dart';
import '../widgets/link_rail.dart';
import '../workspace/taskbar.dart';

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
        BenchBackdrop(
          child: SafeArea(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Expanded(child: _main()),
                      SidePanel(
                        snapshot: _s,
                        now: widget.now,
                        onMediaAction: widget.facade.sendMediaAction,
                        onToggleControl: widget.facade.setDeviceControl,
                        onToggleClipboardSync: widget.facade.setClipboardSync,
                      ),
                    ],
                  ),
                ),
                Taskbar(
                  windows: _s.windows,
                  onFocus: widget.facade.focusWindow,
                  onClose: widget.facade.closeWindow,
                  onOpenDrawer: () => setState(() {
                    _drawerOpen = !_drawerOpen;
                    if (_drawerOpen) {
                      _permissionsOpen = false;
                    }
                  }),
                ),
                LinkRailTrace(telemetry: _s.telemetry, live: !_recovering),
              ],
            ),
          ),
        ),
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
      return AppDrawer(
        status: _s.applicationStatus,
        applications: _s.applications,
        onLaunch: (String pkg) {
          widget.facade.launchApplication(pkg);
          // Launching returns you to the desk; the window opens beside it.
          setState(() => _drawerOpen = false);
        },
        onRefresh: () => widget.facade.discoverDevices(),
      );
    }
    if (_permissionsOpen) {
      return PermissionPanel(
        permissions: _s.permissions,
        onGrant: (_) {},
        onOpenSettings: (_) {},
      );
    }
    return _Desk(
      windowCount: _s.windows
          .where(
            (WindowSessionState w) => w.status != WindowSessionStatus.closed,
          )
          .length,
      onOpenApps: () => setState(() => _drawerOpen = true),
      onOpenPermissions: () => setState(() => _permissionsOpen = true),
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

/// The desk itself.
///
/// Empty by design — streamed apps live in their own OS windows. So this is not
/// a blank state to apologise for; it is the place that tells you what to do
/// next and how many windows you already have open.
class _Desk extends StatelessWidget {
  const _Desk({
    required this.windowCount,
    required this.onOpenApps,
    required this.onOpenPermissions,
  });

  final int windowCount;
  final VoidCallback onOpenApps;
  final VoidCallback onOpenPermissions;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    return Center(
      child: Entrance(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const DexMark(size: 34),
            const SizedBox(height: DexSpace.lg),
            Text(
              windowCount == 0 ? 'Your desk is ready' : 'Your desk is running',
              style: t.headlineMedium,
            ),
            const SizedBox(height: DexSpace.sm),
            Text(
              windowCount == 0
                  ? 'Open an app and it appears in its own window.'
                  : 'Your app windows are open alongside this one.',
              style: t.bodyLarge?.copyWith(color: c.muted),
            ),
            const SizedBox(height: DexSpace.xl),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FilledButton(
                  onPressed: onOpenApps,
                  child: const Text('Open an app'),
                ),
                const SizedBox(width: DexSpace.sm),
                OutlinedButton(
                  onPressed: onOpenPermissions,
                  child: const Text('What the desk can use'),
                ),
              ],
            ),
            const SizedBox(height: DexSpace.xxl),
            Text(
              'app windows open in their own place on your desktop',
              style: DexTheme.data(c, size: 11),
            ),
          ],
        ),
      ),
    );
  }
}
