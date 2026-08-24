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

/// Soft radii, from the DEX OS reference's Tailwind scale: `rounded-lg` 8,
/// `rounded-xl` 12, `rounded-2xl` 16. Glass at a tight radius reads as a sheet
/// of plastic; the softness is doing real work here, not decoration.
abstract final class DexRadius {
  /// Chips, small icon buttons, inline controls. `rounded-lg`.
  static const double control = 8;

  /// Rows, list items, buttons. `rounded-xl`.
  static const double card = 12;

  /// Dialogs and menus. `rounded-2xl`.
  static const double dialog = 16;

  /// Panels and windows — the taskbar, widgets, the app drawer, window frames.
  static const double panel = 16;

  /// Fully round. Status dots, the gesture pill, toggle tracks.
  static const double pill = 999;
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
///
/// This is a pointer-driven desktop application, so the applicable standard is
/// WCAG 2.2 SC 2.5.8 Target Size (Minimum) — 24×24 CSS px. Android's 48 dp rule
/// is a *touch* guideline and does not apply to a mouse-driven taskbar; where a
/// larger target is free, take it anyway.
abstract final class DexHit {
  /// Absolute floor. Nothing interactive may be smaller in either dimension.
  static const double minimum = 24;

  /// Comfortable target for small icon controls that sit among others.
  static const double comfortable = 32;

  /// Primary controls: buttons, fields, anything a person aims at first.
  static const double primary = 44;
}

/// Font families.
///
/// Space Grotesk and IBM Plex Mono are the Meridian Desk reference's own
/// pairing. Data stays monospace because serials, ports and telemetry are
/// machine values and must read as such.
abstract final class DexType {
  static const String display = 'SpaceGrotesk';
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
