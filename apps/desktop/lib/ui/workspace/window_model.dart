import 'package:flutter/widgets.dart';
import 'package:open_dex_api/open_dex_api.dart';

/// Window state the workspace needs and `open_dex_api` does not carry yet.
///
/// These mirror the request filed in `docs/PROJECT_SPEC.md` under "M8 CONTRACT
/// REQUEST". They live here **only** until the backend publishes the real
/// types; when it does, delete this file and change the imports. Nothing else
/// should depend on these being local.
///
/// The UI never mutates them. It sends intent through [WorkspaceIntents] and
/// renders whatever comes back, so there is one source of truth even mid-drag.
@immutable
class WindowGeometry {
  const WindowGeometry({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  /// Below this an Android app is unusable and the frame chrome dominates.
  static const Size minimum = Size(240, 180);

  Rect get rect => Rect.fromLTWH(x, y, width, height);

  WindowGeometry copyWith({
    double? x,
    double? y,
    double? width,
    double? height,
  }) {
    return WindowGeometry(
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }

  /// Keeps a window reachable: it may hang off an edge, but never so far that
  /// the title bar — the only way to drag it back — leaves the workspace.
  WindowGeometry clampedTo(Size workspace, {double titleBar = 34}) {
    const double margin = 48;
    return copyWith(
      x: x.clamp(margin - width, workspace.width - margin),
      y: y.clamp(0, workspace.height - titleBar),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WindowGeometry &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(x, y, width, height);
}

enum WindowDisplayState { normal, minimised, maximised }

/// An opaque handle to the frames a window is producing.
///
/// A Flutter `Texture` is the obvious Linux implementation, but the workspace
/// deliberately does not assume that: [builder] lets the backend hand back
/// whatever renders, and lets tests hand back a painted placeholder.
@immutable
class WindowSurface {
  const WindowSurface({required this.builder, required this.pixelSize});

  final WidgetBuilder builder;

  /// The real frame size, for aspect-ratio and scaling decisions.
  final Size pixelSize;
}

/// One composited window.
@immutable
class WorkspaceWindow {
  const WorkspaceWindow({
    required this.session,
    required this.geometry,
    required this.zOrder,
    this.displayState = WindowDisplayState.normal,
    this.surface,
    this.framesPerSecond,
  });

  final WindowSessionState session;
  final WindowGeometry geometry;

  /// Higher paints later. Deliberately independent of focus: a window can be
  /// raised without being focused, and focused without moving in z.
  final int zOrder;

  final WindowDisplayState displayState;

  /// Null while the backend has not produced frames yet. The frame renders a
  /// skeleton in that case, never an empty rectangle — an empty rectangle
  /// reads as a broken app.
  final WindowSurface? surface;

  /// Delivered frames per second for this window, when the backend reports it.
  final double? framesPerSecond;

  String get id => session.id;
  bool get isFocused => session.isFocused;
  bool get isMinimised => displayState == WindowDisplayState.minimised;

  WorkspaceWindow copyWith({
    WindowSessionState? session,
    WindowGeometry? geometry,
    int? zOrder,
    WindowDisplayState? displayState,
    WindowSurface? surface,
    double? framesPerSecond,
  }) {
    return WorkspaceWindow(
      session: session ?? this.session,
      geometry: geometry ?? this.geometry,
      zOrder: zOrder ?? this.zOrder,
      displayState: displayState ?? this.displayState,
      surface: surface ?? this.surface,
      framesPerSecond: framesPerSecond ?? this.framesPerSecond,
    );
  }
}

/// What the workspace asks the backend to do.
///
/// Every one is a request, not a local mutation. The UI renders the answer.
@immutable
class WorkspaceIntents {
  const WorkspaceIntents({
    required this.focus,
    required this.raise,
    required this.move,
    required this.setDisplayState,
    required this.close,
    required this.retry,
  });

  final ValueChanged<String> focus;
  final ValueChanged<String> raise;
  final void Function(String id, WindowGeometry geometry) move;
  final void Function(String id, WindowDisplayState state) setDisplayState;
  final ValueChanged<String> close;
  final ValueChanged<String> retry;
}

/// Where a window lands when dragged to an edge.
enum WindowSnap {
  left,
  right,
  topLeft,
  topRight,
  bottomLeft,
  bottomRight,
  maximise;

  /// The geometry this zone produces in a workspace of [size].
  WindowGeometry geometryIn(Size size) {
    final double w = size.width / 2;
    final double h = size.height / 2;
    return switch (this) {
      WindowSnap.left => WindowGeometry(
        x: 0,
        y: 0,
        width: w,
        height: size.height,
      ),
      WindowSnap.right => WindowGeometry(
        x: w,
        y: 0,
        width: w,
        height: size.height,
      ),
      WindowSnap.topLeft => WindowGeometry(x: 0, y: 0, width: w, height: h),
      WindowSnap.topRight => WindowGeometry(x: w, y: 0, width: w, height: h),
      WindowSnap.bottomLeft => WindowGeometry(x: 0, y: h, width: w, height: h),
      WindowSnap.bottomRight => WindowGeometry(x: w, y: h, width: w, height: h),
      WindowSnap.maximise => WindowGeometry(
        x: 0,
        y: 0,
        width: size.width,
        height: size.height,
      ),
    };
  }

  /// What a person would call this arrangement.
  String get label => switch (this) {
    WindowSnap.left => 'Left half',
    WindowSnap.right => 'Right half',
    WindowSnap.topLeft => 'Top left quarter',
    WindowSnap.topRight => 'Top right quarter',
    WindowSnap.bottomLeft => 'Bottom left quarter',
    WindowSnap.bottomRight => 'Bottom right quarter',
    WindowSnap.maximise => 'Maximise',
  };

  /// The zone a pointer at [p] is in, or null for none.
  ///
  /// Corners are tested before edges, or dragging into a corner would only ever
  /// register as the edge it crossed first.
  static WindowSnap? forPointer(Offset p, Size size) {
    const double edge = 24;
    const double corner = 96;
    final bool left = p.dx <= edge;
    final bool right = p.dx >= size.width - edge;
    final bool top = p.dy <= edge;
    final bool bottom = p.dy >= size.height - edge;
    final bool nearTop = p.dy <= corner;
    final bool nearBottom = p.dy >= size.height - corner;

    if (left && nearTop) return WindowSnap.topLeft;
    if (right && nearTop) return WindowSnap.topRight;
    if (left && nearBottom) return WindowSnap.bottomLeft;
    if (right && nearBottom) return WindowSnap.bottomRight;
    if (left) return WindowSnap.left;
    if (right) return WindowSnap.right;
    if (top) return WindowSnap.maximise;
    if (bottom) return null;
    return null;
  }
}
