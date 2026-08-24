import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import 'app_window.dart';
import 'window_model.dart';

/// The composited workspace: Android app windows stacked on the desk.
///
/// Purely presentational. It takes the window list, paints it in z-order, and
/// reports intent — it holds no geometry and decides no state, so there is
/// nothing here to drift out of step with the backend.
class Workspace extends StatefulWidget {
  const Workspace({
    required this.windows,
    required this.intents,
    required this.emptyChild,
    this.snapEnabled = true,
    super.key,
  });

  final List<WorkspaceWindow> windows;
  final WorkspaceIntents intents;

  /// Shown when nothing is open — the desk, so an empty workspace is still a
  /// place rather than a void.
  final Widget emptyChild;

  /// When false, dragging to an edge does nothing — the Settings surface
  /// exposes this, and the toggle must actually change behaviour rather than
  /// merely remember a preference.
  final bool snapEnabled;

  @override
  State<Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<Workspace> {
  /// The zone the in-flight drag is hovering, if any.
  ///
  /// Presentation state, not backend state: it exists only between pointer
  /// moves and release, and nothing outside this widget can observe it. The
  /// window's actual geometry still comes from the backend.
  WindowSnap? _preview;
  String? _draggingId;

  void _onDragTo(String id, Offset global, Size size) {
    if (!widget.snapEnabled) {
      return;
    }
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    if (box == null) {
      return;
    }
    final Offset local = box.globalToLocal(global);
    final WindowSnap? zone = WindowSnap.forPointer(local, size);
    if (zone != _preview || id != _draggingId) {
      setState(() {
        _preview = zone;
        _draggingId = id;
      });
    }
  }

  void _onDragEnd(Size size) {
    final WindowSnap? zone = _preview;
    final String? id = _draggingId;
    setState(() {
      _preview = null;
      _draggingId = null;
    });
    if (zone == null || id == null) {
      return;
    }
    if (zone == WindowSnap.maximise) {
      widget.intents.setDisplayState(id, WindowDisplayState.maximised);
      return;
    }
    widget.intents.move(id, zone.geometryIn(size));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = Size(constraints.maxWidth, constraints.maxHeight);

        // Minimised windows live in the dock, not the workspace.
        final List<WorkspaceWindow> visible =
            widget.windows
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
            widget.emptyChild,
            // Preview sits under the windows: it is a hint about where this
            // one will land, not something to obscure the others with.
            if (_preview != null) _SnapPreview(zone: _preview!, size: size),
            for (final WorkspaceWindow w in visible)
              _Positioned(
                key: ValueKey<String>(w.id),
                window: w,
                workspaceSize: size,
                intents: widget.intents,
                onDragTo: (Offset p) => _onDragTo(w.id, p, size),
                onDragEnd: () => _onDragEnd(size),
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
    this.onDragTo,
    this.onDragEnd,
    super.key,
  });

  final WorkspaceWindow window;
  final Size workspaceSize;
  final WorkspaceIntents intents;
  final ValueChanged<Offset>? onDragTo;
  final VoidCallback? onDragEnd;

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
              onDragTo: onDragTo,
              onDragEnd: onDragEnd,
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
        WorkspaceGeometry.minimum.width,
        double.infinity,
      );
      final double height = (g.height + dh).clamp(
        WorkspaceGeometry.minimum.height,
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
    WorkspaceGeometry.minimum.width,
    900,
  );
  final double height = (workspace.height * 0.62).clamp(
    WorkspaceGeometry.minimum.height,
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

/// A stand-in for real frames, for tests and goldens.
///
/// A real window now carries a `WindowSurface` with a texture id, and a texture
/// id paints nothing outside a running host — so widget tests still need
/// something that renders. Deliberately obvious — a labelled panel, not a fake
/// screenshot — so nobody mistakes a mock for a working stream while reviewing.
WidgetBuilder mockSurface(AndroidApplication app, DexColors colors) {
  return (BuildContext context) => ColoredBox(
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
  );
}

/// Where the window will land if the drag is released now.
///
/// Shown before release rather than after, so a snap is never a surprise —
/// a window that jumps somewhere unannounced reads as a bug.
class _SnapPreview extends StatelessWidget {
  const _SnapPreview({required this.zone, required this.size});

  final WindowSnap zone;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final Rect r = zone.geometryIn(size).rect;
    return Positioned(
      left: r.left,
      top: r.top,
      width: r.width,
      height: r.height,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: c.signal.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(DexRadius.card),
            border: Border.all(color: c.signal, width: DexStroke.focusRing),
          ),
          alignment: Alignment.center,
          child: Text(zone.label, style: DexTheme.data(c, color: c.signal)),
        ),
      ),
    );
  }
}
