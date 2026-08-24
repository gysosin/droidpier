import 'dart:io';

import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_dex_platform/open_dex_platform.dart';
import 'package:open_dex_protocol/open_dex_protocol.dart';

OpenDexFacade createFacade() {
  final scenario = _scenarioFromEnvironment();
  if (scenario != null) return MockOpenDexFacade(scenario: scenario);

  final adb = AdbClient(executable: Platform.environment['ADB_PATH'] ?? 'adb');
  final token = SessionToken.generate();
  final agent = AgentBootComponent(
    adb: adb,
    sessionToken: token,
    agentJarPath: _artifactPath(
      environmentKey: 'OPEN_DEX_AGENT_JAR',
      repositoryPath: 'android/agent/build/outputs/open-dex-agent.jar',
    ),
  );
  final companion = CompanionBootComponent(
    adb: adb,
    sessionToken: token,
    companionApkPath: _artifactPath(
      environmentKey: 'OPEN_DEX_COMPANION_APK',
      repositoryPath:
          'android/companion/build/outputs/apk/debug/companion-debug.apk',
    ),
  );
  final clipboard = AgentClipboardBootComponent(agent: agent);
  final scrcpyDirectory = _scrcpyDirectory();
  return OpenDexController(
    deviceGateway: AdbDeviceGateway(adb),
    components: [
      agent,
      companion,
      ApplicationCatalogBootComponent(agent: agent),
      clipboard,
    ],
    windowGateway: ScrcpyWindowGateway(
      executable: '$scrcpyDirectory/scrcpy',
      serverPath: '$scrcpyDirectory/scrcpy-server',
      adbExecutable: adb.executable,
    ),
    deviceCommandGateway: AgentCommandGateway(agent),
    clipboardGateway: clipboard,
  );
}

MockScenario? _scenarioFromEnvironment() {
  const name = String.fromEnvironment('OPEN_DEX_SCENARIO');
  if (name.isEmpty) return null;
  for (final scenario in MockScenario.values) {
    if (scenario.name == name) return scenario;
  }
  return MockScenario.disconnected;
}

String _artifactPath({
  required String environmentKey,
  required String repositoryPath,
}) {
  final override = Platform.environment[environmentKey];
  if (override != null && override.trim().isNotEmpty) {
    return File(override).absolute.path;
  }

  var directory = Directory.current.absolute;
  for (var level = 0; level < 7; level++) {
    final candidate = File('${directory.path}/$repositoryPath');
    if (candidate.existsSync()) return candidate.path;
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }
  return File(repositoryPath).absolute.path;
}

String _scrcpyDirectory() {
  final override = Platform.environment['OPEN_DEX_SCRCPY_DIR'];
  if (override != null && override.trim().isNotEmpty) {
    return Directory(override).absolute.path;
  }

  var directory = Directory.current.absolute;
  for (var level = 0; level < 7; level++) {
    final candidate = Directory(
      '${directory.parent.path}/open-android-dex-tools/scrcpy-v4.1',
    );
    if (File('${candidate.path}/scrcpy').existsSync()) return candidate.path;
    final parent = directory.parent;
    if (parent.path == directory.path) break;
    directory = parent;
  }
  return Directory('scrcpy-v4.1').absolute.path;
}
