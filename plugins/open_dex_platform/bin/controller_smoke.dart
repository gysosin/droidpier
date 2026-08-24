import 'dart:async';
import 'dart:io';

import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_dex_platform/open_dex_platform.dart';
import 'package:open_dex_protocol/open_dex_protocol.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 3) {
    stderr.writeln(
      'usage: dart run bin/controller_smoke.dart AGENT_JAR COMPANION_APK SCRCPY_DIRECTORY',
    );
    exitCode = 64;
    return;
  }
  final adb = AdbClient(executable: Platform.environment['ADB_PATH'] ?? 'adb');
  final token = SessionToken.generate();
  final agent = AgentBootComponent(
    adb: adb,
    sessionToken: token,
    agentJarPath: arguments[0],
  );
  final companion = CompanionBootComponent(
    adb: adb,
    sessionToken: token,
    companionApkPath: arguments[1],
  );
  final runtime = Directory(arguments[2]).absolute.path;
  final controller = OpenDexController(
    deviceGateway: AdbDeviceGateway(adb),
    components: [
      agent,
      companion,
      ApplicationCatalogBootComponent(agent: agent),
    ],
    windowGateway: ScrcpyWindowGateway(
      executable: '$runtime/scrcpy',
      serverPath: '$runtime/scrcpy-server',
      adbExecutable: adb.executable,
    ),
  );
  try {
    final discovery = await controller.discoverDevices();
    if (discovery case CommandFailure<List<DeviceSummary>>(:final error)) {
      throw StateError(
        'device discovery failed: ${error.code.name} ${error.technicalDetails ?? error.message}',
      );
    }
    final connection = await controller.connectSelectedDevice();
    if (connection case CommandFailure<void>(:final error)) {
      throw StateError(
        'controller boot failed: ${error.code.name} ${error.technicalDetails ?? error.message}',
      );
    }
    await controller.states
        .firstWhere(
          (state) =>
              state.telemetry.batteryPercentage != null &&
              state.permissions.status == LoadStatus.ready,
        )
        .timeout(
          const Duration(seconds: 3),
          onTimeout: () => controller.snapshot,
        );
    stdout.writeln(
      'boot=${controller.snapshot.boot.phase.name} '
      'applications=${controller.snapshot.applications.length} '
      'battery=${controller.snapshot.telemetry.batteryPercentage} '
      'notificationPermission=${controller.snapshot.permissions.grants['notifications']?.name}',
    );

    final reconnect = await controller.reconnect();
    if (reconnect case CommandFailure<void>(:final error)) {
      throw StateError(
        'controller reconnect failed: ${error.code.name} ${error.technicalDetails ?? error.message}',
      );
    }
    stdout.writeln(
      'recovery=${controller.snapshot.recovery.phase.name} '
      'attempt=${controller.snapshot.recovery.attempt} '
      'applications=${controller.snapshot.applications.length}',
    );

    const packageName = 'com.android.settings';
    final launch = await controller.launchApplication(packageName);
    if (launch case CommandSuccess<String>(value: final sessionId)) {
      stdout.writeln('window=$sessionId status=streaming');
      await Future<void>.delayed(const Duration(seconds: 5));
      await controller.closeWindow(sessionId);
      stdout.writeln('window=$sessionId status=closed');
    } else {
      throw StateError('application launch failed');
    }
  } finally {
    await controller.dispose();
  }
}
