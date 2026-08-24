import 'package:flutter/material.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';
import '../widgets/bench_backdrop.dart';

/// Settings for the desk itself.
///
/// Modelled on the reference's Settings surface, which groups display options
/// and desktop-mode behaviour. Only the rows this UI can genuinely act on are
/// present: a switch that does nothing when flipped is worse than an absent
/// one, and this project has already shipped that mistake once with the
/// permission buttons.
///
/// What the reference has and this does not — resolution, brightness, wallpaper
/// choice, keep-phone-screen-on, phone-as-second-surface — needs backend
/// commands and an external-display concept that `OpenDexFacade` does not have.
/// Those are requested in `docs/PROJECT_SPEC.md` rather than mocked up here.
class DeskSettings extends StatelessWidget {
  const DeskSettings({
    required this.snapEnabled,
    required this.onSnapChanged,
    required this.themeMode,
    required this.onThemeChanged,
    required this.onDisconnect,
    this.deviceLabel,
    super.key,
  });

  final bool snapEnabled;
  final ValueChanged<bool> onSnapChanged;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeChanged;
  final VoidCallback onDisconnect;
  final String? deviceLabel;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BenchBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(DexSpace.xxl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Settings', style: t.headlineMedium),
                    const SizedBox(height: DexSpace.xs),
                    Text(
                      'How the desk behaves. Your phone’s own settings stay on '
                      'the phone.',
                      style: t.bodyLarge?.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: DexSpace.xl),
                    _Group(
                      title: 'Appearance',
                      colors: c,
                      children: <Widget>[
                        _ChoiceRow(
                          title: 'Theme',
                          detail: 'Dark reduces glare on external panels.',
                          colors: c,
                          value: themeMode,
                          onChanged: onThemeChanged,
                        ),
                      ],
                    ),
                    const SizedBox(height: DexSpace.lg),
                    _Group(
                      title: 'Desktop mode',
                      colors: c,
                      children: <Widget>[
                        _SwitchRow(
                          title: 'Window snapping',
                          detail: 'Halves and quarters at screen edges.',
                          value: snapEnabled,
                          onChanged: onSnapChanged,
                          colors: c,
                        ),
                      ],
                    ),
                    const SizedBox(height: DexSpace.lg),
                    _Group(
                      title: 'Connection',
                      colors: c,
                      children: <Widget>[
                        _ActionRow(
                          title: 'Disconnect',
                          detail: deviceLabel == null
                              ? 'End the session.'
                              : 'End the session with $deviceLabel. The apps '
                                    'keep running on the phone.',
                          action: 'Disconnect',
                          onPressed: onDisconnect,
                          colors: c,
                          danger: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.children,
    required this.colors,
  });

  final String title;
  final List<Widget> children;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title.toUpperCase(),
          style: DexTheme.data(
            colors,
            size: 10,
            color: colors.muted,
          ).copyWith(letterSpacing: 1.4),
        ),
        const SizedBox(height: DexSpace.sm),
        Container(
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(DexRadius.card),
            border: Border.all(color: colors.line, width: DexStroke.hairline),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _RowShell extends StatelessWidget {
  const _RowShell({
    required this.title,
    required this.detail,
    required this.trailing,
    required this.colors,
  });

  final String title;
  final String detail;
  final Widget trailing;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(DexSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: t.bodyLarge),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: t.bodyMedium?.copyWith(color: colors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: DexSpace.md),
          trailing,
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
    required this.colors,
  });

  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return _RowShell(
      title: title,
      detail: detail,
      colors: colors,
      trailing: Semantics(
        toggled: value,
        label: title,
        child: Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: colors.signal,
        ),
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
    required this.colors,
  });

  final String title;
  final String detail;
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;
  final DexColors colors;

  static const Map<ThemeMode, String> _labels = <ThemeMode, String>{
    ThemeMode.system: 'System',
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
  };

  @override
  Widget build(BuildContext context) {
    return _RowShell(
      title: title,
      detail: detail,
      colors: colors,
      trailing: Wrap(
        spacing: DexSpace.xs,
        children: <Widget>[
          for (final MapEntry<ThemeMode, String> e in _labels.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: e.key == value,
              onSelected: (_) => onChanged(e.key),
            ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    required this.detail,
    required this.action,
    required this.onPressed,
    required this.colors,
    this.danger = false,
  });

  final String title;
  final String detail;
  final String action;
  final VoidCallback onPressed;
  final DexColors colors;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return _RowShell(
      title: title,
      detail: detail,
      colors: colors,
      trailing: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: danger ? colors.fault : colors.text,
          side: BorderSide(
            color: danger ? colors.fault : colors.line,
            width: DexStroke.hairline,
          ),
        ),
        child: Text(action),
      ),
    );
  }
}
