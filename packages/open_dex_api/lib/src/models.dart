import 'result.dart';

const _unset = Object();

enum LoadStatus { idle, loading, ready, empty, unavailable, error }

enum BootPhase {
  idle,
  startingAdb,
  discoveringDevice,
  connectingDevice,
  startingServers,
  deployingAgent,
  installingCompanion,
  awaitingHandshakes,
  loadingApplications,
  ready,
  failed,
}

enum StageStatus { pending, active, complete, failed }

class BootStage {
  const BootStage({
    required this.id,
    required this.label,
    this.status = StageStatus.pending,
    this.detail,
  });

  final String id;
  final String label;
  final StageStatus status;
  final String? detail;
}

const defaultBootStages = [
  BootStage(id: 'adb', label: 'ADB'),
  BootStage(id: 'device', label: 'Device'),
  BootStage(id: 'agent', label: 'Agent :3698'),
  BootStage(id: 'companion', label: 'Companion :3699'),
  BootStage(id: 'applications', label: 'Applications'),
];

class BootState {
  const BootState({
    this.phase = BootPhase.idle,
    this.progress = 0,
    this.message = 'Ready to connect',
    this.stages = defaultBootStages,
    this.error,
  });

  final BootPhase phase;
  final double progress;
  final String message;
  final List<BootStage> stages;
  final OpenDexError? error;

  bool get isReady => phase == BootPhase.ready;
}

enum DeviceConnectionKind { usb, wifi }

enum DeviceStatus { authorized, unauthorized, offline }

class DeviceSummary {
  const DeviceSummary({
    required this.id,
    required this.name,
    required this.connectionKind,
    required this.status,
    this.androidVersion,
    this.model,
  });

  final String id;
  final String name;
  final DeviceConnectionKind connectionKind;
  final DeviceStatus status;
  final String? androidVersion;
  final String? model;
}

class AndroidApplication {
  const AndroidApplication({
    required this.packageName,
    required this.label,
    this.iconPng,
    this.isSystemApp = false,
  });

  final String packageName;
  final String label;
  final List<int>? iconPng;
  final bool isSystemApp;
}

enum WindowSessionStatus { starting, streaming, suspended, reconnecting, failed, closed }

class WindowSessionState {
  const WindowSessionState({
    required this.id,
    required this.application,
    required this.status,
    this.displayId,
    this.isFocused = false,
    this.error,
  });

  final String id;
  final AndroidApplication application;
  final WindowSessionStatus status;
  final int? displayId;
  final bool isFocused;
  final OpenDexError? error;
}

class DeviceTelemetry {
  const DeviceTelemetry({
    this.batteryPercentage,
    this.charging = false,
    this.wifiEnabled,
    this.bluetoothEnabled,
    this.airplaneMode,
    this.rotationLocked,
    this.torchEnabled,
    this.volume = const {},
    this.linkLatency,
    this.throughput,
    this.framesPerSecond,
  });

  final int? batteryPercentage;
  final bool charging;
  final bool? wifiEnabled;
  final bool? bluetoothEnabled;
  final bool? airplaneMode;
  final bool? rotationLocked;
  final bool? torchEnabled;
  final Map<String, VolumeLevel> volume;
  final TelemetryMeasurement? linkLatency;
  final TelemetryMeasurement? throughput;
  final TelemetryMeasurement? framesPerSecond;
}

enum TelemetryUnit { milliseconds, bytesPerSecond, framesPerSecond }

class TelemetryMeasurement {
  const TelemetryMeasurement({required this.value, required this.unit});

  final double value;
  final TelemetryUnit unit;
}

class VolumeLevel {
  const VolumeLevel({required this.current, required this.maximum});

  final int current;
  final int maximum;
}

enum ClipboardKind { empty, text, image }

class ClipboardState {
  const ClipboardState({
    this.kind = ClipboardKind.empty,
    this.text,
    this.imagePng,
    this.syncEnabled = true,
  });

  final ClipboardKind kind;
  final String? text;
  final List<int>? imagePng;
  final bool syncEnabled;
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.packageName,
    required this.title,
    required this.body,
    required this.timestamp,
  });

  final String id;
  final String packageName;
  final String title;
  final String body;
  final DateTime timestamp;
}

enum PlaybackState { unavailable, stopped, paused, playing }

class MediaState {
  const MediaState({
    this.status = LoadStatus.idle,
    this.playback = PlaybackState.unavailable,
    this.title,
    this.artist,
    this.artwork,
  });

  final LoadStatus status;
  final PlaybackState playback;
  final String? title;
  final String? artist;
  final List<int>? artwork;
}

enum PermissionGrant { granted, denied, requiresSettings, unavailable }

class PermissionState {
  const PermissionState({this.status = LoadStatus.idle, this.grants = const {}});

  final LoadStatus status;
  final Map<String, PermissionGrant> grants;
}

enum RecoveryPhase { idle, detecting, reconnecting, restartingServices, recovered, failed }

class RecoveryState {
  const RecoveryState({
    this.phase = RecoveryPhase.idle,
    this.attempt = 0,
    this.message,
    this.error,
  });

  final RecoveryPhase phase;
  final int attempt;
  final String? message;
  final OpenDexError? error;
}

class OpenDexSnapshot {
  const OpenDexSnapshot({
    this.boot = const BootState(),
    this.deviceStatus = LoadStatus.idle,
    this.devices = const [],
    this.selectedDevice,
    this.applicationStatus = LoadStatus.idle,
    this.applications = const [],
    this.windows = const [],
    this.telemetry = const DeviceTelemetry(),
    this.clipboard = const ClipboardState(),
    this.notificationStatus = LoadStatus.idle,
    this.notifications = const [],
    this.media = const MediaState(),
    this.permissions = const PermissionState(),
    this.recovery = const RecoveryState(),
  });

  final BootState boot;
  final LoadStatus deviceStatus;
  final List<DeviceSummary> devices;
  final DeviceSummary? selectedDevice;
  final LoadStatus applicationStatus;
  final List<AndroidApplication> applications;
  final List<WindowSessionState> windows;
  final DeviceTelemetry telemetry;
  final ClipboardState clipboard;
  final LoadStatus notificationStatus;
  final List<NotificationItem> notifications;
  final MediaState media;
  final PermissionState permissions;
  final RecoveryState recovery;

  OpenDexSnapshot copyWith({
    BootState? boot,
    LoadStatus? deviceStatus,
    List<DeviceSummary>? devices,
    Object? selectedDevice = _unset,
    LoadStatus? applicationStatus,
    List<AndroidApplication>? applications,
    List<WindowSessionState>? windows,
    DeviceTelemetry? telemetry,
    ClipboardState? clipboard,
    LoadStatus? notificationStatus,
    List<NotificationItem>? notifications,
    MediaState? media,
    PermissionState? permissions,
    RecoveryState? recovery,
  }) =>
      OpenDexSnapshot(
        boot: boot ?? this.boot,
        deviceStatus: deviceStatus ?? this.deviceStatus,
        devices: devices ?? this.devices,
        selectedDevice: identical(selectedDevice, _unset)
            ? this.selectedDevice
            : selectedDevice as DeviceSummary?,
        applicationStatus: applicationStatus ?? this.applicationStatus,
        applications: applications ?? this.applications,
        windows: windows ?? this.windows,
        telemetry: telemetry ?? this.telemetry,
        clipboard: clipboard ?? this.clipboard,
        notificationStatus: notificationStatus ?? this.notificationStatus,
        notifications: notifications ?? this.notifications,
        media: media ?? this.media,
        permissions: permissions ?? this.permissions,
        recovery: recovery ?? this.recovery,
      );
}

enum MediaAction { previous, playPause, next }

enum DeviceControl { wifi, bluetooth, airplaneMode, rotationLock, torch }
