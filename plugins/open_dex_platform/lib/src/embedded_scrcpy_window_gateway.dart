import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';

import 'adb_client.dart';
import 'managed_process.dart';
import 'process_executor.dart';

/// Streams a headless scrcpy recording into a Flutter Linux RGBA texture.
class EmbeddedScrcpyWindowGateway
    implements WindowGateway, ResizableWindowGateway {
  EmbeddedScrcpyWindowGateway({
    required this.executable,
    required this.serverPath,
    required this.ffmpegExecutable,
    required this.adb,
    required this.textureHost,
    this.processLauncher = const SystemManagedProcessLauncher(),
    this.processExecutor = const SystemProcessExecutor(),
    this.startTimeout = const Duration(seconds: 15),
    this.surfaceRetireDelay = const Duration(milliseconds: 34),
    this.pixelSize = const WindowPixelSize(width: 1280, height: 720),
  });

  final String executable;
  final String serverPath;
  final String ffmpegExecutable;
  final AdbClient adb;
  final WindowTextureHost textureHost;
  final ManagedProcessLauncher processLauncher;
  final ProcessExecutor processExecutor;
  final Duration startTimeout;
  final Duration surfaceRetireDelay;
  final WindowPixelSize pixelSize;
  final StreamController<WindowBackendExit> _exits =
      StreamController<WindowBackendExit>.broadcast(sync: true);
  final StreamController<WindowBackendTelemetry> _telemetry =
      StreamController<WindowBackendTelemetry>.broadcast(sync: true);
  final Map<String, _EmbeddedSession> _sessions = {};
  final Set<Future<void>> _retiring = {};
  var _sequence = 0;

  @override
  Stream<WindowBackendExit> get exits => _exits.stream;

  @override
  Stream<WindowBackendTelemetry> get telemetry => _telemetry.stream;

  @override
  Future<WindowBackendSession> launch(
    DeviceSummary device,
    AndroidApplication application, {
    String? sessionId,
  }) async {
    _validateRuntime(device, application);
    final resolvedSessionId =
        sessionId ??
        'embedded-${DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36)}-${++_sequence}';
    if (_sessions.containsKey(resolvedSessionId)) throw _closed();
    final started = await _startSession(
      device,
      application,
      resolvedSessionId,
      pixelSize,
    );
    _sessions[resolvedSessionId] = started.session;
    return started.backend;
  }

  Future<({WindowBackendSession backend, _EmbeddedSession session})>
  _startSession(
    DeviceSummary device,
    AndroidApplication application,
    String resolvedSessionId,
    WindowPixelSize resolvedPixelSize,
  ) async {
    final directory = await Directory.systemTemp.createTemp('open-dex-window-');
    final encodedFifo = '${directory.path}/video.mkv';
    final rawFifo = '${directory.path}/frames.rgba';
    int? textureId;
    ManagedProcess? decoder;
    ManagedProcess? scrcpy;
    final subscriptions = <StreamSubscription<String>>[];
    try {
      await _createFifo(encodedFifo);
      await _createFifo(rawFifo);
      textureId = await textureHost.createRawRgbaTexture(
        fifoPath: rawFifo,
        pixelSize: resolvedPixelSize,
      );
      decoder = await processLauncher.start(ffmpegExecutable, [
        '-hide_banner',
        '-nostdin',
        '-loglevel',
        'error',
        '-progress',
        'pipe:2',
        '-stats_period',
        '1',
        '-nostats',
        '-y',
        '-i',
        encodedFifo,
        '-an',
        // Matroska exposes a 1000 Hz time base for scrcpy's variable-rate
        // stream. FFmpeg's default sync duplicates frames toward that nominal
        // rate, flooding the RGBA pipe with stale pixels. Preserve exactly the
        // frames produced by Android instead.
        '-fps_mode',
        'passthrough',
        '-f',
        'rawvideo',
        '-pix_fmt',
        'rgba',
        rawFifo,
      ], captureOutput: true);
      subscriptions.add(
        _listenDecoderTelemetry(resolvedSessionId, decoder.stderr),
      );
      final displayId = Completer<int>();
      scrcpy = await processLauncher.start(
        executable,
        [
          '--serial=${device.id}',
          '--new-display=${resolvedPixelSize.width}x${resolvedPixelSize.height}/240',
          '--max-fps=60',
          '--video-codec=h264',
          '--video-bit-rate=12M',
          // The RGBA texture has fixed dimensions. Without a locked capture,
          // an app-requested rotation swaps the encoded width and height while
          // preserving the byte count, so the texture misinterprets portrait
          // rows as landscape pixels and visibly stretches the image.
          '--capture-orientation=@',
          '--no-window',
          '--no-audio',
          '--record=$encodedFifo',
          '--record-format=mkv',
          '--print-fps',
          '--start-app=${application.packageName}',
          '--no-terminal-title',
        ],
        environment: {'ADB': adb.executable, 'SCRCPY_SERVER_PATH': serverPath},
        workingDirectory: File(executable).parent.path,
        captureOutput: true,
        lineBufferedOutput: true,
      );
      subscriptions.addAll([
        _listen(resolvedSessionId, scrcpy.stdout, displayId),
        _listen(resolvedSessionId, scrcpy.stderr, displayId),
      ]);
      final session = _EmbeddedSession(
        id: resolvedSessionId,
        device: device,
        application: application,
        pixelSize: resolvedPixelSize,
        directory: directory,
        textureId: textureId,
        decoder: decoder,
        scrcpy: scrcpy,
        subscriptions: subscriptions,
        inputDispatcher: _InputDispatcher(),
      );
      unawaited(
        scrcpy.exitCode.then(
          (code) => _handleUnexpectedExit(resolvedSessionId, session, code),
        ),
      );
      unawaited(
        decoder.exitCode.then(
          (code) => _handleUnexpectedExit(resolvedSessionId, session, code),
        ),
      );
      session.displayId = await displayId.future.timeout(startTimeout);
      await textureHost.waitForFirstFrame(textureId, timeout: startTimeout);
      return (
        backend: WindowBackendSession(
          id: resolvedSessionId,
          displayId: session.displayId,
          surface: WindowSurface(
            textureId: textureId,
            pixelSize: resolvedPixelSize,
          ),
        ),
        session: session,
      );
    } on Object catch (error) {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
      await _stopProcess(scrcpy);
      await _stopProcess(decoder);
      if (textureId != null) {
        await _bestEffort(() => textureHost.closeTexture(textureId!));
      }
      await _deleteSessionDirectory(directory);
      if (error is BackendFailure) rethrow;
      throw _failure('The embedded Android window could not start.', error);
    }
  }

  @override
  Future<WindowBackendSession> resizeSurface(
    String sessionId,
    WindowPixelSize pixelSize,
  ) async {
    final current = _sessions[sessionId];
    if (current == null) throw _closed();
    if (current.pixelSize.width == pixelSize.width &&
        current.pixelSize.height == pixelSize.height) {
      return WindowBackendSession(
        id: sessionId,
        displayId: current.displayId,
        surface: WindowSurface(
          textureId: current.textureId,
          pixelSize: current.pixelSize,
        ),
      );
    }
    final replacement = await _startSession(
      current.device,
      current.application,
      sessionId,
      pixelSize,
    );
    if (!identical(_sessions[sessionId], current)) {
      await _disposeSession(replacement.session);
      throw _closed();
    }
    _sessions[sessionId] = replacement.session;
    _retire(current);
    return replacement.backend;
  }

  @override
  Future<void> close(String sessionId) async {
    final session = _sessions.remove(sessionId);
    if (session != null) await _disposeSession(session);
  }

  @override
  Future<void> sendPointer(String sessionId, WindowPointerSample sample) async {
    final session = _sessions[sessionId];
    final displayId = session?.displayId;
    if (session == null || displayId == null) throw _closed();
    final x = sample.x.round().clamp(0, session.pixelSize.width - 1);
    final y = sample.y.round().clamp(0, session.pixelSize.height - 1);
    final command = switch (sample.phase) {
      WindowPointerPhase.down => [
        'input',
        '-d',
        '$displayId',
        'motionevent',
        'DOWN',
        '$x',
        '$y',
      ],
      WindowPointerPhase.move => [
        'input',
        '-d',
        '$displayId',
        'motionevent',
        'MOVE',
        '$x',
        '$y',
      ],
      WindowPointerPhase.up => [
        'input',
        '-d',
        '$displayId',
        'motionevent',
        'UP',
        '$x',
        '$y',
      ],
      WindowPointerPhase.cancel => [
        'input',
        '-d',
        '$displayId',
        'motionevent',
        'CANCEL',
        '$x',
        '$y',
      ],
      WindowPointerPhase.scroll => [
        'input',
        'mouse',
        '-d',
        '$displayId',
        'roll',
        '${sample.scrollDeltaX}',
        '${sample.scrollDeltaY}',
      ],
    };
    return session.inputDispatcher.submit(
      () async {
        try {
          await adb.shell(session.device.id, command);
        } on Object catch (error) {
          throw _failure(
            'Pointer input could not reach the Android window.',
            error,
          );
        }
      },
      coalescingKey: sample.phase == WindowPointerPhase.move
          ? _pointerMoveKey
          : null,
    );
  }

  @override
  Future<void> sendKey(String sessionId, WindowKeySample sample) async {
    final session = _sessions[sessionId];
    final displayId = session?.displayId;
    if (session == null || displayId == null) throw _closed();
    if (sample.phase == WindowKeyPhase.up) return;
    final character = sample.character;
    final keyCode = _androidKeyCode(sample.physicalKeyId);
    final command = character != null && character.isNotEmpty
        ? [
            'input',
            'keyboard',
            '-d',
            '$displayId',
            'text',
            _inputText(character),
          ]
        : keyCode != null
        ? ['input', 'keyboard', '-d', '$displayId', 'keyevent', '$keyCode']
        : null;
    if (command == null) {
      throw _failure('That keyboard key is not supported yet.');
    }
    return session.inputDispatcher.submit(() async {
      try {
        await adb.shell(session.device.id, command);
      } on Object catch (error) {
        throw _failure(
          'Keyboard input could not reach the Android window.',
          error,
        );
      }
    });
  }

  @override
  Future<void> dispose() async {
    for (final sessionId in [..._sessions.keys]) {
      await close(sessionId);
    }
    await Future.wait([..._retiring]);
    await _exits.close();
    await _telemetry.close();
  }

  StreamSubscription<String> _listen(
    String sessionId,
    Stream<List<int>> output,
    Completer<int> displayId,
  ) => output.transform(utf8.decoder).transform(const LineSplitter()).listen((
    line,
  ) {
    final displayMatch = _displayLine.firstMatch(line);
    final parsedDisplay = displayMatch == null
        ? null
        : int.tryParse(displayMatch.group(1)!);
    if (parsedDisplay != null && !displayId.isCompleted) {
      displayId.complete(parsedDisplay);
    }
    final fpsMatch = _fpsLine.firstMatch(line);
    final fps = fpsMatch == null ? null : double.tryParse(fpsMatch.group(1)!);
    if (fps != null && fps >= 0 && fps <= 60 && !_telemetry.isClosed) {
      _telemetry.add(
        WindowBackendTelemetry(sessionId: sessionId, framesPerSecond: fps),
      );
    }
  });

  StreamSubscription<String> _listenDecoderTelemetry(
    String sessionId,
    Stream<List<int>> output,
  ) => output.transform(utf8.decoder).transform(const LineSplitter()).listen((
    line,
  ) {
    final match = _decoderFpsLine.firstMatch(line.trim());
    final fps = match == null ? null : double.tryParse(match.group(1)!);
    if (fps != null && fps >= 0 && fps <= 60 && !_telemetry.isClosed) {
      _telemetry.add(
        WindowBackendTelemetry(sessionId: sessionId, framesPerSecond: fps),
      );
    }
  });

  Future<void> _createFifo(String path) async {
    final output = await processExecutor.run('/usr/bin/mkfifo', [
      path,
    ], timeout: const Duration(seconds: 3));
    if (!output.succeeded) {
      throw _failure('The Linux frame pipe could not be created.');
    }
  }

  Future<void> _handleUnexpectedExit(
    String sessionId,
    _EmbeddedSession expected,
    int exitCode,
  ) async {
    if (!identical(_sessions[sessionId], expected)) return;
    final session = _sessions.remove(sessionId);
    if (session == null) return;
    await _disposeSession(session);
    if (!_exits.isClosed) {
      _exits.add(WindowBackendExit(sessionId: sessionId, exitCode: exitCode));
    }
  }

  Future<void> _disposeSession(_EmbeddedSession session) async {
    await session.inputDispatcher.close();
    for (final subscription in session.subscriptions) {
      await subscription.cancel();
    }
    await _stopProcess(session.scrcpy);
    await _stopProcess(session.decoder);
    await _bestEffort(() => textureHost.closeTexture(session.textureId));
    await _deleteSessionDirectory(session.directory);
  }

  void _retire(_EmbeddedSession session) {
    late final Future<void> retirement;
    retirement = Future<void>.delayed(surfaceRetireDelay)
        .then((_) => _disposeSession(session))
        .whenComplete(() => _retiring.remove(retirement));
    _retiring.add(retirement);
  }

  static Future<void> _stopProcess(ManagedProcess? process) async {
    if (process == null) return;
    process.kill();
    try {
      await process.exitCode.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      // The process no longer owns a tracked session; OS cleanup is sufficient.
    }
  }

  static Future<void> _deleteSessionDirectory(Directory directory) async {
    final tempRoot = Directory.systemTemp.absolute.path;
    final path = directory.absolute.path;
    if (!path.startsWith(
      '$tempRoot${Platform.pathSeparator}open-dex-window-',
    )) {
      return;
    }
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  void _validateRuntime(DeviceSummary device, AndroidApplication application) {
    if (!Platform.isLinux) {
      throw _failure(
        'Embedded Android windows are currently available on Linux only.',
      );
    }
    if (!File(executable).existsSync() ||
        !File(serverPath).existsSync() ||
        !File('/usr/bin/mkfifo').existsSync()) {
      throw _failure('The embedded video runtime is incomplete.');
    }
    if (!File(ffmpegExecutable).existsSync()) {
      throw _failure(
        'FFmpeg is required to decode embedded Android application video.',
      );
    }
    if (!_packageName.hasMatch(application.packageName)) {
      throw _failure('The Android application identifier is invalid.');
    }
    if (device.id.isEmpty || device.id.contains(RegExp(r'[\x00-\x20]'))) {
      throw _failure('The Android device identifier is invalid.');
    }
  }

  static int? _androidKeyCode(int physicalKeyId) {
    final usage = physicalKeyId & 0xffff;
    if (usage >= 0x04 && usage <= 0x1d) return 29 + usage - 0x04;
    if (usage >= 0x1e && usage <= 0x26) return 8 + usage - 0x1e;
    if (usage == 0x27) return 7;
    return const {
      0x28: 66,
      0x29: 111,
      0x2a: 67,
      0x2b: 61,
      0x2c: 62,
      0x4c: 112,
      0x4f: 22,
      0x50: 21,
      0x51: 20,
      0x52: 19,
    }[usage];
  }

  static String _inputText(String value) => value.replaceAll(' ', '%s');

  static final _packageName = RegExp(
    r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$',
  );
  static final _displayLine = RegExp(r'New display: .*\(id=(\d+)\)');
  static final _fpsLine = RegExp(r'(?:^|\s)(\d+(?:\.\d+)?) fps\s*$');
  static final _decoderFpsLine = RegExp(r'^fps=(\d+(?:\.\d+)?)$');
  static const _pointerMoveKey = 'pointer-move';

  static BackendFailure _closed() =>
      _failure('That embedded Android window has closed.');

  static BackendFailure _failure(String message, [Object? cause]) =>
      BackendFailure(
        OpenDexError(
          code: OpenDexErrorCode.capabilityUnavailable,
          message: message,
          retryable: true,
          capability: 'embedded-application-streaming',
          technicalDetails: cause?.toString(),
        ),
      );
}

class _EmbeddedSession {
  _EmbeddedSession({
    required this.id,
    required this.device,
    required this.application,
    required this.pixelSize,
    required this.directory,
    required this.textureId,
    required this.decoder,
    required this.scrcpy,
    required this.subscriptions,
    required this.inputDispatcher,
  });

  final String id;
  final DeviceSummary device;
  final AndroidApplication application;
  final WindowPixelSize pixelSize;
  final Directory directory;
  final int textureId;
  final ManagedProcess decoder;
  final ManagedProcess scrcpy;
  final List<StreamSubscription<String>> subscriptions;
  final _InputDispatcher inputDispatcher;
  int? displayId;
}

/// Keeps Android input ordered without allowing pointer motion to build an
/// unbounded queue of host-side ADB processes.
class _InputDispatcher {
  final Queue<_QueuedInput> _pending = Queue<_QueuedInput>();
  Future<void> _drained = Future<void>.value();
  bool _isDraining = false;
  bool _isClosed = false;

  Future<void> submit(
    Future<void> Function() operation, {
    Object? coalescingKey,
  }) {
    if (_isClosed) {
      return Future<void>.error(EmbeddedScrcpyWindowGateway._closed());
    }
    final completion = Completer<void>();
    if (coalescingKey != null &&
        _pending.isNotEmpty &&
        _pending.last.coalescingKey == coalescingKey) {
      final pending = _pending.last;
      pending.operation = operation;
      pending.completions.add(completion);
    } else {
      _pending.add(
        _QueuedInput(
          operation: operation,
          coalescingKey: coalescingKey,
          completions: [completion],
        ),
      );
    }
    if (!_isDraining) {
      _isDraining = true;
      _drained = _drain();
    }
    return completion.future;
  }

  Future<void> close() async {
    _isClosed = true;
    await _drained;
  }

  Future<void> _drain() async {
    while (_pending.isNotEmpty) {
      final queued = _pending.removeFirst();
      try {
        await queued.operation();
        for (final completion in queued.completions) {
          completion.complete();
        }
      } on Object catch (error, stackTrace) {
        for (final completion in queued.completions) {
          completion.completeError(error, stackTrace);
        }
      }
    }
    _isDraining = false;
  }
}

class _QueuedInput {
  _QueuedInput({
    required this.operation,
    required this.coalescingKey,
    required this.completions,
  });

  Future<void> Function() operation;
  final Object? coalescingKey;
  final List<Completer<void>> completions;
}

Future<void> _bestEffort(Future<void> Function() operation) async {
  try {
    await operation();
  } on Object {
    // Cleanup continues when one native resource already exited.
  }
}
