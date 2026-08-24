import 'package:flutter/material.dart';

import '../theme/dex_colors.dart';

/// The bench surface every full-screen view sits on.
///
/// Two things only: a cold graphite ground, and one amber phosphor bloom above
/// the Link Rail. The bloom is the light the instrument casts — it is the
/// reason the palette is what it is, so it belongs behind the rail rather than
/// anywhere decorative.
class BenchBackdrop extends StatelessWidget {
  const BenchBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(color: c.bg),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Phosphor bloom. Deliberately off-centre and high, so the rail sits
          // in the light rather than the light sitting behind the text.
          Positioned(
            top: -220,
            left: -120,
            child: IgnorePointer(
              child: Container(
                width: 720,
                height: 620,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      c.signal.withValues(alpha: isDark ? 0.10 : 0.07),
                      c.signal.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // A cold counter-light, so the ground does not read as brown.
          Positioned(
            right: -260,
            bottom: -260,
            child: IgnorePointer(
              child: Container(
                width: 640,
                height: 640,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      c.trace.withValues(alpha: isDark ? 0.07 : 0.05),
                      c.trace.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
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
