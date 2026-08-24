import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';
import 'package:open_dex_core/open_dex_core.dart';

void main() {
  runApp(BackendBootstrapPlaceholder(facade: MockOpenDexFacade()));
}

/// Temporary backend-branch root. The integration branch replaces this widget
/// with Claude's UI while preserving the injected [OpenDexFacade] boundary.
class BackendBootstrapPlaceholder extends StatelessWidget {
  const BackendBootstrapPlaceholder({required this.facade, super.key});

  final OpenDexFacade facade;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Open Android DEX',
      home: Scaffold(
        body: Center(
          child: StreamBuilder<OpenDexSnapshot>(
            stream: facade.states,
            initialData: facade.snapshot,
            builder: (context, state) => Text(
              'Backend ready: ${state.data?.boot.message ?? 'Starting'}',
            ),
          ),
        ),
      ),
    );
  }
}
