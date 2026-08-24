import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_dex_platform/open_dex_platform.dart';
import 'package:test/test.dart';

void main() {
  const device = DeviceSummary(
    id: 'test-device',
    name: 'Test phone',
    connectionKind: DeviceConnectionKind.usb,
    status: DeviceStatus.authorized,
  );

  test('agent component reports a typed missing-artifact failure', () async {
    final component = AgentBootComponent(
      adb: AdbClient(executor: _UnusedExecutor()),
      sessionToken: 'a' * 43,
      agentJarPath: '/definitely/missing/open-dex-agent.jar',
    );

    await expectLater(
      component.start(device),
      throwsA(
        isA<BackendFailure>().having(
          (failure) => failure.error.code,
          'error code',
          OpenDexErrorCode.deploymentFailed,
        ),
      ),
    );
  });

  test(
    'companion component reports a typed missing-artifact failure',
    () async {
      final component = CompanionBootComponent(
        adb: AdbClient(executor: _UnusedExecutor()),
        sessionToken: 'b' * 43,
        companionApkPath: '/definitely/missing/open-dex-companion.apk',
      );

      await expectLater(
        component.start(device),
        throwsA(
          isA<BackendFailure>().having(
            (failure) => failure.error.code,
            'error code',
            OpenDexErrorCode.deploymentFailed,
          ),
        ),
      );
    },
  );

  test('application catalog rejects malformed rows and sorts labels', () {
    final applications = ApplicationCatalogBootComponent.parseApplications([
      {'packageName': 'com.example.zed', 'label': 'Zed'},
      {'packageName': 'com.example.alpha', 'label': 'Alpha'},
      {'packageName': 'not a package', 'label': 'Unsafe'},
      {'label': 'Missing package'},
    ]);

    expect(applications.map((application) => application.packageName), [
      'com.example.alpha',
      'com.example.zed',
    ]);
  });
}

class _UnusedExecutor implements ProcessExecutor {
  @override
  Future<ProcessOutput> run(
    String executable,
    List<String> arguments, {
    Duration timeout = const Duration(seconds: 15),
    String? input,
  }) => throw StateError('ADB must not run when the artifact is missing.');
}
