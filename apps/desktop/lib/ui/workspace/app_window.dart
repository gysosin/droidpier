import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_glass.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import 'window_input.dart';
import 'window_model.dart';

/// One app window, composited in the workspace.
///
/// The title bar is chrome the desk owns; the body belongs to the Android app.
/// That split decides the interaction: dragging is title-bar only, because a
/// drag started in the body would steal input the app needs.
class AppWindow extends StatelessWidget {
  const AppWindow({
    required this.window,
    required this.intents,
    required this.workspaceSize,
    this.input = const SurfaceConsumesInput(),
    this.onDragTo,
    this.onDragEnd,
    super.key,
  });

  final WorkspaceWindow window;
  final WorkspaceIntents intents;
  final Size workspaceSize;

  /// How input reaches the Android app in this window.
  ///
  /// Defaults to the surface consuming its own input. Swap for
  /// [ForwardInputToBackend] once the backend says it wants raw events — the
  /// frame does not change either way, which is the point of the seam.
  final WindowInput input;

  /// Reports the pointer during a title-bar drag, in workspace coordinates, so
  /// the workspace can preview a snap. The window itself deliberately does not
  /// decide snapping: only the workspace knows where the edges are.
  final ValueChanged<Offset>? onDragTo;
  final VoidCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final DexGlass glass = DexGlass.of(context);
    final bool failed = window.session.status == WindowSessionStatus.failed;

    return Semantics(
      label: '${window.session.application.label} window',
      selected: window.isFocused,
      child: Listener(
        // A Listener, not a GestureDetector: focusing on pointer-down must not
        // compete in the gesture arena. As a tap recogniser it lost to the
        // title bar's double-tap and to drags, so clicking a background window
        // silently failed to focus it.
        onPointerDown: (_) {
          intents.focus(window.id);
          intents.raise(window.id);
        },
        child: AnimatedContainer(
          duration: DexDuration.micro,
          curve: DexMotion.arrive,
          decoration: BoxDecoration(
            color: glass.substrate,
            borderRadius: BorderRadius.circular(DexRadius.panel),
            border: Border.all(
              // The reference separates focused from unfocused by *edge
              // brightness*, not by hue: white/40 against white/20. Colour is
              // reserved for the states that actually mean something — a
              // failed window keeps the fault edge.
              color: failed
                  ? c.fault
                  : window.isFocused
                  ? glass.strokeStrong
                  : glass.stroke,
              width: window.isFocused
                  ? DexStroke.focusRing
                  : DexStroke.hairline,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: window.isFocused ? 0.45 : 0.28,
                ),
                blurRadius: window.isFocused ? 40 : 24,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DexRadius.panel),
            child: Column(
              children: <Widget>[
                _TitleBar(
                  window: window,
                  intents: intents,
                  workspaceSize: workspaceSize,
                  onDragTo: onDragTo,
                  onDragEnd: onDragEnd,
                ),
                Expanded(
                  child: input.wrap(
                    // Only the focused window receives input; an unfocused one
                    // must not swallow events meant for the window on top.
                    enabled: window.isFocused,
                    child: _Body(window: window, intents: intents),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleBar extends StatelessWidget {
  const _TitleBar({
    required this.window,
    required this.intents,
    required this.workspaceSize,
    this.onDragTo,
    this.onDragEnd,
  });

  final WorkspaceWindow window;
  final WorkspaceIntents intents;
  final Size workspaceSize;
  final ValueChanged<Offset>? onDragTo;
  final VoidCallback? onDragEnd;

  void _toggleMaximise() {
    intents.setDisplayState(
      window.id,
      window.displayState == WindowDisplayState.maximised
          ? WindowDisplayState.normal
          : WindowDisplayState.maximised,
    );
  }

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    // The gesture detector wraps the label only, never the buttons.
    //
    // `onDoubleTap` holds a single tap pending to see whether a second follows.
    // With the buttons inside that detector it swallowed every click on close,
    // minimise and maximise — they were unreachable while looking perfectly
    // normal. The drag region has no business covering them either.
    final Widget draggableLabel = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: _toggleMaximise,
      // Intent is streamed during the drag; the UI holds no local position, so
      // a move the backend clamps or rejects cannot leave the window showing a
      // place it is not.
      onPanEnd: (_) => onDragEnd?.call(),
      onPanCancel: () => onDragEnd?.call(),
      onPanUpdate: (DragUpdateDetails d) {
        onDragTo?.call(d.globalPosition);
        if (window.displayState == WindowDisplayState.maximised) {
          return;
        }
        final WindowGeometry next = window.geometry
            .copyWith(
              x: window.geometry.x + d.delta.dx,
              y: window.geometry.y + d.delta.dy,
            )
            .clampedTo(workspaceSize);
        intents.move(window.id, next);
      },
      child: Container(
        height: 34,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: DexSpace.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                window.session.application.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelLarge?.copyWith(
                  color: window.isFocused ? c.text : c.muted,
                ),
              ),
            ),
            if (window.framesPerSecond != null) ...<Widget>[
              Text(
                '${window.framesPerSecond!.round()} fps',
                style: DexTheme.data(c, size: 10),
              ),
              const SizedBox(width: DexSpace.sm),
            ],
          ],
        ),
      ),
    );

    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: window.isFocused ? c.raised : c.surface,
        border: Border(
          bottom: BorderSide(color: c.line, width: DexStroke.hairline),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(child: draggableLabel),
          _WindowButton(
            icon: Icons.remove,
            label: 'Minimise ${window.session.application.label}',
            onPressed: () => intents.setDisplayState(
              window.id,
              WindowDisplayState.minimised,
            ),
          ),
          _WindowButton(
            icon: window.displayState == WindowDisplayState.maximised
                ? Icons.fullscreen_exit
                : Icons.fullscreen,
            label: window.displayState == WindowDisplayState.maximised
                ? 'Restore ${window.session.application.label}'
                : 'Maximise ${window.session.application.label}',
            onPressed: _toggleMaximise,
          ),
          _WindowButton(
            icon: Icons.close,
            label: 'Close ${window.session.application.label}',
            danger: true,
            onPressed: () => intents.close(window.id),
          ),
        ],
      ),
    );
  }
}

class _WindowButton extends StatelessWidget {
  const _WindowButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            // Draws small, but the target still clears the pointer minimum.
            width: DexHit.comfortable,
            height: 34,
            child: Icon(icon, size: 14, color: danger ? c.fault : c.muted),
          ),
        ),
      ),
    );
  }
}

/// The window body.
///
/// Every session status renders something honest. A `streaming` window with no
/// surface yet shows the skeleton, never an empty rectangle — an empty
/// rectangle reads as a broken app rather than one still starting.
class _Body extends StatelessWidget {
  const _Body({required this.window, required this.intents});

  final WorkspaceWindow window;
  final WorkspaceIntents intents;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    switch (window.session.status) {
      case WindowSessionStatus.failed:
        return _Notice(
          colors: c,
          title: 'This app stopped',
          detail:
              window.session.error?.message ??
              'The window closed unexpectedly.',
          action: 'Try again',
          onAction: () => intents.retry(window.id),
        );
      case WindowSessionStatus.starting:
        return _Skeleton(colors: c, label: 'Opening…');
      case WindowSessionStatus.suspended:
        return _Dimmed(window: window, colors: c, label: 'Paused');
      case WindowSessionStatus.reconnecting:
        return _Dimmed(window: window, colors: c, label: 'Reconnecting…');
      case WindowSessionStatus.closed:
        return const SizedBox.shrink();
      case WindowSessionStatus.streaming:
        final WindowSurface? surface = window.surface;
        if (surface == null) {
          return _Skeleton(colors: c, label: 'Waiting for frames…');
        }
        return ColoredBox(
          color: const Color(0xFF000000),
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: surface.pixelSize.width,
              height: surface.pixelSize.height,
              child: Builder(builder: surface.builder),
            ),
          ),
        );
    }
    // Unreachable: the switch above is exhaustive over WindowSessionStatus.
    // ignore: dead_code
    return Text('', style: t.bodyMedium);
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.colors, required this.label});

  final DexColors colors;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: colors.raised,
      child: Center(child: Text(label, style: DexTheme.data(colors, size: 11))),
    );
  }
}

/// Keeps the last frame visible under a scrim rather than blanking it: a paused
/// window that goes black is indistinguishable from a crashed one.
class _Dimmed extends StatelessWidget {
  const _Dimmed({
    required this.window,
    required this.colors,
    required this.label,
  });

  final WorkspaceWindow window;
  final DexColors colors;
  final String label;

  @override
  Widget build(BuildContext context) {
    final WindowSurface? surface = window.surface;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (surface != null)
          FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: surface.pixelSize.width,
              height: surface.pixelSize.height,
              child: Builder(builder: surface.builder),
            ),
          )
        else
          ColoredBox(color: colors.raised),
        ColoredBox(color: colors.bg.withValues(alpha: 0.62)),
        Center(
          child: Text(
            label,
            style: DexTheme.data(colors, size: 11, color: colors.text),
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.colors,
    required this.title,
    required this.detail,
    required this.action,
    required this.onAction,
  });

  final DexColors colors;
  final String title;
  final String detail;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return ColoredBox(
      color: colors.raised,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(DexSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(title, style: t.bodyLarge),
              const SizedBox(height: DexSpace.xs),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: DexSpace.md),
              OutlinedButton(onPressed: onAction, child: Text(action)),
            ],
          ),
        ),
      ),
    );
  }
}
