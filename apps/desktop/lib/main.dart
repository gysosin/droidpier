import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import 'bootstrap/facade_factory.dart';
import 'ui/apps/app_drawer.dart';
import 'ui/boot/boot_screen.dart';
import 'ui/devices/device_selection_dialog.dart';
import 'ui/panel/side_panel.dart';
import 'ui/theme/dex_theme.dart';
import 'ui/workspace/taskbar.dart';

void main() {
  runApp(OpenDexApplication(facade: createFacade()));
}

class OpenDexApplication extends StatefulWidget {
  const OpenDexApplication({required this.facade, super.key});

  final OpenDexFacade facade;

  @override
  State<OpenDexApplication> createState() => _OpenDexApplicationState();
}

class _OpenDexApplicationState extends State<OpenDexApplication> {
  bool _showDeviceSelection = false;

  Future<void> _connect() async {
    final discovery = await widget.facade.discoverDevices();
    if (!mounted) return;
    if (discovery case CommandFailure<List<DeviceSummary>>(:final error)) {
      _showError(error);
      return;
    }
    if (widget.facade.snapshot.selectedDevice == null) {
      setState(() => _showDeviceSelection = true);
      return;
    }
    await _connectSelected();
  }

  Future<void> _connectSelected() async {
    setState(() => _showDeviceSelection = false);
    final result = await widget.facade.connectSelectedDevice();
    if (!mounted) return;
    if (result case CommandFailure<void>(:final error)) {
      _showError(error);
    }
  }

  Future<void> _selectDevice(String deviceId) async {
    final result = await widget.facade.selectDevice(deviceId);
    if (!mounted) return;
    if (result case CommandFailure<void>(:final error)) {
      _showError(error);
    }
  }

  Future<void> _launch(String packageName) async {
    final result = await widget.facade.launchApplication(packageName);
    if (!mounted) return;
    if (result case CommandFailure<String>(:final error)) {
      _showError(error);
    }
  }

  Future<void> _closeWindow(String sessionId) async {
    final result = await widget.facade.closeWindow(sessionId);
    if (!mounted) return;
    if (result case CommandFailure<void>(:final error)) {
      _showError(error);
    }
  }

  Future<void> _focusWindow(String sessionId) async {
    final result = await widget.facade.focusWindow(sessionId);
    if (!mounted) return;
    if (result case CommandFailure<void>(:final error)) {
      _showError(error);
    }
  }

  Future<void> _sendMediaAction(MediaAction action) =>
      _runVoidCommand(() => widget.facade.sendMediaAction(action));

  Future<void> _setDeviceControl(DeviceControl control, bool enabled) =>
      _runVoidCommand(() => widget.facade.setDeviceControl(control, enabled));

  Future<void> _setClipboardSync(bool enabled) =>
      _runVoidCommand(() => widget.facade.setClipboardSync(enabled));

  Future<void> _runVoidCommand(Future<VoidResult> Function() command) async {
    final result = await command();
    if (!mounted) return;
    if (result case CommandFailure<void>(:final error)) {
      _showError(error);
    }
  }

  void _showError(OpenDexError error) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error.message)));
  }

  Widget _screen(OpenDexSnapshot snapshot) {
    if (_showDeviceSelection) {
      return Scaffold(
        body: Center(
          child: DeviceSelectionDialog(
            status: snapshot.deviceStatus,
            devices: snapshot.devices,
            selectedId: snapshot.selectedDevice?.id,
            onSelect: _selectDevice,
            onRefresh: _connect,
            onConnect: _connectSelected,
          ),
        ),
      );
    }
    if (snapshot.boot.isReady) {
      return Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: AppDrawer(
                    status: snapshot.applicationStatus,
                    applications: snapshot.applications,
                    onLaunch: _launch,
                    onRefresh: widget.facade.retryBoot,
                  ),
                ),
                Taskbar(
                  windows: snapshot.windows,
                  onFocus: _focusWindow,
                  onClose: _closeWindow,
                  onOpenDrawer: () {},
                ),
              ],
            ),
          ),
          SidePanel(
            snapshot: snapshot,
            now: DateTime.now(),
            onMediaAction: _sendMediaAction,
            onToggleControl: _setDeviceControl,
            onToggleClipboardSync: _setClipboardSync,
          ),
        ],
      );
    }
    return BootScreen(
      boot: snapshot.boot,
      onConnect: _connect,
      onRetry: widget.facade.retryBoot,
    );
  }

  @override
  void dispose() {
    widget.facade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Open Android DEX',
      debugShowCheckedModeBanner: false,
      theme: DexTheme.light(),
      darkTheme: DexTheme.dark(),
      themeMode: ThemeMode.system,
      home: StreamBuilder<OpenDexSnapshot>(
        stream: widget.facade.states,
        initialData: widget.facade.snapshot,
        builder: (context, state) {
          final snapshot = state.data ?? widget.facade.snapshot;
          return _screen(snapshot);
        },
      ),
    );
  }
}
