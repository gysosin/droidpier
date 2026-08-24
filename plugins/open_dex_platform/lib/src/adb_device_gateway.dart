import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';

import 'adb_client.dart';

class AdbDeviceGateway implements DeviceGateway {
  AdbDeviceGateway(this._adb);

  final AdbClient _adb;

  @override
  Future<void> start() => _translate(_adb.startServer);

  @override
  Future<List<DeviceSummary>> discoverDevices() => _translate(_adb.listDevices);

  @override
  Future<DeviceSummary> prepareDevice(DeviceSummary device) async {
    try {
      final androidVersion = await _adb.shell(device.id, const [
        'getprop',
        'ro.build.version.release',
      ]);
      return DeviceSummary(
        id: device.id,
        name: device.name,
        connectionKind: device.connectionKind,
        status: device.status,
        androidVersion: androidVersion.isEmpty ? null : androidVersion,
        model: device.model,
      );
    } on AdbException catch (error) {
      throw BackendFailure(_mapError(error));
    }
  }

  @override
  Future<void> disconnectDevice(DeviceSummary device) async {
    for (final port in const [3698, 3699]) {
      try {
        await _adb.removeReverse(device.id, port);
      } on AdbException {
        // Reverse mappings may already be absent after a cable disconnect.
      }
    }
  }

  static Future<T> _translate<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on AdbException catch (error) {
      throw BackendFailure(_mapError(error));
    }
  }

  static OpenDexError _mapError(AdbException error) {
    final lower = error.message.toLowerCase();
    if (lower.contains('unauthorized')) {
      return OpenDexError(
        code: OpenDexErrorCode.deviceUnauthorized,
        message: 'Authorize USB debugging on the Android device.',
        retryable: true,
        technicalDetails: error.toString(),
      );
    }
    if (lower.contains('offline') || lower.contains('no devices')) {
      return OpenDexError(
        code: OpenDexErrorCode.deviceOffline,
        message: 'The Android device is offline.',
        retryable: true,
        technicalDetails: error.toString(),
      );
    }
    return OpenDexError(
      code: error.timedOut
          ? OpenDexErrorCode.timeout
          : OpenDexErrorCode.adbUnavailable,
      message: error.timedOut
          ? 'ADB did not respond in time.'
          : 'Open Android DEX could not communicate with ADB.',
      retryable: true,
      technicalDetails: error.toString(),
    );
  }
}
