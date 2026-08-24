import 'dart:async';
import 'dart:io';

import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_dex_protocol/open_dex_protocol.dart';

import 'adb_client.dart';
import 'managed_process.dart';

class AgentBootComponent implements BootComponent {
  AgentBootComponent({
    required this.adb,
    required this.sessionToken,
    required this.agentJarPath,
    this.processLauncher = const SystemManagedProcessLauncher(),
    this.handshakeTimeout = const Duration(seconds: 12),
  });

  static const _devicePort = 3698;
  static const _remotePath = '/data/local/tmp/open-dex-agent.jar';

  final AdbClient adb;
  final ManagedProcessLauncher processLauncher;
  final String sessionToken;
  final String agentJarPath;
  final Duration handshakeTimeout;
  AgentTcpServer? _server;
  ManagedProcess? _process;
  Set<String> _capabilities = const {};
  Map<String, Object?> _helloData = const {};

  @override
  String get stageId => 'agent';

  Set<String> get capabilities => _capabilities;

  Map<String, Object?> get helloData => _helloData;

  AgentTcpServer? get server => _server;

  @override
  Future<void> start(DeviceSummary device) async {
    if (!File(agentJarPath).existsSync()) {
      throw _failure('The Android agent artifact is missing.');
    }
    final server = AgentTcpServer(sessionToken: sessionToken);
    _server = server;
    final hello = Completer<ProtocolEnvelope>();
    final helloSubscription = server.messages.listen((message) {
      if (message.type == 'agent.hello' && !hello.isCompleted) {
        hello.complete(message);
      }
    });
    try {
      final hostPort = await server.start();
      await adb.reverse(device.id, devicePort: _devicePort, hostPort: hostPort);
      await adb.push(device.id, agentJarPath, _remotePath);
      _process = await processLauncher.start(adb.executable, [
        '-s',
        device.id,
        'shell',
        'CLASSPATH=$_remotePath',
        'app_process',
        '/',
        'io.github.shrey113.openandroiddex.agent.Main',
        '--token',
        sessionToken,
        '--port',
        '$_devicePort',
      ]);
      final handshake = await hello.future.timeout(handshakeTimeout);
      _helloData = Map.unmodifiable(handshake.data);
      _capabilities = _readCapabilities(handshake);
    } on Object catch (error) {
      await helloSubscription.cancel();
      await _cleanup(device.id);
      if (error is BackendFailure) rethrow;
      throw _failure(
        error is TimeoutException
            ? 'The Android agent did not complete its handshake.'
            : 'The Android agent could not start.',
        error,
      );
    }
    await helloSubscription.cancel();
  }

  @override
  Future<void> stop(DeviceSummary device) => _cleanup(device.id);

  Future<void> _cleanup(String deviceId) async {
    _process?.kill();
    _process = null;
    await _bestEffort(() => _stopRemoteAgent(deviceId));
    await _bestEffort(() => adb.removeReverse(deviceId, _devicePort));
    await _bestEffort(
      () => adb.shell(deviceId, const ['rm', '-f', _remotePath]),
    );
    await _server?.close();
    _server = null;
    _capabilities = const {};
    _helloData = const {};
  }

  Future<void> _stopRemoteAgent(String deviceId) async {
    final output = await adb.shell(deviceId, const [
      'ps',
      '-A',
      '-o',
      'PID,ARGS',
    ]);
    for (final line in output.split('\n')) {
      if (!line.contains('io.github.shrey113.openandroiddex.agent.Main')) {
        continue;
      }
      final pid = int.tryParse(line.trim().split(RegExp(r'\s+')).first);
      if (pid != null) await adb.shell(deviceId, ['kill', '$pid']);
    }
  }
}

class CompanionBootComponent implements BootComponent {
  CompanionBootComponent({
    required this.adb,
    required this.sessionToken,
    required this.companionApkPath,
    this.handshakeTimeout = const Duration(seconds: 15),
  });

  static const _devicePort = 3699;
  static const packageName = 'io.github.shrey113.openandroiddex.companion';

  final AdbClient adb;
  final String sessionToken;
  final String companionApkPath;
  final Duration handshakeTimeout;
  CompanionWebSocketServer? _server;
  Set<String> _capabilities = const {};
  Map<String, Object?> _helloData = const {};

  @override
  String get stageId => 'companion';

  Set<String> get capabilities => _capabilities;

  Map<String, Object?> get helloData => _helloData;

  CompanionWebSocketServer? get server => _server;

  @override
  Future<void> start(DeviceSummary device) async {
    if (!File(companionApkPath).existsSync()) {
      throw _failure('The Android companion APK is missing.');
    }
    final server = CompanionWebSocketServer(sessionToken: sessionToken);
    _server = server;
    final hello = Completer<ProtocolEnvelope>();
    final helloSubscription = server.messages.listen((message) {
      if (message.type == 'companion.hello' && !hello.isCompleted) {
        hello.complete(message);
      }
    });
    try {
      final hostPort = await server.start();
      await adb.install(device.id, companionApkPath);
      await adb.reverse(device.id, devicePort: _devicePort, hostPort: hostPort);
      await adb.shell(device.id, const ['am', 'force-stop', packageName]);
      await adb.shell(device.id, [
        'am',
        'start-foreground-service',
        '-n',
        '$packageName/.CompanionService',
        '--es',
        'session_token',
        sessionToken,
      ]);
      final handshake = await hello.future.timeout(handshakeTimeout);
      _helloData = Map.unmodifiable(handshake.data);
      _capabilities = _readCapabilities(handshake);
    } on Object catch (error) {
      await helloSubscription.cancel();
      await _cleanup(device.id);
      if (error is BackendFailure) rethrow;
      throw _failure(
        error is TimeoutException
            ? 'The Android companion did not complete its handshake.'
            : 'The Android companion could not start.',
        error,
      );
    }
    await helloSubscription.cancel();
  }

  @override
  Future<void> stop(DeviceSummary device) => _cleanup(device.id);

  Future<void> _cleanup(String deviceId) async {
    await _bestEffort(
      () => adb.shell(deviceId, const ['am', 'force-stop', packageName]),
    );
    await _bestEffort(() => adb.removeReverse(deviceId, _devicePort));
    await _server?.close();
    _server = null;
    _capabilities = const {};
    _helloData = const {};
  }
}

class ApplicationCatalogBootComponent
    implements BootComponent, ApplicationCatalogProvider {
  ApplicationCatalogBootComponent({
    required this.agent,
    this.responseTimeout = const Duration(seconds: 10),
  });

  final AgentBootComponent agent;
  final Duration responseTimeout;
  List<AndroidApplication> _applications = const [];

  @override
  String get stageId => 'applications';

  @override
  List<AndroidApplication> get applications => _applications;

  @override
  Future<void> start(DeviceSummary device) async {
    final server = agent.server;
    if (server == null || !server.isAuthenticated) {
      throw _catalogFailure('The application catalog needs the Android agent.');
    }
    final requestId =
        'apps-${DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36)}';
    final response = Completer<ProtocolEnvelope>();
    final subscription = server.messages.listen((message) {
      if (message.type == 'apps.result' &&
          message.data['replyTo'] == requestId &&
          !response.isCompleted) {
        response.complete(message);
      }
    });
    try {
      server.send(
        ProtocolEnvelope(
          id: requestId,
          type: 'apps.list',
          timestamp: DateTime.now().toUtc(),
        ),
      );
      final message = await response.future.timeout(responseTimeout);
      if (message.data['success'] != true) {
        throw const ProtocolException('Android package query failed.');
      }
      _applications = parseApplications(message.data['applications']);
    } on Object catch (error) {
      throw _catalogFailure(
        error is TimeoutException
            ? 'The Android application list did not arrive in time.'
            : 'Open Android DEX could not load Android applications.',
        error,
      );
    } finally {
      await subscription.cancel();
    }
  }

  @override
  Future<void> stop(DeviceSummary device) async {
    _applications = const [];
  }

  static List<AndroidApplication> parseApplications(Object? value) {
    if (value is! Iterable) return const [];
    final byPackage = <String, AndroidApplication>{};
    for (final item in value) {
      if (item is! Map) continue;
      final packageName = item['packageName'];
      final label = item['label'];
      if (packageName is! String || !_packageName.hasMatch(packageName)) {
        continue;
      }
      byPackage[packageName] = AndroidApplication(
        packageName: packageName,
        label: label is String && label.trim().isNotEmpty
            ? label.trim()
            : packageName,
      );
    }
    final applications = byPackage.values.toList()
      ..sort((left, right) => left.label.compareTo(right.label));
    return List.unmodifiable(applications);
  }

  static final _packageName = RegExp(
    r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$',
  );
}

Set<String> _readCapabilities(ProtocolEnvelope hello) {
  final value = hello.data['capabilities'];
  if (value is! Iterable) return const {};
  final capabilities = <String>{};
  for (final item in value) {
    if (item is String) capabilities.add(item);
  }
  return Set.unmodifiable(capabilities);
}

BackendFailure _failure(String message, [Object? cause]) => BackendFailure(
  OpenDexError(
    code: cause is TimeoutException
        ? OpenDexErrorCode.timeout
        : OpenDexErrorCode.deploymentFailed,
    message: message,
    retryable: true,
    technicalDetails: cause?.toString(),
  ),
);

BackendFailure _catalogFailure(String message, [Object? cause]) =>
    BackendFailure(
      OpenDexError(
        code: cause is TimeoutException
            ? OpenDexErrorCode.timeout
            : OpenDexErrorCode.protocolError,
        message: message,
        retryable: true,
        technicalDetails: cause?.toString(),
      ),
    );

Future<void> _bestEffort(Future<Object?> Function() operation) async {
  try {
    await operation();
  } on Object {
    // Cleanup continues so a disconnected device cannot strand host resources.
  }
}
