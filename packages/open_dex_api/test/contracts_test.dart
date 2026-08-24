import 'package:open_dex_api/open_dex_api.dart';
import 'package:test/test.dart';

void main() {
  test('initial snapshot is safe for immediate UI rendering', () {
    const snapshot = OpenDexSnapshot();

    expect(snapshot.boot.phase, BootPhase.idle);
    expect(snapshot.boot.stages.map((stage) => stage.id), [
      'adb',
      'device',
      'agent',
      'companion',
      'applications',
    ]);
    expect(snapshot.devices, isEmpty);
    expect(snapshot.windows, isEmpty);
    expect(snapshot.recovery.phase, RecoveryPhase.idle);
  });

  test('command failures expose user-safe recovery metadata', () {
    const result = CommandFailure<void>(
      OpenDexError(
        code: OpenDexErrorCode.deviceOffline,
        message: 'The Android device is offline.',
        retryable: true,
      ),
    );

    expect(result.isSuccess, isFalse);
    expect(result.error.retryable, isTrue);
  });
}
