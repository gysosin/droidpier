import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_android_dex/ui/apps/app_drawer.dart';
import 'package:open_android_dex/ui/boot/boot_screen.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_android_dex/ui/desk/desk.dart';
import 'package:open_android_dex/ui/shell/app_shell.dart';
import 'package:open_android_dex/ui/panel/side_panel.dart';
import 'package:open_android_dex/ui/theme/dex_theme.dart';
import 'package:open_android_dex/ui/workspace/taskbar.dart';

/// Responsive-layout coverage.
///
/// The boot screen switches between a two-column and a stacked arrangement at
/// 820 px, the app grid reflows on its own, and the side panel is a fixed 320.
/// None of that was ever exercised, so these drive each surface across the
/// range a desktop window actually gets dragged through and fail on any
/// overflow.
const List<Size> _sizes = <Size>[
  Size(1920, 1080), // maximised
  Size(1280, 800), // typical
  Size(1024, 720), // small laptop
  Size(900, 700), // just above the boot breakpoint
  Size(800, 640), // just below it — stacked layout
  Size(640, 560), // narrow
  Size(480, 620), // very narrow
];

AndroidApplication _app(String label) => AndroidApplication(
  packageName: 'com.example.${label.toLowerCase()}',
  label: label,
);

/// Any RenderFlex overflow is reported through FlutterError, so a clean pump
/// is the assertion.
void _expectNoOverflow(WidgetTester tester, Size size) {
  expect(
    tester.takeException(),
    isNull,
    reason: 'overflow at ${size.width.toInt()}x${size.height.toInt()}',
  );
}

Future<void> _pumpAt(WidgetTester tester, Size size, Widget child) async {
  await tester.binding.setSurfaceSize(size);
  await tester.pumpWidget(
    MaterialApp(
      theme: DexTheme.dark(),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  const BootState booting = BootState(
    phase: BootPhase.awaitingHandshakes,
    message: 'Waiting for the phone to answer',
    stages: <BootStage>[
      BootStage(id: 'adb', label: 'ADB', status: StageStatus.complete),
      BootStage(id: 'device', label: 'Device', status: StageStatus.complete),
      BootStage(
        id: 'agent',
        label: 'Agent :3698',
        status: StageStatus.active,
        detail: 'Handshake sent',
      ),
      BootStage(id: 'companion', label: 'Companion :3699'),
      BootStage(id: 'applications', label: 'Applications'),
    ],
  );

  for (final Size size in _sizes) {
    final String at = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('boot screen lays out at $at', (WidgetTester tester) async {
      await _pumpAt(
        tester,
        size,
        BootScreen(boot: booting, onConnect: () {}, onRetry: () {}),
      );
      _expectNoOverflow(tester, size);
      // Both arrangements must still show the rail; it is the screen.
      expect(find.text('Agent :3698'), findsOneWidget);
    });

    testWidgets('app drawer lays out at $at', (WidgetTester tester) async {
      await _pumpAt(
        tester,
        size,
        AppDrawer(
          status: LoadStatus.ready,
          applications: <AndroidApplication>[
            for (final String l in <String>[
              'Camera',
              'Chrome',
              'Files',
              'Gallery',
              'Maps',
              'Messages',
              'Phone',
              'Settings',
            ])
              _app(l),
          ],
          onLaunch: (_) {},
          onRefresh: () {},
        ),
      );
      _expectNoOverflow(tester, size);
    });

    testWidgets('desk lays out at $at', (WidgetTester tester) async {
      await _pumpAt(
        tester,
        size,
        Desk(
          snapshot: const OpenDexSnapshot(
            media: MediaState(
              status: LoadStatus.ready,
              playback: PlaybackState.playing,
              title: 'Windowlicker',
              artist: 'Aphex Twin',
            ),
            telemetry: DeviceTelemetry(
              batteryPercentage: 62,
              charging: true,
              wifiEnabled: true,
            ),
          ),
          now: DateTime.utc(2026, 8, 24, 22),
          onOpenLauncher: () {},
          onMediaAction: (_) {},
          onFocusWindow: (_) {},
          onCloseWindow: (_) {},
          onToggleControl: (_, _) {},
          onToggleClipboardSync: (_) {},
          onSetVolume: (_, _) {},
        ),
      );
      _expectNoOverflow(tester, size);
      // The clock is the desk's anchor; it must survive every width.
      expect(find.text('CLOCK'), findsOneWidget);
    });

    testWidgets('taskbar lays out at $at', (WidgetTester tester) async {
      await _pumpAt(
        tester,
        size,
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Taskbar(
              windows: <WindowSessionState>[
                for (final String l in <String>['Maps', 'Spotify', 'Camera'])
                  WindowSessionState(
                    id: l,
                    application: _app(l),
                    status: WindowSessionStatus.streaming,
                    isFocused: l == 'Maps',
                  ),
              ],
              onFocus: (_) {},
              onClose: (_) {},
              onOpenDrawer: () {},
            ),
          ],
        ),
      );
      _expectNoOverflow(tester, size);
    });
  }

  // The composed product, not its parts.
  //
  // Surfaces tested in isolation get the full window; inside the shell they get
  // what is left after the rail trace and the menu bar. A clock overflow lived
  // through this whole suite because every case measured the desk alone, so the
  // shell itself is now swept too.
  for (final Size size in _sizes) {
    final String at = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('composed shell lays out at $at', (WidgetTester tester) async {
      final MockOpenDexFacade facade = MockOpenDexFacade(
        scenario: MockScenario.ready,
      );
      addTearDown(facade.dispose);
      await _pumpAt(
        tester,
        size,
        AppShell(
          snapshot: facade.snapshot,
          facade: facade,
          now: DateTime.utc(2026, 8, 24, 22),
        ),
      );
      _expectNoOverflow(tester, size);
    });
  }

  testWidgets('side panel holds its width beside a shrinking workspace', (
    WidgetTester tester,
  ) async {
    for (final Size size in <Size>[
      const Size(1280, 800),
      const Size(900, 700),
      const Size(720, 600),
    ]) {
      await _pumpAt(
        tester,
        size,
        Row(
          children: <Widget>[
            const Expanded(child: SizedBox.expand()),
            SidePanel(
              now: DateTime.utc(2026, 8, 24, 22),
              snapshot: const OpenDexSnapshot(
                media: MediaState(playback: PlaybackState.unavailable),
                telemetry: DeviceTelemetry(batteryPercentage: 62),
              ),
              onMediaAction: (_) {},
              onToggleControl: (_, _) {},
              onToggleClipboardSync: (_) {},
            ),
          ],
        ),
      );
      _expectNoOverflow(tester, size);
    }
  });
}
