import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_tokens.dart';
import 'app_window.dart';
import 'window_model.dart';

/// The composited workspace: Android app windows stacked on the desk.
///
/// Purely presentational. It takes the window list, paints it in z-order, and
/// reports intent — it holds no geometry and decides no state, so there is
/// nothing here to drift out of step with the backend.
class Workspace extends StatelessWidget {
  const Workspace({
    required this.windows,
    required this.intents,
    required this.emptyChild,
    super.key,
  });

  final List<WorkspaceWindow> windows;
  final WorkspaceIntents intents;

  /// Shown when nothing is open — the desk, so an empty workspace is still a
  /// place rather than a void.
  final Widget emptyChild;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = Size(constraints.maxWidth, constraints.maxHeight);

        // Minimised windows live in the dock, not the workspace.
        final List<WorkspaceWindow> visible =
            windows
                .where(
                  (WorkspaceWindow w) =>
                      !w.isMinimised &&
                      w.session.status != WindowSessionStatus.closed,
                )
                .toList()
              ..sort(
                (WorkspaceWindow a, WorkspaceWindow b) =>
                    a.zOrder.compareTo(b.zOrder),
              );

        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            emptyChild,
            for (final WorkspaceWindow w in visible)
              _Positioned(
                key: ValueKey<String>(w.id),
                window: w,
                workspaceSize: size,
                intents: intents,
              ),
          ],
        );
      },
    );
  }
}

class _Positioned extends StatelessWidget {
  const _Positioned({
    required this.window,
    required this.workspaceSize,
    required this.intents,
    super.key,
  });

  final WorkspaceWindow window;
  final Size workspaceSize;
  final WorkspaceIntents intents;

  /// Maximised fills the workspace it is given; the shell has already reserved
  /// the menu bar and dock, so "the workspace" is exactly this box.
  Rect get _rect => window.displayState == WindowDisplayState.maximised
      ? Offset.zero & workspaceSize
      : window.geometry.rect;

  @override
  Widget build(BuildContext context) {
    final Rect r = _rect;
    return AnimatedPositioned(
      duration: DexMotion.enabled(context)
          ? DexDuration.standard
          : Duration.zero,
      curve: DexMotion.arrive,
      left: r.left,
      top: r.top,
      width: r.width,
      height: r.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          // Handles first, window second. Painted after the window they sit on
          // top of the title-bar buttons and swallow clicks on close — the
          // window must win every hit test inside its own frame, leaving the
          // handles only the slop outside it.
          if (window.displayState != WindowDisplayState.maximised)
            ..._resizeHandles(context),
          Positioned.fill(
            child: AppWindow(
              window: window,
              intents: intents,
              workspaceSize: workspaceSize,
            ),
          ),
        ],
      ),
    );
  }

  /// Eight handles with hit slop outside the frame, so a hairline border is
  /// still grabbable without making the border itself thick.
  List<Widget> _resizeHandles(BuildContext context) {
    const double slop = 8;
    Widget handle({
      double? left,
      double? top,
      double? right,
      double? bottom,
      double? width,
      double? height,
      required MouseCursor cursor,
      required void Function(Offset delta) onDrag,
    }) {
      return Positioned(
        left: left,
        top: top,
        right: right,
        bottom: bottom,
        width: width,
        height: height,
        child: MouseRegion(
          cursor: cursor,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onPanUpdate: (DragUpdateDetails d) => onDrag(d.delta),
          ),
        ),
      );
    }

    void resize({double dx = 0, double dy = 0, double dw = 0, double dh = 0}) {
      final WindowGeometry g = window.geometry;
      final double width = (g.width + dw).clamp(
        WindowGeometry.minimum.width,
        double.infinity,
      );
      final double height = (g.height + dh).clamp(
        WindowGeometry.minimum.height,
        double.infinity,
      );
      // Only move the origin by as much as the size actually changed, or a
      // window being dragged past its minimum slides sideways instead of
      // stopping.
      intents.move(
        window.id,
        g.copyWith(
          x:
              g.x +
              (dw == 0 ? dx : dx * ((width - g.width) / (dw == 0 ? 1 : dw))),
          y:
              g.y +
              (dh == 0 ? dy : dy * ((height - g.height) / (dh == 0 ? 1 : dh))),
          width: width,
          height: height,
        ),
      );
    }

    return <Widget>[
      handle(
        left: -slop,
        top: slop,
        bottom: slop,
        width: slop * 2,
        cursor: SystemMouseCursors.resizeLeftRight,
        onDrag: (Offset d) => resize(dx: d.dx, dw: -d.dx),
      ),
      handle(
        right: -slop,
        top: slop,
        bottom: slop,
        width: slop * 2,
        cursor: SystemMouseCursors.resizeLeftRight,
        onDrag: (Offset d) => resize(dw: d.dx),
      ),
      handle(
        top: -slop,
        left: slop,
        right: slop,
        height: slop * 2,
        cursor: SystemMouseCursors.resizeUpDown,
        onDrag: (Offset d) => resize(dy: d.dy, dh: -d.dy),
      ),
      handle(
        bottom: -slop,
        left: slop,
        right: slop,
        height: slop * 2,
        cursor: SystemMouseCursors.resizeUpDown,
        onDrag: (Offset d) => resize(dh: d.dy),
      ),
      handle(
        left: -slop,
        top: -slop,
        width: slop * 2,
        height: slop * 2,
        cursor: SystemMouseCursors.resizeUpLeft,
        onDrag: (Offset d) => resize(dx: d.dx, dy: d.dy, dw: -d.dx, dh: -d.dy),
      ),
      handle(
        right: -slop,
        top: -slop,
        width: slop * 2,
        height: slop * 2,
        cursor: SystemMouseCursors.resizeUpRight,
        onDrag: (Offset d) => resize(dy: d.dy, dw: d.dx, dh: -d.dy),
      ),
      handle(
        left: -slop,
        bottom: -slop,
        width: slop * 2,
        height: slop * 2,
        cursor: SystemMouseCursors.resizeDownLeft,
        onDrag: (Offset d) => resize(dx: d.dx, dw: -d.dx, dh: d.dy),
      ),
      handle(
        right: -slop,
        bottom: -slop,
        width: slop * 2,
        height: slop * 2,
        cursor: SystemMouseCursors.resizeDownRight,
        onDrag: (Offset d) => resize(dw: d.dx, dh: d.dy),
      ),
    ];
  }
}

/// Where a window lands when it opens.
///
/// Cascaded rather than centred: two apps opened in a row must both be visible,
/// which M8 requires, and centring would stack them exactly on top of each
/// other.
WindowGeometry cascadeGeometry(int index, Size workspace) {
  const double step = 34;
  final double width = (workspace.width * 0.52).clamp(
    WindowGeometry.minimum.width,
    900,
  );
  final double height = (workspace.height * 0.62).clamp(
    WindowGeometry.minimum.height,
    720,
  );
  final double offset = step * (index % 6);
  return WindowGeometry(
    x: (workspace.width - width) / 2 - step * 2 + offset,
    y: (workspace.height - height) / 2 - step + offset,
    width: width,
    height: height,
  ).clampedTo(workspace);
}

/// A stand-in for real frames until the backend publishes a surface.
///
/// Deliberately obvious — a labelled panel, not a fake screenshot — so nobody
/// mistakes a mock for a working stream while reviewing.
WindowSurface mockSurface(AndroidApplication app, DexColors colors) {
  return WindowSurface(
    pixelSize: const Size(1080, 1920),
    builder: (BuildContext context) => ColoredBox(
      color: colors.raised,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              app.label,
              style: TextStyle(
                fontFamily: DexType.display,
                fontFamilyFallback: DexType.displayFallback,
                fontSize: 96,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: DexSpace.lg),
            Text(
              'mock frame surface',
              style: TextStyle(
                fontFamily: DexType.data,
                fontFamilyFallback: DexType.dataFallback,
                fontSize: 48,
                color: colors.muted.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
