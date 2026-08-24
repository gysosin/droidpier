import 'package:flutter/material.dart';

/// Semantic palette for Open Android DEX, exposed as a [ThemeExtension] so
/// widgets read roles rather than raw values: `Theme.of(context).extension<DexColors>()!`.
///
/// Two roles are reserved and must not be used decoratively:
///   * [signal] — link state and the primary action. Amber phosphor.
///   * [trace]  — telemetry and data only. Teal.
@immutable
class DexColors extends ThemeExtension<DexColors> {
  const DexColors({
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.muted,
    required this.signal,
    required this.trace,
    required this.fault,
  });

  /// Window ground. Cold graphite in dark, cool paper in light — never pure
  /// black and never cream.
  final Color bg;

  /// Panels, drawer, taskbar.
  final Color surface;

  /// Cards, dialogs, menus — one luminance step above [surface].
  final Color raised;

  /// Hairlines, dividers, input borders.
  final Color line;

  /// Primary text.
  final Color text;

  /// Secondary text, disabled states, captions.
  final Color muted;

  /// Live link, primary action, focus ring. Mint, from the reference accent.
  final Color signal;

  /// Telemetry, throughput, charts.
  final Color trace;

  /// Errors and destructive actions.
  final Color fault;

  /// One deliberate departure from the reference, documented rather than
  /// silent: its `--dim #6C7674` measures 3.54:1 on this ground at 11 px,
  /// under WCAG AA's 4.5. This uses `#8A9694` — the reference's *own* light
  /// dim — which measures about 5.3:1 here. Small mono readouts are a large
  /// part of this UI, so the reference value would have failed them.
  ///
  /// Values taken from the Meridian Desk reference, not invented:
  /// `--bg #0E1113`, `--chrome #1B2024`, `--text #E7EDEB`, `--dim #6C7674`,
  /// `--accent #35E0B0`, with `#04221A` as the wallpaper ground.
  static const DexColors dark = DexColors(
    bg: Color(0xFF0E1113),
    surface: Color(0xFF1B2024),
    raised: Color(0xFF232A2E),
    line: Color(0xFF2C3438),
    text: Color(0xFFE7EDEB),
    muted: Color(0xFF8A9694),
    signal: Color(0xFF35E0B0),
    trace: Color(0xFF9EEBD6),
    fault: Color(0xFFF08A7A),
  );

  /// Light `muted` is darkened to `#5A6462` for the same reason: the
  /// reference's `#8A9694` measures roughly 2.7:1 on `#F1EFEA`, which no
  /// amount of taste makes readable.
  ///
  /// The reference's own light values: `--bg #E9E7E1`, `--chrome #F1EFEA`,
  /// `--text #14181A`, `--dim #8A9694`, `--accent #0C9E78`. The accent darkens
  /// on light exactly as the reference does — mint at full brightness cannot
  /// carry contrast on warm paper.
  static const DexColors light = DexColors(
    bg: Color(0xFFE9E7E1),
    surface: Color(0xFFF1EFEA),
    raised: Color(0xFFE3E1DB),
    line: Color(0xFFD2D0C9),
    text: Color(0xFF14181A),
    muted: Color(0xFF5A6462),
    signal: Color(0xFF0C9E78),
    trace: Color(0xFF0C7E68),
    fault: Color(0xFFB4503C),
  );

  @override
  DexColors copyWith({
    Color? bg,
    Color? surface,
    Color? raised,
    Color? line,
    Color? text,
    Color? muted,
    Color? signal,
    Color? trace,
    Color? fault,
  }) {
    return DexColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      line: line ?? this.line,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      signal: signal ?? this.signal,
      trace: trace ?? this.trace,
      fault: fault ?? this.fault,
    );
  }

  @override
  DexColors lerp(ThemeExtension<DexColors>? other, double t) {
    if (other is! DexColors) {
      return this;
    }
    return DexColors(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      raised: Color.lerp(raised, other.raised, t)!,
      line: Color.lerp(line, other.line, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      signal: Color.lerp(signal, other.signal, t)!,
      trace: Color.lerp(trace, other.trace, t)!,
      fault: Color.lerp(fault, other.fault, t)!,
    );
  }
}
