import 'package:flutter/material.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_tokens.dart';
import '../theme/glass.dart';

/// The two floating search bars from the DEX OS reference: a Google web search
/// and an "Ask Perplexity AI" bar, stacked at the top-left of the desk.
///
/// Each opens the query in the default browser via [onSearch] (engine, query).
class DeskSearchBars extends StatelessWidget {
  const DeskSearchBars({required this.onSearch, super.key});

  /// Called with a full URL to open in the browser.
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _SearchBar(
            hint: 'Search Google',
            leading: const _GoogleMark(),
            trailing: Icon(
              Icons.mic_none,
              size: 18,
              color: DexColorsX.of(context).muted,
            ),
            onSubmit: (String q) => onSearch(
              'https://www.google.com/search?q=${Uri.encodeQueryComponent(q)}',
            ),
          ),
          const SizedBox(height: DexSpace.md),
          _SearchBar(
            hint: 'Ask Perplexity AI',
            leading: const _PerplexityMark(),
            trailing: Icon(
              Icons.auto_awesome,
              size: 16,
              color: DexColorsX.of(context).signal,
            ),
            onSubmit: (String q) => onSearch(
              'https://www.perplexity.ai/search?q=${Uri.encodeQueryComponent(q)}',
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBar extends StatefulWidget {
  const _SearchBar({
    required this.hint,
    required this.leading,
    required this.trailing,
    required this.onSubmit,
  });

  final String hint;
  final Widget leading;
  final Widget trailing;
  final ValueChanged<String> onSubmit;

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String q = _controller.text.trim();
    if (q.isEmpty) return;
    widget.onSubmit(q);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    return GlassPanel(
      radius: 26,
      stroke: Colors.transparent,
      padding: const EdgeInsets.symmetric(
        horizontal: DexSpace.md,
        vertical: 2,
      ),
      child: Row(
        children: <Widget>[
          widget.leading,
          const SizedBox(width: DexSpace.md),
          Expanded(
            child: TextField(
              controller: _controller,
              onSubmitted: (_) => _submit(),
              textInputAction: TextInputAction.search,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: c.text,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: c.muted,
                ),
              ),
            ),
          ),
          const SizedBox(width: DexSpace.sm),
          IconButton(
            onPressed: _submit,
            icon: widget.trailing,
            splashRadius: 18,
            tooltip: 'Search',
          ),
        ],
      ),
    );
  }
}

/// A small multicolour Google "G" mark, drawn rather than shipped.
class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(painter: _GooglePainter()),
    );
  }
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double r = size.shortestSide / 2;
    final Rect ring = Rect.fromCircle(center: center, radius: r - 2);
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.butt;
    // Four arcs in Google's colours.
    const List<Color> colors = <Color>[
      Color(0xFF4285F4), // blue
      Color(0xFF34A853), // green
      Color(0xFFFBBC05), // yellow
      Color(0xFFEA4335), // red
    ];
    const List<double> starts = <double>[-0.5, 1.7, 2.9, 3.9];
    const List<double> sweeps = <double>[2.2, 1.2, 1.0, 1.2];
    for (int i = 0; i < 4; i++) {
      canvas.drawArc(ring, starts[i], sweeps[i], false, p..color = colors[i]);
    }
    // The bar of the G.
    canvas.drawLine(
      center,
      Offset(size.width - 3, center.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_GooglePainter oldDelegate) => false;
}

/// A simple Perplexity-style mark (concentric spark), drawn.
class _PerplexityMark extends StatelessWidget {
  const _PerplexityMark();

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    return Icon(Icons.blur_on, size: 22, color: c.signal);
  }
}

/// Small helper so leading/trailing can reach colours without a full lookup.
extension DexColorsX on DexColors {
  static DexColors of(BuildContext context) =>
      Theme.of(context).extension<DexColors>()!;
}
