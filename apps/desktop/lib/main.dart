import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import 'bootstrap/facade_factory.dart';
import 'ui/boot/boot_screen.dart';
import 'ui/theme/dex_theme.dart';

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
