import 'dart:async';

import 'package:open_dex_api/open_dex_api.dart';

import 'backend_ports.dart';

class OpenDexController implements OpenDexFacade {
  OpenDexController({
    required DeviceGateway deviceGateway,
    List<BootComponent> components = const [],
    WindowGateway? windowGateway,
    DeviceCommandGateway? deviceCommandGateway,
  }) : _deviceGateway = deviceGateway,
       _components = List.unmodifiable(components),
       _windowGateway = windowGateway,
       _deviceCommandGateway = deviceCommandGateway {
    _windowExits = windowGateway?.exits.listen(_handleWindowExit);
  }

  final DeviceGateway _deviceGateway;
  final List<BootComponent> _components;
  final WindowGateway? _windowGateway;
  final DeviceCommandGateway? _deviceCommandGateway;
  StreamSubscription<WindowBackendExit>? _windowExits;
  final List<StreamSubscription<BackendStateUpdate>> _backendSubscriptions = [];
  final StreamController<OpenDexSnapshot> _states =
      StreamController<OpenDexSnapshot>.broadcast(sync: true);
  OpenDexSnapshot _snapshot = const OpenDexSnapshot();
  bool _disposed = false;

  @override
  OpenDexSnapshot get snapshot => _snapshot;

  @override
  Stream<OpenDexSnapshot> get states => _states.stream;

  void _emit(OpenDexSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_states.isClosed) {
      _states.add(snapshot);
    }
  }

  @override
  Future<CommandResult<List<DeviceSummary>>> discoverDevices() async {
    _emit(_snapshot.copyWith(deviceStatus: LoadStatus.loading));
    try {
      await _deviceGateway.start();
      final devices = await _deviceGateway.discoverDevices();
      _emit(
        _snapshot.copyWith(
          deviceStatus: devices.isEmpty ? LoadStatus.empty : LoadStatus.ready,
          devices: devices,
          selectedDevice:
              devices.length == 1 &&
                  devices.single.status == DeviceStatus.authorized
              ? devices.single
              : null,
        ),
      );
      return CommandSuccess(devices);
    } on BackendFailure catch (failure) {
      _emit(_snapshot.copyWith(deviceStatus: LoadStatus.error));
      return CommandFailure(failure.error);
    } on Object catch (error) {
      _emit(_snapshot.copyWith(deviceStatus: LoadStatus.error));
      return CommandFailure(_unexpected(error));
    }
  }

  @override
  Future<VoidResult> selectDevice(String deviceId) async {
    final matches = _snapshot.devices.where((device) => device.id == deviceId);
    if (matches.isEmpty) {
      return const CommandFailure(
        OpenDexError(
          code: OpenDexErrorCode.deviceOffline,
          message: 'That Android device is no longer available.',
          retryable: true,
        ),
      );
    }
    final device = matches.single;
    if (device.status != DeviceStatus.authorized) {
      return const CommandFailure(
        OpenDexError(
          code: OpenDexErrorCode.deviceUnauthorized,
          message: 'Authorize USB debugging on the Android device.',
          retryable: true,
        ),
      );
    }
    _emit(_snapshot.copyWith(selectedDevice: device));
    return const CommandSuccess(null);
  }

  @override
  Future<VoidResult> connectSelectedDevice() async {
    final selected = _snapshot.selectedDevice;
    if (selected == null) {
      return const CommandFailure(
        OpenDexError(
          code: OpenDexErrorCode.connectionFailed,
          message: 'Select an authorized Android device first.',
        ),
      );
    }

    final stages = [...defaultBootStages];
    final startedComponents = <BootComponent>[];
    await _clearBackendSubscriptions();
    try {
      _updateBoot(
        stages,
        'adb',
        StageStatus.active,
        BootPhase.startingAdb,
        .08,
        'Starting ADB…',
      );
      await _deviceGateway.start();
      _setStage(stages, 'adb', StageStatus.complete);

      _updateBoot(
        stages,
        'device',
        StageStatus.active,
        BootPhase.connectingDevice,
        .2,
        'Preparing ${selected.name}…',
      );
      final prepared = await _deviceGateway.prepareDevice(selected);
      _emit(_snapshot.copyWith(selectedDevice: prepared));
      _setStage(stages, 'device', StageStatus.complete);

      var progress = .2;
      for (final component in _components) {
        progress += .7 / _components.length;
        _updateBoot(
          stages,
          component.stageId,
          StageStatus.active,
          _phaseFor(component.stageId),
          progress.clamp(0, .9),
          'Starting ${_stageLabel(stages, component.stageId)}…',
        );
        if (component.stageId == 'applications') {
          _emit(_snapshot.copyWith(applicationStatus: LoadStatus.loading));
        }
        await component.start(prepared);
        startedComponents.add(component);
        if (component is ApplicationCatalogProvider) {
          final applications =
              (component as ApplicationCatalogProvider).applications;
          _emit(
            _snapshot.copyWith(
              applicationStatus: applications.isEmpty
                  ? LoadStatus.empty
                  : LoadStatus.ready,
              applications: applications,
            ),
          );
        }
        if (component is BackendStateProvider) {
          final provider = component as BackendStateProvider;
          _applyBackendUpdate(provider.currentUpdate);
          _backendSubscriptions.add(
            provider.updates.listen(
              _applyBackendUpdate,
              onError: (_) {
                // Component health/recovery will own transport errors.
              },
            ),
          );
        }
        _setStage(stages, component.stageId, StageStatus.complete);
      }

      final incomplete = stages.where(
        (stage) => stage.status != StageStatus.complete,
      );
      if (incomplete.isNotEmpty) {
        throw BackendFailure(
          OpenDexError(
            code: OpenDexErrorCode.internal,
            message: 'The desktop backend is missing a boot component.',
            technicalDetails:
                'Incomplete stages: ${incomplete.map((stage) => stage.id).join(', ')}',
          ),
        );
      }

      _emit(
        _snapshot.copyWith(
          boot: BootState(
            phase: BootPhase.ready,
            progress: 1,
            message: 'Connected',
            stages: stages,
          ),
        ),
      );
      return const CommandSuccess(null);
    } on BackendFailure catch (failure) {
      await _clearBackendSubscriptions();
      await _rollback(startedComponents, _snapshot.selectedDevice ?? selected);
      _failActiveStage(stages);
      _emit(
        _snapshot.copyWith(
          boot: BootState(
            phase: BootPhase.failed,
            progress: _snapshot.boot.progress,
            message: failure.error.message,
            stages: stages,
            error: failure.error,
          ),
        ),
      );
      return CommandFailure(failure.error);
    } on Object catch (error) {
      await _clearBackendSubscriptions();
      await _rollback(startedComponents, _snapshot.selectedDevice ?? selected);
      final failure = _unexpected(error);
      _failActiveStage(stages);
      _emit(
        _snapshot.copyWith(
          boot: BootState(
            phase: BootPhase.failed,
            progress: _snapshot.boot.progress,
            message: failure.message,
            stages: stages,
            error: failure,
          ),
        ),
      );
      return CommandFailure(failure);
    }
  }

  @override
  Future<VoidResult> retryBoot() => connectSelectedDevice();

  @override
  Future<VoidResult> disconnect() async {
    await _clearBackendSubscriptions();
    final device = _snapshot.selectedDevice;
    if (device != null) {
      final gateway = _windowGateway;
      if (gateway != null) {
        for (final window in [..._snapshot.windows]) {
          try {
            await gateway.close(window.id);
          } on Object {
            // Continue transport cleanup even if a native window already exited.
          }
        }
      }
      for (final component in _components.reversed) {
        try {
          await component.stop(device);
        } on Object {
          // Best-effort cleanup continues so one component cannot strand others.
        }
      }
      try {
        await _deviceGateway.disconnectDevice(device);
      } on Object {
        // A disconnected cable is already the intended end state.
      }
    }
    _emit(
      _snapshot.copyWith(
        boot: const BootState(),
        selectedDevice: null,
        applicationStatus: LoadStatus.idle,
        applications: const [],
        windows: const [],
        recovery: const RecoveryState(),
      ),
    );
    return const CommandSuccess(null);
  }

  @override
  Future<CommandResult<String>> launchApplication(String packageName) async {
    final gateway = _windowGateway;
    final device = _snapshot.selectedDevice;
    if (gateway == null || device == null || !_snapshot.boot.isReady) {
      return _unsupported('application-streaming');
    }
    final matches = _snapshot.applications.where(
      (application) => application.packageName == packageName,
    );
    if (matches.isEmpty) {
      return const CommandFailure(
        OpenDexError(
          code: OpenDexErrorCode.capabilityUnavailable,
          message: 'The selected application is unavailable.',
        ),
      );
    }
    final application = matches.single;
    try {
      final launched = await gateway.launch(device, application);
      final windows = [
        for (final window in _snapshot.windows)
          _copyWindow(window, isFocused: false),
        WindowSessionState(
          id: launched.id,
          application: application,
          status: WindowSessionStatus.streaming,
          displayId: launched.displayId,
          isFocused: true,
        ),
      ];
      _emit(_snapshot.copyWith(windows: windows));
      return CommandSuccess(launched.id);
    } on BackendFailure catch (failure) {
      return CommandFailure(failure.error);
    } on Object catch (error) {
      return CommandFailure(_unexpected(error));
    }
  }

  @override
  Future<VoidResult> closeWindow(String sessionId) async {
    final gateway = _windowGateway;
    if (gateway == null ||
        !_snapshot.windows.any((window) => window.id == sessionId)) {
      return _unsupported('application-streaming');
    }
    try {
      await gateway.close(sessionId);
      _emit(
        _snapshot.copyWith(
          windows: _snapshot.windows
              .where((window) => window.id != sessionId)
              .toList(),
        ),
      );
      return const CommandSuccess(null);
    } on BackendFailure catch (failure) {
      return CommandFailure(failure.error);
    } on Object catch (error) {
      return CommandFailure(_unexpected(error));
    }
  }

  @override
  Future<VoidResult> focusWindow(String sessionId) =>
      Future.value(_unsupported('application-streaming'));

  @override
  Future<VoidResult> setClipboardText(String text) =>
      Future.value(_unsupported('clipboard'));

  @override
  Future<VoidResult> setClipboardSync(bool enabled) =>
      Future.value(_unsupported('clipboard'));

  @override
  Future<VoidResult> setVolume(String stream, int value) async {
    final gateway = _deviceCommandGateway;
    if (gateway == null) return _unsupported('volume');
    try {
      await gateway.setVolume(stream, value);
      return const CommandSuccess(null);
    } on BackendFailure catch (failure) {
      return CommandFailure(failure.error);
    } on Object catch (error) {
      return CommandFailure(_unexpected(error));
    }
  }

  @override
  Future<VoidResult> sendMediaAction(MediaAction action) async {
    final gateway = _deviceCommandGateway;
    if (gateway == null) return _unsupported('media');
    try {
      await gateway.sendMediaAction(action);
      return const CommandSuccess(null);
    } on BackendFailure catch (failure) {
      return CommandFailure(failure.error);
    } on Object catch (error) {
      return CommandFailure(_unexpected(error));
    }
  }

  @override
  Future<VoidResult> setDeviceControl(
    DeviceControl control,
    bool enabled,
  ) async {
    final gateway = _deviceCommandGateway;
    if (gateway == null) return _unsupported('device-controls');
    try {
      await gateway.setDeviceControl(control, enabled);
      return const CommandSuccess(null);
    } on BackendFailure catch (failure) {
      return CommandFailure(failure.error);
    } on Object catch (error) {
      return CommandFailure(_unexpected(error));
    }
  }

  @override
  Future<VoidResult> reconnect() => connectSelectedDevice();

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await disconnect();
    await _windowExits?.cancel();
    await _windowGateway?.dispose();
    await _states.close();
  }

  void _handleWindowExit(WindowBackendExit exit) {
    final index = _snapshot.windows.indexWhere(
      (window) => window.id == exit.sessionId,
    );
    if (index < 0) return;
    if (exit.exitCode == 0) {
      _emit(
        _snapshot.copyWith(
          windows: _snapshot.windows
              .where((window) => window.id != exit.sessionId)
              .toList(),
        ),
      );
      return;
    }
    final windows = [..._snapshot.windows];
    final old = windows[index];
    windows[index] = _copyWindow(
      old,
      status: WindowSessionStatus.failed,
      error: OpenDexError(
        code: OpenDexErrorCode.connectionFailed,
        message: '${old.application.label} stopped unexpectedly.',
        retryable: true,
        technicalDetails: 'scrcpy exit code ${exit.exitCode}',
      ),
    );
    _emit(_snapshot.copyWith(windows: windows));
  }

  void _applyBackendUpdate(BackendStateUpdate update) {
    _emit(
      _snapshot.copyWith(
        telemetry: update.telemetry,
        permissions: update.permissions,
        notificationStatus: update.notificationStatus,
        notifications: update.notifications,
      ),
    );
  }

  Future<void> _clearBackendSubscriptions() async {
    for (final subscription in _backendSubscriptions) {
      await subscription.cancel();
    }
    _backendSubscriptions.clear();
  }

  static WindowSessionState _copyWindow(
    WindowSessionState source, {
    WindowSessionStatus? status,
    bool? isFocused,
    OpenDexError? error,
  }) => WindowSessionState(
    id: source.id,
    application: source.application,
    status: status ?? source.status,
    displayId: source.displayId,
    isFocused: isFocused ?? source.isFocused,
    error: error ?? source.error,
  );

  void _updateBoot(
    List<BootStage> stages,
    String stageId,
    StageStatus stageStatus,
    BootPhase phase,
    double progress,
    String message,
  ) {
    _setStage(stages, stageId, stageStatus);
    _emit(
      _snapshot.copyWith(
        boot: BootState(
          phase: phase,
          progress: progress,
          message: message,
          stages: List.unmodifiable(stages),
        ),
      ),
    );
  }

  static void _setStage(List<BootStage> stages, String id, StageStatus status) {
    final index = stages.indexWhere((stage) => stage.id == id);
    if (index < 0) return;
    final old = stages[index];
    stages[index] = BootStage(
      id: old.id,
      label: old.label,
      status: status,
      detail: old.detail,
    );
  }

  static void _failActiveStage(List<BootStage> stages) {
    final index = stages.indexWhere(
      (stage) => stage.status == StageStatus.active,
    );
    if (index >= 0) {
      _setStage(stages, stages[index].id, StageStatus.failed);
    }
  }

  static Future<void> _rollback(
    List<BootComponent> components,
    DeviceSummary device,
  ) async {
    for (final component in components.reversed) {
      try {
        await component.stop(device);
      } on Object {
        // Preserve the original boot failure while completing best-effort cleanup.
      }
    }
  }

  static String _stageLabel(List<BootStage> stages, String id) => stages
      .firstWhere(
        (stage) => stage.id == id,
        orElse: () => BootStage(id: id, label: id),
      )
      .label;

  static BootPhase _phaseFor(String stageId) => switch (stageId) {
    'agent' => BootPhase.deployingAgent,
    'companion' => BootPhase.installingCompanion,
    'applications' => BootPhase.loadingApplications,
    _ => BootPhase.awaitingHandshakes,
  };

  static CommandFailure<T> _unsupported<T>(String capability) => CommandFailure(
    OpenDexError(
      code: OpenDexErrorCode.capabilityUnavailable,
      message: 'This capability is not ready yet.',
      capability: capability,
    ),
  );

  static OpenDexError _unexpected(Object error) => OpenDexError(
    code: OpenDexErrorCode.internal,
    message: 'Open Android DEX could not complete the operation.',
    retryable: true,
    technicalDetails: error.toString(),
  );
}
