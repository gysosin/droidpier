import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import '../widgets/link_rail.dart';

/// Boot screen. The Link Rail is the screen — stages are stations on it, not
/// rows in a list, because the handshake genuinely is a sequence.
///
/// Covers the states the contract can produce: idle, connecting, failed, ready.
/// No state is a dead end; each offers the next move.
class BootScreen extends StatelessWidget {
  const BootScreen({
    required this.boot,
    required this.onConnect,
    required this.onRetry,
    super.key,
  });

  final BootState boot;
  final VoidCallback onConnect;
  final VoidCallback onRetry;

  bool get _isFailed => boot.phase == BootPhase.failed;
  bool get _isIdle => boot.phase == BootPhase.idle;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(DexSpace.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Open Android DEX', style: t.headlineMedium),
                const SizedBox(height: DexSpace.sm),
                Text(
                  boot.message,
                  style: t.bodyLarge?.copyWith(
                    color: _isFailed ? c.fault : c.muted,
                  ),
                ),
                const SizedBox(height: DexSpace.xxl),
                LinkRail(stages: boot.stages),
                if (boot.error != null) ...<Widget>[
                  _ErrorNote(error: boot.error!, colors: c),
                  const SizedBox(height: DexSpace.lg),
                ],
                // Every screen offers a next step. Never a dead end.
                if (_isIdle)
                  FilledButton(
                    onPressed: onConnect,
                    child: const Text('Connect phone'),
                  )
                else if (_isFailed)
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Errors state what happened and what to do. They do not apologise.
class _ErrorNote extends StatelessWidget {
  const _ErrorNote({required this.error, required this.colors});

  final OpenDexError error;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(DexSpace.md),
      decoration: BoxDecoration(
        color: colors.raised,
        border: Border.all(color: colors.fault, width: DexStroke.hairline),
        borderRadius: BorderRadius.circular(DexRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            error.message,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: DexSpace.xs),
          // The code is a machine value the user may need to quote in a report.
          Text(error.code.name, style: DexTheme.data(colors, size: 11)),
        ],
      ),
    );
  }
}
