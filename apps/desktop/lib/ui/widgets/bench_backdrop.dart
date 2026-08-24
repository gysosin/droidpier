import 'package:flutter/material.dart';

import '../theme/dex_colors.dart';

/// The wallpaper — the single ground every full-screen surface sits on.
///
/// Boot and the desk share it deliberately: when the link comes up the ground
/// stays put and only the content changes, instead of the whole screen
/// swapping out from under the person.
///
/// Drawn rather than shipped as an image: it stays sharp at any window size,
/// adds nothing to the bundle, and follows the theme. Deep green falling to
/// near-black, after the Meridian Desk reference, with two slow light sources
/// in the accent mint.
class BenchBackdrop extends StatelessWidget {
  const BenchBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[const DexWallpaper(), child],
    );
  }
}

class DexWallpaper extends StatelessWidget {
  const DexWallpaper({super.key});

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          // The reference's ground: a deep green (#04221A) falling to near
          // black (#05070A), which is what makes the mint accent read as lit
          // rather than merely coloured.
          colors: isDark
              ? <Color>[const Color(0xFF04221A), const Color(0xFF05070A)]
              : <Color>[const Color(0xFFEFEDE7), const Color(0xFFE3E1DB)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: -260,
            right: -160,
            child: _Glow(
              color: c.signal,
              alpha: isDark ? 0.13 : 0.09,
              size: 820,
            ),
          ),
          Positioned(
            bottom: -300,
            left: -220,
            child: _Glow(
              color: c.trace,
              alpha: isDark ? 0.09 : 0.07,
              size: 760,
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.alpha, required this.size});

  final Color color;
  final double alpha;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

/// The product mark: a link between two bodies. Drawn, not an icon font, so it
/// carries the same amber-signal semantics as the rail.
class DexMark extends StatelessWidget {
  const DexMark({this.size = 28, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MarkPainter(c.signal, c.muted)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.signal, this.muted);

  final Color signal;
  final Color muted;

  @override
  void paint(Canvas canvas, Size size) {
    final double u = size.width / 24;
    final Paint stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * u
      ..strokeCap = StrokeCap.round
      ..color = muted;

    // Two bodies: the phone (small) and the desk (large).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(2 * u, 6 * u, 7 * u, 12 * u),
        Radius.circular(1.5 * u),
      ),
      stroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(14 * u, 4 * u, 8 * u, 11 * u),
        Radius.circular(1.5 * u),
      ),
      stroke,
    );
    // The link, in signal.
    canvas.drawLine(
      Offset(9 * u, 12 * u),
      Offset(14 * u, 9.5 * u),
      Paint()
        ..strokeWidth = 2 * u
        ..strokeCap = StrokeCap.round
        ..color = signal,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.signal != signal || old.muted != muted;
}
