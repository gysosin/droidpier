import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:open_dex_api/open_dex_api.dart';

import '../adb_client.dart';
import '../managed_process.dart';
import '../process_executor.dart';

class ScrcpyServerLaunchException implements Exception {
  const ScrcpyServerLaunchException(this.message);

  final String message;

  @override
  String toString() => 'ScrcpyServerLaunchException: $message';
}

class ScrcpyServerLauncher {
  ScrcpyServerLauncher({
    required this.adb,
    this.processLauncher = const SystemManagedProcessLauncher(),
    this.processExecutor = const SystemProcessExecutor(),
    this.stopTimeout = const Duration(seconds: 3),
  });

  final AdbClient adb;
  final ManagedProcessLauncher processLauncher;
  final ProcessExecutor processExecutor;
  final Duration stopTimeout;

  static final Map<String, Future<String>> _localJarHashes = {};

  Future<ScrcpyServerHandle> start({
    required DeviceSummary device,
    required String serverJarPath,
    required int hostPort,
    required String scid,
    required WindowPixelSize displaySize,
    required int dpi,
    String? encoder,
  }) async {
    final serverArguments = _serverArguments(
      scid: scid,
      displaySize: displaySize,
      dpi: dpi,
      encoder: encoder,
    );
    if (!File(serverJarPath).existsSync()) {
      throw ArgumentError.value(
        serverJarPath,
        'serverJarPath',
        'must identify the scrcpy server jar',
      );
    }
    if (hostPort < 1 || hostPort > 65535) {
      throw ArgumentError.value(hostPort, 'hostPort', 'must be a valid port');
    }

    await _ensureServerJar(device.id, serverJarPath);
    final reverseName = 'scrcpy_$scid';
    var reversed = false;
    try {
      await adb.reverseAbstract(
        device.id,
        deviceSocket: reverseName,
        hostPort: hostPort,
      );
      reversed = true;
      final process = await processLauncher.start(
        adb.executable,
        [
          '-s',
          device.id,
          'shell',
          'CLASSPATH=$_remoteServerPath',
          'app_process',
          '/',
          'com.genymobile.scrcpy.Server',
          _serverVersion,
          ...serverArguments,
        ],
        captureOutput: true,
        lineBufferedOutput: true,
      );
      return ScrcpyServerHandle._(
        adb: adb,
        deviceId: device.id,
        reverseName: reverseName,
        process: process,
        stopTimeout: stopTimeout,
      );
    } on Object {
      if (reversed) {
        await _bestEffort(
          () => adb.removeReverseByName(device.id, reverseName),
        );
      }
      rethrow;
    }
  }

  Future<void> _ensureServerJar(String deviceId, String localPath) async {
    final localHash = await _localJarHashes.putIfAbsent(
      localPath,
      () => _hashLocalFile(localPath),
    );
    String? remoteHash;
    try {
      final output = await adb.shell(deviceId, const [
        'sha256sum',
        _remoteServerPath,
      ]);
      remoteHash = _firstHash(output);
    } on AdbException {
      // A missing or unreadable remote jar is repaired by the push below.
    }
    if (remoteHash == localHash) return;
    await adb.push(deviceId, localPath, _remoteServerPath);
  }

  Future<String> _hashLocalFile(String path) async {
    final output = await processExecutor.run('/usr/bin/sha256sum', [
      path,
    ], timeout: const Duration(seconds: 15));
    if (!output.succeeded) {
      throw ScrcpyServerLaunchException(
        'Could not hash the bundled scrcpy server: ${output.stderr.trim()}',
      );
    }
    final hash = _firstHash(output.stdout);
    if (hash == null) {
      throw const ScrcpyServerLaunchException(
        'The bundled scrcpy server returned an invalid SHA-256.',
      );
    }
    return hash;
  }

  static String? _firstHash(String output) {
    final first = output.trim().split(RegExp(r'\s+')).firstOrNull;
    return first != null && _sha256.hasMatch(first)
        ? first.toLowerCase()
        : null;
  }

  static List<String> _serverArguments({
    required String scid,
    required WindowPixelSize displaySize,
    required int dpi,
    required String? encoder,
  }) {
    final scidValue = _scid.hasMatch(scid) ? int.parse(scid, radix: 16) : 0;
    if (scidValue < 1 || scidValue > 0x7fffffff) {
      throw ArgumentError.value(
        scid,
        'scid',
        'must be eight lowercase hex digits in the signed positive range',
      );
    }
    if (displaySize.width < 1 ||
        displaySize.width > 65535 ||
        displaySize.height < 1 ||
        displaySize.height > 65535) {
      throw ArgumentError.value(
        displaySize,
        'displaySize',
        'must fit the scrcpy display protocol',
      );
    }
    if (dpi < 1 || dpi > 65535) {
      throw ArgumentError.value(dpi, 'dpi', 'must be between 1 and 65535');
    }
    final arguments = <String>[
      'scid=$scid',
      'log_level=info',
      'video=true',
      'audio=false',
      'control=true',
      'video_codec=h264',
      'video_bit_rate=8000000',
      'max_fps=60',
      'new_display=${displaySize.width}x${displaySize.height}/$dpi',
      'flex_display=true',
      'vd_system_decorations=false',
      'capture_orientation=@',
      'send_device_meta=true',
      'send_frame_meta=true',
      'send_stream_meta=true',
      'send_dummy_byte=false',
      'cleanup=true',
      'power_on=false',
      'stay_awake=false',
      'show_touches=false',
      'clipboard_autosync=false',
      if (encoder != null) 'video_encoder=$encoder',
    ];
    for (final argument in arguments) {
      final separator = argument.indexOf('=');
      final value = separator < 0
          ? argument
          : argument.substring(separator + 1);
      if (_forbiddenServerValue.hasMatch(value)) {
        throw ArgumentError.value(
          value,
          'serverArgument',
          'contains a character rejected by scrcpy-server',
        );
      }
    }
    return arguments;
  }

  static const _serverVersion = '4.1';
  static const _remoteServerPath = '/data/local/tmp/scrcpy-server.jar';
  static final _scid = RegExp(r'^[0-7][0-9a-f]{7}$');
  static final _sha256 = RegExp(r'^[0-9a-fA-F]{64}$');
  static final _forbiddenServerValue = RegExp(
    r'''[ ;'"*${}?&`#\\|<>\[\]{}()!~]''',
  );
}

class ScrcpyServerHandle {
  ScrcpyServerHandle._({
    required this._adb,
    required this._deviceId,
    required this._reverseName,
    required this._process,
    required this._stopTimeout,
  }) {
    _subscriptions.add(
      _process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_readDisplayLine, onError: _readError),
    );
    _subscriptions.add(
      _process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            _stderr.addLast(line);
            if (_stderr.length > 40) _stderr.removeFirst();
            _readDisplayLine(line);
          }, onError: _readError),
    );
    unawaited(
      _process.exitCode.then((exitCode) {
        if (!_stopped && !_displayId.isCompleted) {
          _displayId.completeError(
            ScrcpyServerLaunchException(
              'scrcpy-server exited with $exitCode before creating a display.'
              '${_stderr.isEmpty ? '' : ' ${_stderr.join(' | ')}'}',
            ),
          );
        }
      }),
    );
  }

  final AdbClient _adb;
  final String _deviceId;
  final String _reverseName;
  final ManagedProcess _process;
  final Duration _stopTimeout;
  final Completer<int> _displayId = Completer<int>();
  final Queue<String> _stderr = Queue<String>();
  final List<StreamSubscription<String>> _subscriptions = [];
  bool _stopped = false;

  Future<int> get displayId => _displayId.future;

  Future<int> get exitCode => _process.exitCode;

  List<String> get stderrTail => List.unmodifiable(_stderr);

  void _readDisplayLine(String line) {
    if (_displayId.isCompleted) return;
    final match = _displayLine.firstMatch(line);
    if (match != null) _displayId.complete(int.parse(match.group(1)!));
  }

  void _readError(Object error, StackTrace stackTrace) {
    if (!_displayId.isCompleted) {
      _displayId.completeError(error, stackTrace);
    }
  }

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    _process.kill();
    try {
      await _process.exitCode.timeout(_stopTimeout);
    } on TimeoutException {
      _process.kill(ProcessSignal.sigkill);
      await _bestEffort(() => _process.exitCode.timeout(_stopTimeout));
    } finally {
      for (final subscription in _subscriptions) {
        await subscription.cancel();
      }
      await _adb.removeReverseByName(_deviceId, _reverseName);
    }
  }

  static final _displayLine = RegExp(r'New display: .*\(id=(\d+)\)');
}

Future<void> _bestEffort(Future<void> Function() operation) async {
  try {
    await operation();
  } on Object {
    // Cleanup continues after a process or reverse mapping already vanished.
  }
}
