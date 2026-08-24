@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_android_dex/ui/panel/side_panel.dart';
import 'package:open_android_dex/ui/theme/dex_theme.dart';
import 'package:open_android_dex/ui/widgets/bench_backdrop.dart';

Future<void> _loadFonts() async {
  const Map<String, List<String>> families = <String, List<String>>{
    'InstrumentSans': <String>['assets/fonts/InstrumentSans.ttf'],
    'PublicSans': <String>['assets/fonts/PublicSans.ttf'],
    'IBMPlexMono': <String>[
      'assets/fonts/IBMPlexMono-Regular.ttf',
      'assets/fonts/IBMPlexMono-Medium.ttf',
    ],
  };
  final String root =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/personal_projects/open-android-dex-tools/flutter';
  final File iconFont = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(
      Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())),
    );
    await icons.load();
  }
  for (final MapEntry<String, List<String>> e in families.entries) {
    final FontLoader loader = FontLoader(e.key);
    for (final String path in e.value) {
      final File f = File(path);
      if (f.existsSync()) {
        loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  // Fixed clock so the relative ages render identically on every run.
  final DateTime now = DateTime.utc(2026, 8, 24, 22, 0);

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('dark', DexTheme.dark()),
    ('light', DexTheme.light()),
  ]) {
    testWidgets('side panel, live phone, $name', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: Colors.transparent,
            body: BenchBackdrop(
              child: Align(
                alignment: Alignment.centerRight,
                child: SidePanel(
                  now: now,
                  snapshot: OpenDexSnapshot(
                    media: const MediaState(
                      status: LoadStatus.ready,
                      playback: PlaybackState.playing,
                      title: 'Windowlicker',
                      artist: 'Aphex Twin',
                    ),
                    telemetry: const DeviceTelemetry(
                      batteryPercentage: 62,
                      charging: true,
                      wifiEnabled: true,
                      bluetoothEnabled: false,
                      airplaneMode: false,
                      rotationLocked: true,
                      // Not reported by this phone: must read as unavailable.
                      torchEnabled: null,
                    ),
                    clipboard: const ClipboardState(
                      kind: ClipboardKind.text,
                      text: 'adb reverse tcp:3698 tcp:3698',
                    ),
                    notificationStatus: LoadStatus.ready,
                    notifications: <NotificationItem>[
                      NotificationItem(
                        id: '1',
                        packageName: 'com.whatsapp',
                        title: 'Priya',
                        body: 'Are we still on for tomorrow?',
                        timestamp: now.subtract(const Duration(minutes: 4)),
                      ),
                      NotificationItem(
                        id: '2',
                        packageName: 'com.google.android.gm',
                        title: 'Build passed',
                        body: 'open-android-dex #182 finished in 4m 12s',
                        timestamp: now.subtract(const Duration(hours: 2)),
                      ),
                    ],
                  ),
                  onMediaAction: (_) {},
                  onToggleControl: (_, _) {},
                  onToggleClipboardSync: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(SidePanel),
        matchesGoldenFile('goldens/side_panel_$name.png'),
      );
    });
  }
}
