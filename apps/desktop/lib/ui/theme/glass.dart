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
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(
            sigmaX: blur ?? glass.blur,
            sigmaY: blur ?? glass.blur,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill ?? glass.fill,
              borderRadius: shape,
              border: Border.all(color: stroke ?? glass.stroke, width: 1),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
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
