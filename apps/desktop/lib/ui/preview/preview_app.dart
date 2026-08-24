import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';

import '../apps/app_drawer.dart';
import '../boot/boot_screen.dart';
import '../devices/device_selection_dialog.dart';
import '../permissions/permission_panel.dart';
import '../recovery/recovery_overlay.dart';
import '../widgets/link_rail.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// UI-owned preview harness.
///
/// Runs the UI against [MockOpenDexFacade] with a scenario switcher, so design
/// work can be reviewed without a device and without touching the real
/// bootstrap in `lib/main.dart` (backend-owned).
///
/// Run with:
///   flutter run -d linux -t lib/ui/preview/preview_app.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadFontsFromDisk();
  runApp(const PreviewApp());
}

/// Load the bundled OFL faces straight off disk.
///
/// The shipped app gets these through a `fonts:` block in `pubspec.yaml`, which
/// is backend-owned (see REQUEST 7 in `docs/PROJECT_SPEC.md`). Until that lands,
/// the preview loads them itself so UI review shows the real type system rather
/// than the system fallback. Preview-only — never do this in the product path.
///
/// Point it at the assets with:
///   --dart-define=OPEN_DEX_FONT_DIR=`/abs/path/to/apps/desktop/assets/fonts`
Future<void> _loadFontsFromDisk() async {
  const String dir = String.fromEnvironment(
    'OPEN_DEX_FONT_DIR',
    defaultValue: 'assets/fonts',
  );
  const Map<String, List<String>> families = <String, List<String>>{
    'InstrumentSans': <String>['InstrumentSans.ttf'],
    'PublicSans': <String>['PublicSans.ttf'],
    'IBMPlexMono': <String>[
      'IBMPlexMono-Regular.ttf',
      'IBMPlexMono-Medium.ttf',
    ],
  };

  for (final MapEntry<String, List<String>> entry in families.entries) {
    final FontLoader loader = FontLoader(entry.key);
    bool any = false;
    for (final String name in entry.value) {
      final File file = File('$dir/$name');
      if (file.existsSync()) {
        loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
        );
        any = true;
      }
    }
    // Silently fall back to the system face if the assets are not where we
    // were told to look — a preview should still open.
    if (any) {
      await loader.load();
    }
  }
}

class PreviewApp extends StatefulWidget {
  const PreviewApp({super.key});

  @override
  State<PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<PreviewApp> {
  final MockOpenDexFacade _facade = MockOpenDexFacade(
    scenario: MockScenario.disconnected,
  );
  MockScenario _scenario = MockScenario.disconnected;
  ThemeMode _mode = ThemeMode.dark;
  _Surface _surface = _Surface.boot;
  String? _selectedDeviceId;

  @override
  void dispose() {
    _facade.dispose();
    super.dispose();
  }

  void _select(MockScenario scenario) {
    setState(() => _scenario = scenario);
    _facade.showScenario(scenario);
  }

  Widget _surfaceFor(OpenDexSnapshot state) {
    switch (_surface) {
      case _Surface.boot:
        return BootScreen(
          boot: state.boot,
          onConnect: () => _select(MockScenario.ready),
          onRetry: () => _select(MockScenario.recovering),
        );
      case _Surface.devices:
        return Center(
          child: DeviceSelectionDialog(
            status: state.deviceStatus,
            devices: state.devices,
            selectedId: _selectedDeviceId ?? state.selectedDevice?.id,
            onSelect: (String id) => setState(() => _selectedDeviceId = id),
            onRefresh: () => _facade.discoverDevices(),
            onConnect: () => _select(MockScenario.ready),
          ),
        );
      case _Surface.apps:
        return Column(
          children: <Widget>[
            Expanded(
              child: AppDrawer(
                status: state.applicationStatus,
                applications: state.applications,
                onLaunch: (String pkg) => _facade.launchApplication(pkg),
                onRefresh: () => _facade.discoverDevices(),
              ),
            ),
            // The rail's third state: collapsed to a live trace.
            LinkRailTrace(
              telemetry: state.telemetry,
              live: state.recovery.phase != RecoveryPhase.failed,
            ),
          ],
        );
      case _Surface.permissions:
        return PermissionPanel(
          permissions: state.permissions,
          onGrant: (String id) => _select(MockScenario.permissionRequired),
          onOpenSettings: (String id) => _select(MockScenario.ready),
        );
      case _Surface.recovery:
        return RecoveryOverlay(
          recovery: state.recovery,
          onReconnect: () => _select(MockScenario.recovering),
          onDisconnect: () => _select(MockScenario.disconnected),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Open Android DEX — UI preview',
      debugShowCheckedModeBanner: false,
      theme: DexTheme.light(),
      darkTheme: DexTheme.dark(),
      themeMode: _mode,
      home: StreamBuilder<OpenDexSnapshot>(
        stream: _facade.states,
        initialData: _facade.snapshot,
        builder: (BuildContext context, AsyncSnapshot<OpenDexSnapshot> snap) {
          final OpenDexSnapshot state = snap.data ?? _facade.snapshot;
          return Column(
            children: <Widget>[
              _PreviewBar(
                scenario: _scenario,
                mode: _mode,
                surface: _surface,
                onSurface: (_Surface s) => setState(() => _surface = s),
                onScenario: _select,
                onToggleMode: () => setState(() {
                  _mode = _mode == ThemeMode.dark
                      ? ThemeMode.light
                      : ThemeMode.dark;
                }),
              ),
              Expanded(child: _surfaceFor(state)),
            ],
          );
        },
      ),
    );
  }
}

/// Harness chrome. Not part of the product UI.
class _PreviewBar extends StatelessWidget {
  const _PreviewBar({
    required this.scenario,
    required this.mode,
    required this.surface,
    required this.onSurface,
    required this.onScenario,
    required this.onToggleMode,
  });

  final MockScenario scenario;
  final ThemeMode mode;
  final _Surface surface;
  final ValueChanged<_Surface> onSurface;
  final ValueChanged<MockScenario> onScenario;
  final VoidCallback onToggleMode;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    // Material ancestor: this bar sits above the Scaffold, so nothing else
    // provides one, and Material widgets such as ChoiceChip require it.
    return Material(
      color: c.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: DexSpace.lg,
          vertical: DexSpace.sm,
        ),
        child: Row(
          children: <Widget>[
            Text('scenario', style: DexTheme.data(c, size: 11)),
            const SizedBox(width: DexSpace.md),
            Expanded(
              child: Wrap(
                spacing: DexSpace.sm,
                children: <Widget>[
                  for (final MockScenario s in MockScenario.values)
                    ChoiceChip(
                      label: Text(s.name),
                      selected: s == scenario,
                      onSelected: (_) => onScenario(s),
                    ),
                ],
              ),
            ),
            IconButton(
              onPressed: onToggleMode,
              tooltip: 'Toggle light and dark',
              icon: Icon(
                mode == ThemeMode.dark ? Icons.light_mode : Icons.dark_mode,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Which product surface the harness is showing.
enum _Surface { boot, devices, apps, permissions, recovery }
