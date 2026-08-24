import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import 'bootstrap/desktop_clipboard_coordinator.dart';
import 'bootstrap/facade_factory.dart';
import 'bootstrap/host_shutdown.dart';
import 'bootstrap/reporting_facade.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/dex_theme.dart';

void main() {
  final facade = createFacade();
  installHostShutdownHandler(facade.dispose);
  runApp(OpenDexApplication(facade: facade));
}

class OpenDexApplication extends StatefulWidget {
  const OpenDexApplication({required this.facade, super.key});

  final OpenDexFacade facade;

  @override
  State<OpenDexApplication> createState() => _OpenDexApplicationState();
}

class _OpenDexApplicationState extends State<OpenDexApplication> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final OpenDexFacade _facade = ReportingOpenDexFacade(
    delegate: widget.facade,
    onError: _showError,
  );
  late final _clipboardCoordinator = DesktopClipboardCoordinator(
    facade: _facade,
  );

  @override
  void initState() {
    super.initState();
    _clipboardCoordinator.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_facade.discoverDevices());
    });
  }

  void _showError(OpenDexError error) {
    _messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error.message)));
  }

  @override
  void dispose() {
    unawaited(_disposeServices());
    super.dispose();
  }

  Future<void> _disposeServices() async {
    await _clipboardCoordinator.dispose();
    await _facade.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Open Android DEX',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messengerKey,
      theme: DexTheme.light(),
      darkTheme: DexTheme.dark(),
      themeMode: ThemeMode.system,
      home: StreamBuilder<OpenDexSnapshot>(
        stream: _facade.states,
        initialData: _facade.snapshot,
        builder: (context, state) {
          final snapshot = state.data ?? _facade.snapshot;
          return Scaffold(
            body: AppShell(snapshot: snapshot, facade: _facade),
          );
        },
      ),
    );
  }
}
