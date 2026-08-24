import 'package:open_dex_api/open_dex_api.dart';

class BackendFailure implements Exception {
  const BackendFailure(this.error);

  final OpenDexError error;
}

abstract interface class DeviceGateway {
  Future<void> start();

  Future<List<DeviceSummary>> discoverDevices();

  Future<DeviceSummary> prepareDevice(DeviceSummary device);

  Future<void> disconnectDevice(DeviceSummary device);
}

abstract interface class BootComponent {
  String get stageId;

  Future<void> start(DeviceSummary device);

  Future<void> stop(DeviceSummary device);
}

abstract interface class ApplicationCatalogProvider {
  List<AndroidApplication> get applications;
}
