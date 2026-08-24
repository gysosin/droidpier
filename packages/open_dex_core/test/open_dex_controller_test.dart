import 'dart:async';

import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:test/test.dart';

void main() {
  test('discovers and auto-selects one authorized device', () async {
    final gateway = FakeDeviceGateway();
    final controller = OpenDexController(deviceGateway: gateway);
    addTearDown(controller.dispose);

    final result = await controller.discoverDevices();

    expect(result, isA<CommandSuccess<List<DeviceSummary>>>());
    expect(controller.snapshot.selectedDevice?.id, 'device-1');
    expect(gateway.started, isTrue);
  });

  test('publishes ordered boot stages while components start', () async {
    final gateway = FakeDeviceGateway();
    final components = [
      FakeBootComponent('agent'),
      FakeBootComponent('companion'),
      FakeBootComponent('applications'),
    ];
    final controller = OpenDexController(
      deviceGateway: gateway,
      components: components,
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();

    final states = <OpenDexSnapshot>[];
    final subscription = controller.states.listen(states.add);
    addTearDown(subscription.cancel);
    final result = await controller.connectSelectedDevice();

    expect(result.isSuccess, isTrue);
    expect(controller.snapshot.boot.phase, BootPhase.ready);
    expect(
      controller.snapshot.boot.stages.map((stage) => stage.status),
      everyElement(StageStatus.complete),
    );
    expect(
      states
          .expand((state) => state.boot.stages)
          .any(
            (stage) =>
                stage.id == 'agent' && stage.status == StageStatus.active,
          ),
      isTrue,
    );
  });

  test('marks the active stage failed with a safe backend error', () async {
    final controller = OpenDexController(
      deviceGateway: FakeDeviceGateway(),
      components: [FailingBootComponent('agent')],
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();

    final result = await controller.connectSelectedDevice();

    expect(result.isSuccess, isFalse);
    expect(controller.snapshot.boot.phase, BootPhase.failed);
    expect(
      controller.snapshot.boot.stages
          .singleWhere((stage) => stage.id == 'agent')
          .status,
      StageStatus.failed,
    );
  });

  test('rolls back components that started before a later failure', () async {
    final started = FakeBootComponent('agent');
    final controller = OpenDexController(
      deviceGateway: FakeDeviceGateway(),
      components: [started, FailingBootComponent('companion')],
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();

    await controller.connectSelectedDevice();

    expect(started.stopCount, 1);
  });

  test('does not report ready when boot components are missing', () async {
    final controller = OpenDexController(
      deviceGateway: FakeDeviceGateway(),
      components: [FakeBootComponent('agent'), FakeBootComponent('companion')],
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();

    final result = await controller.connectSelectedDevice();

    expect(result.isSuccess, isFalse);
    expect(controller.snapshot.boot.phase, BootPhase.failed);
    expect(controller.snapshot.boot.error?.code, OpenDexErrorCode.internal);
  });

  test(
    'launches and closes an application through the window gateway',
    () async {
      final windows = FakeWindowGateway();
      final controller = OpenDexController(
        deviceGateway: FakeDeviceGateway(),
        components: [
          FakeBootComponent('agent'),
          FakeBootComponent('companion'),
          FakeCatalogComponent(),
        ],
        windowGateway: windows,
      );
      addTearDown(controller.dispose);
      await controller.discoverDevices();
      await controller.connectSelectedDevice();

      final launched = await controller.launchApplication('com.example.demo');

      expect(launched, isA<CommandSuccess<String>>());
      expect(
        controller.snapshot.windows.single.status,
        WindowSessionStatus.streaming,
      );
      windows.addTelemetry(controller.snapshot.windows.single.id, 60);
      expect(controller.snapshot.telemetry.framesPerSecond?.value, 60);
      await controller.closeWindow(controller.snapshot.windows.single.id);
      expect(controller.snapshot.windows, isEmpty);
      expect(controller.snapshot.telemetry.framesPerSecond, isNull);
      expect(windows.closed, ['window-1']);
    },
  );

  test('reconnect stops runtime and restarts the same device', () async {
    final gateway = FakeDeviceGateway();
    final components = [
      FakeBootComponent('agent'),
      FakeBootComponent('companion'),
      FakeCatalogComponent(),
    ];
    final controller = OpenDexController(
      deviceGateway: gateway,
      components: components,
      reconnectDelay: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();
    await controller.connectSelectedDevice();

    final phases = <RecoveryPhase>[];
    final subscription = controller.states.listen(
      (state) => phases.add(state.recovery.phase),
    );
    addTearDown(subscription.cancel);
    final result = await controller.reconnect();
    await Future<void>.delayed(Duration.zero);

    expect(result.isSuccess, isTrue);
    expect(gateway.disconnectCount, 1);
    expect(
      components,
      everyElement(
        predicate<FakeBootComponent>((item) => item.startCount == 2),
      ),
    );
    expect(
      components,
      everyElement(predicate<FakeBootComponent>((item) => item.stopCount == 1)),
    );
    expect(
      phases,
      containsAllInOrder([
        RecoveryPhase.detecting,
        RecoveryPhase.reconnecting,
        RecoveryPhase.restartingServices,
        RecoveryPhase.recovered,
      ]),
    );
    expect(controller.snapshot.boot.phase, BootPhase.ready);
  });

  test('reconnect retries discovery and reports recovery attempt', () async {
    final gateway = FakeDeviceGateway(
      discoveries: const [
        [FakeDeviceGateway.device],
        [],
        [FakeDeviceGateway.device],
      ],
    );
    final controller = OpenDexController(
      deviceGateway: gateway,
      components: [
        FakeBootComponent('agent'),
        FakeBootComponent('companion'),
        FakeCatalogComponent(),
      ],
      reconnectAttempts: 2,
      reconnectDelay: Duration.zero,
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();
    await controller.connectSelectedDevice();

    final result = await controller.reconnect();

    expect(result.isSuccess, isTrue);
    expect(controller.snapshot.recovery.phase, RecoveryPhase.recovered);
    expect(controller.snapshot.recovery.attempt, 2);
  });

  test('reconnect fails safely when no device is selected', () async {
    final controller = OpenDexController(deviceGateway: FakeDeviceGateway());
    addTearDown(controller.dispose);

    final result = await controller.reconnect();

    expect(result.isSuccess, isFalse);
    expect(controller.snapshot.recovery.phase, RecoveryPhase.failed);
    expect(
      controller.snapshot.recovery.error?.code,
      OpenDexErrorCode.connectionFailed,
    );
  });

  test('pairs, connects, and forgets a wireless device', () async {
    final wireless = FakeWirelessDeviceGateway();
    final controller = OpenDexController(
      deviceGateway: FakeDeviceGateway(),
      wirelessDeviceGateway: wireless,
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();

    final paired = await controller.pairWirelessDevice(
      host: '192.0.2.20',
      pairingPort: 37123,
      pairingCode: '123456',
    );
    final connected = await controller.connectWirelessDevice(
      host: '192.0.2.20',
      port: 38888,
    );

    expect(paired.isSuccess, isTrue);
    expect(connected, isA<CommandSuccess<DeviceSummary>>());
    expect(
      controller.snapshot.selectedDevice?.connectionKind,
      DeviceConnectionKind.wifi,
    );
    expect(wireless.pairingPort, 37123);

    final forgotten = await controller.forgetWirelessDevice(
      controller.snapshot.selectedDevice!.id,
    );

    expect(forgotten.isSuccess, isTrue);
    expect(controller.snapshot.selectedDevice, isNull);
    expect(controller.snapshot.devices, hasLength(1));
  });

  test('does not disable the Wi-Fi transport of the selected device', () async {
    final wireless = FakeWirelessDeviceGateway();
    final commands = FakeDeviceCommandGateway();
    final controller = OpenDexController(
      deviceGateway: FakeDeviceGateway(),
      wirelessDeviceGateway: wireless,
      deviceCommandGateway: commands,
    );
    addTearDown(controller.dispose);
    await controller.discoverDevices();
    await controller.connectWirelessDevice(host: '192.0.2.20', port: 38888);

    final blocked = await controller.setDeviceControl(
      DeviceControl.wifi,
      false,
    );

    expect(blocked, isA<CommandFailure<void>>());
    expect((blocked as CommandFailure<void>).error.capability, 'wifi-control');
    expect(commands.controls, isEmpty);

    await controller.selectDevice(FakeDeviceGateway.device.id);
    final allowed = await controller.setDeviceControl(
      DeviceControl.wifi,
      false,
    );

    expect(allowed.isSuccess, isTrue);
    expect(commands.controls, [(DeviceControl.wifi, false)]);
    expect(controller.snapshot.telemetry.wifiEnabled, isFalse);
  });

  test('writes clipboard text and toggles sync through its gateway', () async {
    final clipboard = FakeClipboardGateway();
    final controller = OpenDexController(
      deviceGateway: FakeDeviceGateway(),
      clipboardGateway: clipboard,
    );
    addTearDown(controller.dispose);

    final written = await controller.setClipboardText('shared text');
    final disabled = await controller.setClipboardSync(false);

    expect(written.isSuccess, isTrue);
    expect(disabled.isSuccess, isTrue);
    expect(controller.snapshot.clipboard.text, 'shared text');
    expect(controller.snapshot.clipboard.syncEnabled, isFalse);

    final tooLarge = await controller.setClipboardText('x' * 65537);
    expect(tooLarge.isSuccess, isFalse);
    expect(clipboard.writes, 1);
  });
}

class FakeDeviceGateway implements DeviceGateway {
  FakeDeviceGateway({List<List<DeviceSummary>>? discoveries})
    : _discoveries = [...?discoveries];

  bool started = false;
  int disconnectCount = 0;
  final List<List<DeviceSummary>> _discoveries;

  static const device = DeviceSummary(
    id: 'device-1',
    name: 'Test phone',
    connectionKind: DeviceConnectionKind.usb,
    status: DeviceStatus.authorized,
  );

  @override
  Future<void> start() async => started = true;

  @override
  Future<List<DeviceSummary>> discoverDevices() async =>
      _discoveries.isEmpty ? const [device] : _discoveries.removeAt(0);

  @override
  Future<DeviceSummary> prepareDevice(DeviceSummary device) async => device;

  @override
  Future<void> disconnectDevice(DeviceSummary device) async {
    disconnectCount++;
  }
}

class FakeBootComponent implements BootComponent {
  FakeBootComponent(this.stageId);

  int startCount = 0;
  int stopCount = 0;

  @override
  final String stageId;

  @override
  Future<void> start(DeviceSummary device) async => startCount++;

  @override
  Future<void> stop(DeviceSummary device) async => stopCount++;
}

class FailingBootComponent extends FakeBootComponent {
  FailingBootComponent(super.stageId);

  @override
  Future<void> start(DeviceSummary device) async {
    throw const BackendFailure(
      OpenDexError(
        code: OpenDexErrorCode.deploymentFailed,
        message: 'The Android agent could not start.',
        retryable: true,
      ),
    );
  }
}

class FakeCatalogComponent extends FakeBootComponent
    implements ApplicationCatalogProvider {
  FakeCatalogComponent() : super('applications');

  @override
  List<AndroidApplication> get applications => const [
    AndroidApplication(packageName: 'com.example.demo', label: 'Demo'),
  ];
}

class FakeWindowGateway implements WindowGateway {
  final _exits = StreamController<WindowBackendExit>.broadcast();
  final _telemetry = StreamController<WindowBackendTelemetry>.broadcast(
    sync: true,
  );
  final closed = <String>[];

  @override
  Stream<WindowBackendExit> get exits => _exits.stream;

  @override
  Stream<WindowBackendTelemetry> get telemetry => _telemetry.stream;

  void addTelemetry(String sessionId, double framesPerSecond) {
    _telemetry.add(
      WindowBackendTelemetry(
        sessionId: sessionId,
        framesPerSecond: framesPerSecond,
      ),
    );
  }

  @override
  Future<WindowBackendSession> launch(
    DeviceSummary device,
    AndroidApplication application,
  ) async => const WindowBackendSession(id: 'window-1', displayId: 12);

  @override
  Future<void> close(String sessionId) async => closed.add(sessionId);

  @override
  Future<void> dispose() async {
    await _exits.close();
    await _telemetry.close();
  }
}

class FakeWirelessDeviceGateway implements WirelessDeviceGateway {
  int? pairingPort;

  @override
  Future<void> pair({
    required String host,
    required int pairingPort,
    required String pairingCode,
  }) async {
    this.pairingPort = pairingPort;
  }

  @override
  Future<DeviceSummary> connect({
    required String host,
    required int port,
  }) async => DeviceSummary(
    id: '$host:$port',
    name: 'Wireless phone',
    connectionKind: DeviceConnectionKind.wifi,
    status: DeviceStatus.authorized,
  );

  @override
  Future<void> forget(String deviceId) async {}
}

class FakeDeviceCommandGateway implements DeviceCommandGateway {
  final controls = <(DeviceControl, bool)>[];

  @override
  Future<void> setDeviceControl(DeviceControl control, bool enabled) async {
    controls.add((control, enabled));
  }

  @override
  Future<void> sendMediaAction(MediaAction action) async {}

  @override
  Future<void> setVolume(String stream, int value) async {}
}

class FakeClipboardGateway implements ClipboardGateway {
  @override
  ClipboardState clipboard = const ClipboardState();
  int writes = 0;

  @override
  void setSyncEnabled(bool enabled) {
    clipboard = ClipboardState(
      kind: clipboard.kind,
      text: clipboard.text,
      syncEnabled: enabled,
    );
  }

  @override
  Future<void> writeText(String text) async {
    writes++;
    clipboard = ClipboardState(
      kind: text.isEmpty ? ClipboardKind.empty : ClipboardKind.text,
      text: text.isEmpty ? null : text,
      syncEnabled: clipboard.syncEnabled,
    );
  }
}
