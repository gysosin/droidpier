import 'package:flutter/widgets.dart';

/// A named desk wallpaper: the diagonal gradient the desk is painted with.
///
/// Kept as plain colour lists so a choice is cheap to carry and draw — the
/// wallpaper is [DeskWallpaper], which layers a bloom and a vignette over
/// whatever gradient it is given.
@immutable
class DexWallpaperChoice {
  const DexWallpaperChoice({required this.name, required this.colors});

  final String name;
  final List<Color> colors;
}

/// The wallpapers a person can pick in Settings.
///
/// The first is the default DEX OS blue→indigo→violet; the rest give the desk
/// a different mood without leaving the dark, saturated family the glass reads
/// well over.
const List<DexWallpaperChoice> kWallpaperChoices = <DexWallpaperChoice>[
  DexWallpaperChoice(
    name: 'Aurora',
    colors: <Color>[Color(0xFF1E3A8A), Color(0xFF1E40AF), Color(0xFF7C3AED)],
  ),
  DexWallpaperChoice(
    name: 'Dusk',
    colors: <Color>[Color(0xFF3B0764), Color(0xFF831843), Color(0xFFB45309)],
  ),
  DexWallpaperChoice(
    name: 'Teal',
    colors: <Color>[Color(0xFF042F2E), Color(0xFF0F766E), Color(0xFF1E3A8A)],
  ),
  DexWallpaperChoice(
    name: 'Slate',
    colors: <Color>[Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF334155)],
  ),
  DexWallpaperChoice(
    name: 'Ember',
    colors: <Color>[Color(0xFF450A0A), Color(0xFF7C2D12), Color(0xFF9A3412)],
  ),
  DexWallpaperChoice(
    name: 'Forest',
    colors: <Color>[Color(0xFF052E16), Color(0xFF14532D), Color(0xFF166534)],
  ),
];

/// Carries the chosen wallpaper down to [DeskWallpaper].
///
/// When absent, or when [colors] is null, the wallpaper falls back to the
/// theme's own gradient — so nothing outside a desk needs to know this exists.
class WallpaperScope extends InheritedWidget {
  const WallpaperScope({required this.colors, required super.child, super.key});

  /// The gradient to paint, or null to use the theme default.
  final List<Color>? colors;

  static List<Color>? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<WallpaperScope>()
      ?.colors;

  @override
  bool updateShouldNotify(WallpaperScope oldWidget) => colors != oldWidget.colors;
}
