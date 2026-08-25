import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'dex_glass.dart';
import 'dex_tokens.dart';

/// A frosted panel: blurred backdrop, translucent fill, hairline edge.
///
/// Every panel on the desk goes through this so the blur radius and edge
/// treatment stay identical across the taskbar, widgets, menus and windows.
/// Building them by hand is how a glass design drifts into eleven slightly
/// different glasses.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    required this.child,
    this.radius = DexRadius.panel,
    this.fill,
    this.stroke,
    this.padding = EdgeInsets.zero,
    this.blur,
    this.shadow = true,
    this.blurred = true,
    super.key,
  });

  final Widget child;
  final double radius;
  final Color? fill;
  final Color? stroke;
  final EdgeInsetsGeometry padding;
  final double? blur;

  /// Glass needs a shadow to separate from the wallpaper. Suppressed for
  /// panels that sit flush against an edge, where a shadow reads as a seam.
  final bool shadow;

  /// Whether to actually blur what is behind.
  ///
  /// A `BackdropFilter` re-reads and re-blurs its backdrop on **every frame the
  /// backdrop changes**. Over the wallpaper that is free — the wallpaper is
  /// static. Over a 60 fps video texture it is a full-panel blur sixty times a
  /// second, for decoration. Panels that can end up above a live stream pass
  /// false and take a slightly more opaque flat fill instead, which at these
  /// alphas is nearly indistinguishable and costs nothing.
  final bool blurred;

  @override
  Widget build(BuildContext context) {
    final glass = DexGlass.of(context);
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: shadow
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 32,
                  offset: Offset(0, 12),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: _backdrop(
          glass: glass,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _fill(glass),
              borderRadius: shape,
              border: Border.all(color: stroke ?? glass.stroke, width: 1),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }

  /// Compensates for the missing blur: an unblurred panel needs more body to
  /// read as a surface rather than a tint.
  Color _fill(DexGlass glass) {
    final Color base = fill ?? glass.fill;
    if (blurred) return base;
    return Color.alphaBlend(
      base,
      base.withValues(alpha: 1),
    ).withValues(alpha: (base.a + 0.28).clamp(0.0, 1.0));
  }

  Widget _backdrop({required DexGlass glass, required Widget child}) {
    if (!blurred) return child;
    return BackdropFilter(
      filter: ui.ImageFilter.blur(
        sigmaX: blur ?? glass.blur,
        sigmaY: blur ?? glass.blur,
      ),
      child: child,
    );
  }
}

/// The desk ground: a blue→indigo→violet gradient, a highlight thrown from the
/// top-right, and a darkening toward the bottom so the taskbar has something
/// to sit against.
///
/// This is the only thing in the product that is purely decorative, and it
/// earns its place — every glass surface above it is transparent, so without a
/// wallpaper there is nothing for them to be glass *over*.
class DeskWallpaper extends StatelessWidget {
  const DeskWallpaper({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glass = DexGlass.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: glass.wallpaper,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.85, -0.9),
            radius: 1.4,
            colors: <Color>[
              glass.bloom,
              glass.bloom.withValues(alpha: 0),
              glass.vignette,
            ],
            stops: const <double>[0, 0.45, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}
