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

    expect(started.stopped, isTrue);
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
}

class FakeDeviceGateway implements DeviceGateway {
  bool started = false;

  static const device = DeviceSummary(
    id: 'device-1',
    name: 'Test phone',
    connectionKind: DeviceConnectionKind.usb,
    status: DeviceStatus.authorized,
  );

  @override
  Future<void> start() async => started = true;

  @override
  Future<List<DeviceSummary>> discoverDevices() async => const [device];

  @override
  Future<DeviceSummary> prepareDevice(DeviceSummary device) async => device;

  @override
  Future<void> disconnectDevice(DeviceSummary device) async {}
}

class FakeBootComponent implements BootComponent {
  FakeBootComponent(this.stageId);

  bool stopped = false;

  @override
  final String stageId;

  @override
  Future<void> start(DeviceSummary device) async {}

  @override
  Future<void> stop(DeviceSummary device) async => stopped = true;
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
