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

  /// Live link, primary action, focus ring.
  final Color signal;

  /// Telemetry, throughput, charts.
  final Color trace;

  /// Errors and destructive actions.
  final Color fault;

  static const DexColors dark = DexColors(
    bg: Color(0xFF0A0E13),
    surface: Color(0xFF111823),
    raised: Color(0xFF18212E),
    line: Color(0xFF243040),
    text: Color(0xFFDCE5EE),
    muted: Color(0xFF8494A6),
    signal: Color(0xFFF0A93C),
    trace: Color(0xFF3FBFB0),
    fault: Color(0xFFE85D4E),
  );

  static const DexColors light = DexColors(
    bg: Color(0xFFF4F6F8),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFEDF1F5),
    line: Color(0xFFD3DBE3),
    text: Color(0xFF0A0E13),
    muted: Color(0xFF5B6875),
    signal: Color(0xFF9A5B06),
    trace: Color(0xFF0E7C70),
    fault: Color(0xFFB3372A),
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
