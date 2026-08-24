@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_android_dex/ui/devices/device_selection_dialog.dart';
import 'package:open_android_dex/ui/permissions/permission_panel.dart';
import 'package:open_android_dex/ui/recovery/recovery_overlay.dart';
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
  // Material's icon font is not loaded in the test binding by default, so
  // icons render as tofu. Load it from the SDK cache so goldens show the truth.
  final String flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/personal_projects/open-android-dex-tools/flutter';
  final File iconFont = File(
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(
      Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())),
    );
    await icons.load();
  }

  for (final MapEntry<String, List<String>> entry in families.entries) {
    final FontLoader loader = FontLoader(entry.key);
    for (final String path in entry.value) {
      final File file = File(path);
      if (file.existsSync()) {
        loader.addFont(
          Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
}

Widget _harness(Widget child, ThemeData theme) => MaterialApp(
      theme: theme,
      debugShowCheckedModeBanner: false,
      // Surfaces are never seen on bare white: put them on the product ground
      // so the golden shows what the person actually sees.
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: BenchBackdrop(child: child),
      ),
    );

void main() {
  setUpAll(_loadFonts);

  testWidgets('permissions, mixed grants, dark', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 860));
    await tester.pumpWidget(
      _harness(
        PermissionPanel(
          permissions: const PermissionState(
            status: LoadStatus.ready,
            grants: <String, PermissionGrant>{
              'notifications': PermissionGrant.granted,
              'media': PermissionGrant.denied,
              'audio': PermissionGrant.requiresSettings,
              'clipboard': PermissionGrant.granted,
              'calls': PermissionGrant.unavailable,
            },
          ),
          onGrant: (_) {},
          onOpenSettings: (_) {},
        ),
        DexTheme.dark(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(PermissionPanel),
      matchesGoldenFile('goldens/permissions_dark.png'),
    );
  });

  testWidgets('devices, mixed states, dark', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 700));
    await tester.pumpWidget(
      _harness(
        Center(
          child: DeviceSelectionDialog(
            status: LoadStatus.ready,
            devices: const <DeviceSummary>[
              DeviceSummary(
                id: 'f086a7b',
                name: 'Redmi Note 7 Pro',
                connectionKind: DeviceConnectionKind.usb,
                status: DeviceStatus.authorized,
                androidVersion: '13',
              ),
              DeviceSummary(
                id: '192.168.1.42:5555',
                name: 'Pixel 7a',
                connectionKind: DeviceConnectionKind.wifi,
                status: DeviceStatus.unauthorized,
                androidVersion: '14',
              ),
              DeviceSummary(
                id: 'RFCT80ZZZZZ',
                name: 'Galaxy S21',
                connectionKind: DeviceConnectionKind.usb,
                status: DeviceStatus.offline,
              ),
            ],
            selectedId: 'f086a7b',
            onSelect: (_) {},
            onRefresh: () {},
            onConnect: () {},
          ),
        ),
        DexTheme.dark(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(DeviceSelectionDialog),
      matchesGoldenFile('goldens/devices_dark.png'),
    );
  });

  testWidgets('recovery, failed, dark', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 620));
    await tester.pumpWidget(
      _harness(
        RecoveryOverlay(
          recovery: const RecoveryState(
            phase: RecoveryPhase.failed,
            attempt: 3,
            message: 'The phone stopped answering',
            error: OpenDexError(
              code: OpenDexErrorCode.connectionFailed,
              message: 'The cable was unplugged or the phone went to sleep.',
              retryable: true,
            ),
          ),
          onReconnect: () {},
          onDisconnect: () {},
        ),
        DexTheme.dark(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(RecoveryOverlay),
      matchesGoldenFile('goldens/recovery_failed_dark.png'),
    );
  });
}
