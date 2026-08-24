import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';
import 'package:open_dex_platform/open_dex_platform.dart';

import 'ui/boot/boot_screen.dart';
import 'ui/theme/dex_theme.dart';

void main() {
  runApp(OpenDexApplication(facade: createFacade()));
}

OpenDexFacade createFacade() {
  const scenarioName = String.fromEnvironment('OPEN_DEX_SCENARIO');
  if (scenarioName.isNotEmpty) {
    final scenario = MockScenario.values.firstWhere(
      (candidate) => candidate.name == scenarioName,
      orElse: () => MockScenario.disconnected,
    );
    return MockOpenDexFacade(scenario: scenario);
  }
  return OpenDexController(
    deviceGateway: AdbDeviceGateway(AdbClient()),
  );
}

class OpenDexApplication extends StatefulWidget {
  const OpenDexApplication({required this.facade, super.key});

  final OpenDexFacade facade;

  @override
  State<OpenDexApplication> createState() => _OpenDexApplicationState();
}

class _OpenDexApplicationState extends State<OpenDexApplication> {
  Future<void> _connect() async {
    final discovery = await widget.facade.discoverDevices();
    if (!mounted || !discovery.isSuccess) return;
    await widget.facade.connectSelectedDevice();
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
          return BootScreen(
            boot: snapshot.boot,
            onConnect: _connect,
            onRetry: widget.facade.retryBoot,
          );
        },
      ),
    );
  }
}
