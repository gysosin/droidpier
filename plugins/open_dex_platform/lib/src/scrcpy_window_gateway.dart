import 'dart:async';
import 'dart:io';

import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';

import 'managed_process.dart';

class ScrcpyWindowGateway implements WindowGateway {
  ScrcpyWindowGateway({
    required this.executable,
    required this.serverPath,
    this.adbExecutable = 'adb',
    this.processLauncher = const SystemManagedProcessLauncher(),
  });

  final String executable;
  final String serverPath;
  final String adbExecutable;
  final ManagedProcessLauncher processLauncher;
  final StreamController<WindowBackendExit> _exits =
      StreamController<WindowBackendExit>.broadcast(sync: true);
  final Map<String, ManagedProcess> _sessions = {};
  var _sequence = 0;

  @override
  Stream<WindowBackendExit> get exits => _exits.stream;

  @override
  Future<WindowBackendSession> launch(
    DeviceSummary device,
    AndroidApplication application,
  ) async {
    if (!File(executable).existsSync() || !File(serverPath).existsSync()) {
      throw _failure('The scrcpy 4.1 runtime is missing.');
    }
    if (!_packageName.hasMatch(application.packageName)) {
      throw _failure('The Android application identifier is invalid.');
    }
    if (device.id.isEmpty || device.id.contains(RegExp(r'[\x00-\x20]'))) {
      throw _failure('The Android device identifier is invalid.');
    }

    final sessionId =
        'scrcpy-${DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36)}-${++_sequence}';
    try {
      final process = await processLauncher.start(
        executable,
        [
          '--serial=${device.id}',
          '--new-display=1280x720/240',
          '--max-fps=60',
          '--start-app=+${application.packageName}',
          '--window-title=${application.label} — Open Android DEX',
          '--disable-screensaver',
          '--no-terminal-title',
        ],
        environment: {'ADB': adbExecutable, 'SCRCPY_SERVER_PATH': serverPath},
        workingDirectory: File(executable).parent.path,
      );
      _sessions[sessionId] = process;
      unawaited(
        process.exitCode.then((exitCode) {
          if (_sessions.remove(sessionId) != null && !_exits.isClosed) {
            _exits.add(
              WindowBackendExit(sessionId: sessionId, exitCode: exitCode),
            );
          }
        }),
      );
      return WindowBackendSession(id: sessionId);
    } on BackendFailure {
      rethrow;
    } on Object catch (error) {
      throw _failure('The Android application window could not start.', error);
    }
  }

  @override
  Future<void> close(String sessionId) async {
    final process = _sessions.remove(sessionId);
    if (process == null) return;
    process.kill();
    try {
      await process.exitCode.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      // The OS will reap the client; it no longer owns a tracked session.
    }
  }

  @override
  Future<void> dispose() async {
    for (final sessionId in [..._sessions.keys]) {
      await close(sessionId);
    }
    await _exits.close();
  }

  static final _packageName = RegExp(
    r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$',
  );

  static BackendFailure _failure(String message, [Object? cause]) =>
      BackendFailure(
        OpenDexError(
          code: OpenDexErrorCode.capabilityUnavailable,
          message: message,
          retryable: true,
          capability: 'application-streaming',
          technicalDetails: cause?.toString(),
        ),
      );
}
