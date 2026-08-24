import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_glass.dart';
import '../theme/dex_tokens.dart';
import '../util/app_display_name.dart';
import '../widgets/bench_backdrop.dart';

/// App drawer.
///
/// A real device reports on the order of eighty applications, so the drawer is
/// built around finding one rather than around browsing all of them: the search
/// field holds focus on open, typing filters, and Enter launches the first
/// match. System packages are hidden by default — they are noise unless you
/// went looking for them.
class AppDrawer extends StatefulWidget {
  const AppDrawer({
    required this.status,
    required this.applications,
    required this.onLaunch,
    required this.onRefresh,
    super.key,
  });

  final LoadStatus status;
  final List<AndroidApplication> applications;
  final ValueChanged<String> onLaunch;
  final VoidCallback onRefresh;

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final TextEditingController _query = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  bool _showSystem = false;

  @override
  void initState() {
    super.initState();
    // The drawer opens ready to type. Anything else costs a click.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<AndroidApplication> get _visible {
    final String q = _query.text.trim().toLowerCase();
    final List<AndroidApplication> filtered =
        widget.applications
            .where((AndroidApplication a) => _showSystem || !a.isSystemApp)
            .where(
              (AndroidApplication a) =>
                  q.isEmpty ||
                  a.label.toLowerCase().contains(q) ||
                  a.packageName.toLowerCase().contains(q),
            )
            .toList()
          ..sort(
            (AndroidApplication a, AndroidApplication b) =>
                a.label.toLowerCase().compareTo(b.label.toLowerCase()),
          );
    return filtered;
  }

  void _launchFirst() {
    final List<AndroidApplication> list = _visible;
    if (list.isNotEmpty) {
      widget.onLaunch(list.first.packageName);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final TextTheme t = Theme.of(context).textTheme;
    final List<AndroidApplication> visible = _visible;
    final int hidden = widget.applications.length - visible.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BenchBackdrop(
        // The reference's drawer is dark glass over the wallpaper, not the
        // bare wallpaper. That is also what keeps the text readable: muted
        // slate on a lit blue-violet gradient measures about 3.3:1, and the
        // scrim is what carries it back over 4.5:1.
        child: ColoredBox(
          color: DexGlass.of(context).substrate,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(DexSpace.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('Your apps', style: t.headlineMedium),
                            const SizedBox(height: DexSpace.xs),
                            Text(
                              'Open any app in its own window on the desk.',
                              style: t.bodyMedium?.copyWith(color: c.muted),
                            ),
                          ],
                        ),
                      ),
                      _SystemToggle(
                        value: _showSystem,
                        onChanged: (bool v) => setState(() => _showSystem = v),
                        colors: c,
                      ),
                    ],
                  ),
                  const SizedBox(height: DexSpace.lg),
                  _SearchField(
                    controller: _query,
                    focusNode: _searchFocus,
                    colors: c,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _launchFirst(),
                  ),
                  const SizedBox(height: DexSpace.md),
                  // Machine readout: how much of the catalog you are looking at.
                  Text(
                    hidden > 0
                        ? '${visible.length} shown  ·  $hidden hidden'
                        : '${visible.length} apps',
                    style: DexTheme.data(c, size: 11),
                  ),
                  const SizedBox(height: DexSpace.md),
                  Expanded(child: _body(context, c, t, visible)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    DexColors c,
    TextTheme t,
    List<AndroidApplication> visible,
  ) {
    if (widget.status == LoadStatus.loading) {
      return _Skeleton(colors: c);
    }
    if (widget.applications.isEmpty) {
      return _Notice(
        title: 'No apps yet',
        detail: 'Connect a phone and its apps will appear here.',
        actionLabel: 'Look again',
        onAction: widget.onRefresh,
        colors: c,
      );
    }
    if (visible.isEmpty) {
      return _Notice(
        title: 'Nothing matches “${_query.text.trim()}”',
        detail: _showSystem
            ? 'Try a shorter search.'
            : 'Try a shorter search, or include system apps.',
        actionLabel: 'Clear search',
        onAction: () {
          _query.clear();
          setState(() {});
          _searchFocus.requestFocus();
        },
        colors: c,
      );
    }

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 132,
        mainAxisExtent: 116,
        crossAxisSpacing: DexSpace.md,
        mainAxisSpacing: DexSpace.md,
      ),
      itemCount: visible.length,
      itemBuilder: (BuildContext context, int i) => _AppTile(
        app: visible[i],
        colors: c,
        onLaunch: () => widget.onLaunch(visible[i].packageName),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.colors,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final DexColors colors;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: Theme.of(context).textTheme.bodyLarge,
      cursorColor: colors.signal,
      decoration: InputDecoration(
        // Placeholder ends with an ellipsis and shows the shape of the answer.
        hintText: 'Search apps…',
        hintStyle: Theme.of(context).textTheme.bodyLarge
            ?.copyWith(color: colors.muted),
        prefixIcon: Icon(Icons.search, size: 18, color: colors.muted),
        filled: true,
        fillColor: colors.surface.withValues(alpha: 0.72),
        contentPadding: const EdgeInsets.symmetric(vertical: DexSpace.md),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DexRadius.control),
          borderSide: BorderSide(color: colors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DexRadius.control),
          borderSide: BorderSide(color: colors.line),
        ),
        // Focus out-contrasts rest.
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DexRadius.control),
          borderSide: BorderSide(
            color: colors.signal,
            width: DexStroke.focusRing,
          ),
        ),
      ),
    );
  }
}

class _SystemToggle extends StatelessWidget {
  const _SystemToggle({
    required this.value,
    required this.onChanged,
    required this.colors,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => onChanged(!value),
      style: TextButton.styleFrom(
        foregroundColor: value ? colors.signal : colors.muted,
        minimumSize: const Size(0, DexHit.minimum),
      ),
      child: Text(value ? 'Hide system apps' : 'Show system apps'),
    );
  }
}

/// One app. The icon is the phone's own PNG when it sent one; otherwise a
/// lettered tile, so the grid never has holes in it.
class _AppTile extends StatelessWidget {
  const _AppTile({
    required this.app,
    required this.colors,
    required this.onLaunch,
  });

  final AndroidApplication app;
  final DexColors colors;
  final VoidCallback onLaunch;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final bool placeholder = isPlaceholderLabel(app.label, app.packageName);
    final String shown = placeholder
        ? displayNameFor(app.packageName)
        : app.label;

    return Semantics(
      button: true,
      label: 'Open $shown',
      child: HoverLift(
        builder: (BuildContext context, bool hovered) => InkWell(
          onTap: onLaunch,
          borderRadius: BorderRadius.circular(DexRadius.card),
          child: AnimatedContainer(
            duration: DexDuration.micro,
            curve: DexMotion.arrive,
            padding: const EdgeInsets.all(DexSpace.sm),
            decoration: BoxDecoration(
              color: hovered
                  ? DexGlass.of(context).fillStrong
                  : DexGlass.of(context).fill,
              borderRadius: BorderRadius.circular(DexRadius.card),
              border: Border.all(
                color: hovered
                    ? DexGlass.of(context).strokeStrong
                    : DexGlass.of(context).stroke,
                width: DexStroke.hairline,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                _Icon(app: app, shownName: shown, colors: colors),
                const SizedBox(height: DexSpace.sm),
                Text(
                  placeholder ? displayNameFor(app.packageName) : app.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.labelSmall?.copyWith(color: colors.text),
                ),
                if (placeholder)
                  // The derived name is a guess, so the package it came from
                  // stays visible beneath it. A guess must never hide the truth.
                  Text(
                    app.packageName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: DexTheme.data(colors, size: 9),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Icon extends StatelessWidget {
  const _Icon({
    required this.app,
    required this.shownName,
    required this.colors,
  });

  final AndroidApplication app;

  /// The name actually displayed, which the lettered fallback must match.
  /// Taking the letter from the raw label gave every app "C", because every
  /// label was a `com.…` package name.
  final String shownName;

  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    const double size = 40;
    final List<int>? png = app.iconPng;
    if (png != null && png.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(DexRadius.control),
        child: Image.memory(
          Uint8List.fromList(png),
          width: size,
          height: size,
          filterQuality: FilterQuality.medium,
          // A bad PNG must not take the whole grid down with it.
          errorBuilder: (_, _, _) =>
              _LetterTile(name: shownName, colors: colors),
        ),
      );
    }
    return _LetterTile(name: shownName, colors: colors);
  }
}

class _LetterTile extends StatelessWidget {
  const _LetterTile({required this.name, required this.colors});

  final String name;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final String letter = name.trim().isEmpty
        ? '?'
        : name.trim()[0].toUpperCase();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.raised,
        borderRadius: BorderRadius.circular(DexRadius.control),
        border: Border.all(color: colors.line, width: DexStroke.hairline),
      ),
      child: Text(
        letter,
        style: DexTheme.data(colors, size: 16, color: colors.muted),
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.colors});

  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    // Mirrors the real grid exactly, so nothing shifts when apps arrive.
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 132,
        mainAxisExtent: 116,
        crossAxisSpacing: DexSpace.md,
        mainAxisSpacing: DexSpace.md,
      ),
      itemCount: 12,
      itemBuilder: (BuildContext context, int i) => DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(DexRadius.card),
          border: Border.all(color: colors.line, width: DexStroke.hairline),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    required this.detail,
    required this.actionLabel,
    required this.onAction,
    required this.colors,
  });

  final String title;
  final String detail;
  final String actionLabel;
  final VoidCallback onAction;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(title, style: t.bodyLarge),
          const SizedBox(height: DexSpace.xs),
          Text(detail, style: t.bodyMedium?.copyWith(color: colors.muted)),
          const SizedBox(height: DexSpace.lg),
          // An empty screen is an invitation to act, never a dead end.
          OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
