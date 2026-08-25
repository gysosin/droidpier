import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_glass.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import '../theme/glass.dart';
import '../util/app_display_name.dart';

/// What each streaming window is actually doing, on demand.
///
/// The operator has twice reported a fault that turned out to be the product
/// working — a still screen reading as low fps, and a frame counter labelled as
/// though it were a speed. The fix for the labels was to say less in the
/// chrome. This is where the numbers went instead: out of the way, but reachable
/// without asking anyone, so "is it actually streaming?" is a keypress rather
/// than a support conversation.
///
/// Deliberately not a debug dump. Every row is something a person could act on:
/// what the phone is sending, at what size, and what went wrong last.
class StreamDiagnostics extends StatelessWidget {
  const StreamDiagnostics({
    required this.snapshot,
    required this.recentExits,
    required this.onClose,
    super.key,
  });

  final OpenDexSnapshot snapshot;

  /// Most recent first. Kept by the shell because a closed window is gone from
  /// the snapshot, and "what happened to the one that vanished" is exactly the
  /// question this is for.
  final List<String> recentExits;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final DexGlass glass = DexGlass.of(context);
    final TextTheme t = Theme.of(context).textTheme;
    final List<WindowSessionState> windows = snapshot.windows
        .where((WindowSessionState w) => w.status != WindowSessionStatus.closed)
        .toList();

    return Semantics(
      container: true,
      label: 'Stream diagnostics',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.35),
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: DexSpace.xxl),
              child: GestureDetector(
                onTap: () {},
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: GlassPanel(
                    radius: DexRadius.dialog,
                    fill: glass.substrate,
                    // Opened while apps stream, so it must not blur video.
                    blurred: false,
                    padding: const EdgeInsets.all(DexSpace.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text('Streams', style: t.titleLarge),
                            ),
                            Text(
                              'Ctrl+Shift+D to close',
                              style: DexTheme.data(c, size: 10),
                            ),
                          ],
                        ),
                        const SizedBox(height: DexSpace.md),
                        if (windows.isEmpty)
                          Text(
                            'No app windows are open.',
                            style: t.bodyMedium?.copyWith(color: c.muted),
                          )
                        else
                          for (final WindowSessionState w in windows)
                            _Row(window: w, colors: c, glass: glass),
                        if (recentExits.isNotEmpty) ...<Widget>[
                          const SizedBox(height: DexSpace.lg),
                          Text(
                            'Recently closed',
                            style: t.labelLarge?.copyWith(color: c.muted),
                          ),
                          const SizedBox(height: DexSpace.sm),
                          for (final String line in recentExits.take(5))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                line,
                                style: DexTheme.data(c, size: 11),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.window, required this.colors, required this.glass});

  final WindowSessionState window;
  final DexColors colors;
  final DexGlass glass;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final String name =
        isPlaceholderLabel(
          window.application.label,
          window.application.packageName,
        )
        ? displayNameFor(window.application.packageName)
        : window.application.label;
    final WindowPixelSize? size = window.surfaceSize;
    final double? fps = window.framesPerSecond;

    return Padding(
      padding: const EdgeInsets.only(bottom: DexSpace.sm),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(DexSpace.md),
        decoration: BoxDecoration(
          color: glass.fillSubtle,
          borderRadius: BorderRadius.circular(DexRadius.card),
          border: Border.all(color: glass.stroke, width: DexStroke.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelLarge?.copyWith(color: colors.text),
                  ),
                ),
                Text(
                  _statusWord(window.status),
                  style: DexTheme.data(
                    colors,
                    size: 11,
                    color: window.status == WindowSessionStatus.failed
                        ? colors.fault
                        : colors.trace,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              <String>[
                if (size != null) '${size.width}x${size.height}',
                // Produced, not presented — the rate frames leave the
                // decoder, which is not the rate they reach the screen. The
                // 25 Aug bench measured 72 produced against 15 on screen, so
                // calling this "screen updates" stated the one number an
                // operator would most reasonably act on, wrongly, by a factor
                // of five. It reads above 60 now that the gateway no longer
                // discards out-of-range values: an impossible rate is a
                // finding to show, not a value to filter away.
                if (fps != null) '${fps.round()}/s produced',
                if (window.displayId != null) 'display ${window.displayId}',
              ].join('  ·  '),
              style: DexTheme.data(colors, size: 11),
            ),
            if (window.error != null) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                window.error!.message,
                style: t.bodySmall?.copyWith(color: colors.fault),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _statusWord(WindowSessionStatus status) => switch (status) {
    WindowSessionStatus.streaming => 'live',
    WindowSessionStatus.starting => 'opening',
    WindowSessionStatus.reconnecting => 'reconnecting',
    WindowSessionStatus.suspended => 'paused',
    WindowSessionStatus.failed => 'stopped',
    WindowSessionStatus.closed => 'closed',
  };
}
