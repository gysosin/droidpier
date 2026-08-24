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

  Future<ProtocolEnvelope> request(
    String type, {
    Map<String, Object?> data = const {},
    String responseType = 'command.result',
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final server = _server;
    if (server == null || !server.isAuthenticated) {
      throw const ProtocolException('The Android agent is unavailable.');
    }
    final requestId =
        'request-${DateTime.now().toUtc().microsecondsSinceEpoch.toRadixString(36)}';
    final response = Completer<ProtocolEnvelope>();
    final subscription = server.messages.listen((message) {
      if (message.type == responseType &&
          message.data['replyTo'] == requestId &&
          !response.isCompleted) {
        response.complete(message);
      }
    });
    try {
      server.send(
        ProtocolEnvelope(
          id: requestId,
          type: type,
          timestamp: DateTime.now().toUtc(),
          data: data,
        ),
      );
      return await response.future.timeout(timeout);
    } finally {
      await subscription.cancel();
    }
  }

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

class CompanionBootComponent implements BootComponent, BackendStateProvider {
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
  StreamSubscription<ProtocolEnvelope>? _eventSubscription;
  final StreamController<BackendStateUpdate> _updates =
      StreamController<BackendStateUpdate>.broadcast(sync: true);
  Set<String> _capabilities = const {};
  Map<String, Object?> _helloData = const {};
  DeviceTelemetry _telemetry = const DeviceTelemetry();
  PermissionState _permissions = const PermissionState();
  final Map<String, NotificationItem> _notifications = {};

  @override
  String get stageId => 'companion';

  Set<String> get capabilities => _capabilities;

  Map<String, Object?> get helloData => _helloData;

  CompanionWebSocketServer? get server => _server;

  @override
  BackendStateUpdate get currentUpdate => BackendStateUpdate(
    telemetry: _telemetry,
    permissions: _permissions,
    notificationStatus: _permissions.status == LoadStatus.idle
        ? LoadStatus.idle
        : _notifications.isEmpty
        ? LoadStatus.empty
        : LoadStatus.ready,
    notifications: List.unmodifiable(_notifications.values),
  );

  @override
  Stream<BackendStateUpdate> get updates => _updates.stream;

  @override
  Future<void> start(DeviceSummary device) async {
    if (!File(companionApkPath).existsSync()) {
      throw _failure('The Android companion APK is missing.');
    }
    final server = CompanionWebSocketServer(sessionToken: sessionToken);
    _server = server;
    _eventSubscription = server.messages.listen(_handleEvent);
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
    await _eventSubscription?.cancel();
    _eventSubscription = null;
    await _bestEffort(
      () => adb.shell(deviceId, const ['am', 'force-stop', packageName]),
    );
    await _bestEffort(() => adb.removeReverse(deviceId, _devicePort));
    await _server?.close();
    _server = null;
    _capabilities = const {};
    _helloData = const {};
    _telemetry = const DeviceTelemetry();
    _permissions = const PermissionState();
    _notifications.clear();
  }

  void _handleEvent(ProtocolEnvelope message) {
    switch (message.type) {
      case 'battery.update':
        final percentage = message.data['percentage'];
        final charging = message.data['charging'];
        _telemetry = DeviceTelemetry(
          batteryPercentage:
              percentage is int && percentage >= 0 && percentage <= 100
              ? percentage
              : null,
          charging: charging == true,
        );
        break;
      case 'permissions.update':
        _permissions = PermissionState(
          status: LoadStatus.ready,
          grants: {
            'notifications': message.data['notifications'] == true
                ? PermissionGrant.granted
                : PermissionGrant.requiresSettings,
          },
        );
        break;
      case 'notification.posted':
        final notification = _notificationFrom(message.data);
        if (notification != null) {
          _notifications[notification.id] = notification;
        }
        break;
      case 'notification.removed':
        final key = message.data['key'];
        if (key is String) _notifications.remove(key);
        break;
      default:
        return;
    }
    if (!_updates.isClosed) _updates.add(currentUpdate);
  }

  static NotificationItem? _notificationFrom(Map<String, Object?> data) {
    final key = data['key'];
    final packageName = data['packageName'];
    final timestamp = data['timestamp'];
    if (key is! String || packageName is! String || timestamp is! int) {
      return null;
    }
    return NotificationItem(
      id: key,
      packageName: packageName,
      title: data['title'] is String ? data['title'] as String : '',
      body: data['body'] is String ? data['body'] as String : '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp).toUtc(),
    );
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
    try {
      final message = await agent.request(
        'apps.list',
        responseType: 'apps.result',
        timeout: responseTimeout,
      );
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
