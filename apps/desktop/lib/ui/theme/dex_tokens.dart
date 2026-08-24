/// Primitive design tokens for Open Android DEX.
///
/// See `docs/DESIGN.md` for the direction these encode. Widgets must never
/// hardcode a spacing, radius, duration, or family — read them from here.
library;

/// 4 px base grid. Every spacing value in the UI is one of these.
abstract final class DexSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Restrained radii — no pills, no zero-radius brutalism.
abstract final class DexRadius {
  static const double control = 4;
  static const double card = 8;
  static const double dialog = 12;
}

/// Elevation is a luminance step plus a hairline, never a drop shadow.
abstract final class DexStroke {
  static const double hairline = 1;
  static const double focusRing = 2;

  /// Collapsed width of the Link Rail's live signal trace.
  static const double railTrace = 4;
}

/// Motion budget. Animate transform and opacity only.
abstract final class DexDuration {
  static const Duration micro = Duration(milliseconds: 120);
  static const Duration standard = Duration(milliseconds: 180);
  static const Duration enter = Duration(milliseconds: 260);

  /// Delay before a loading indicator appears, so fast paths do not flash.
  static const Duration loadingDelay = Duration(milliseconds: 200);

  /// Once shown, a loading indicator stays at least this long.
  static const Duration loadingFloor = Duration(milliseconds: 400);
}

/// Minimum interactive sizes.
abstract final class DexHit {
  static const double minimum = 24;
  static const double primary = 44;
}

/// Font families. Data is monospace because serials, ports, and telemetry are
/// machine values and must read as such.
abstract final class DexType {
  static const String display = 'InstrumentSans';
  static const String body = 'PublicSans';
  static const String data = 'IBMPlexMono';

  static const List<String> displayFallback = <String>[
    'DejaVu Sans',
    'sans-serif',
  ];
  static const List<String> bodyFallback = <String>[
    'DejaVu Sans',
    'sans-serif',
  ];
  static const List<String> dataFallback = <String>[
    'DejaVu Sans Mono',
    'monospace',
  ];
}
