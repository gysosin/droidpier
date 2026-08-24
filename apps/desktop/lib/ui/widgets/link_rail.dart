import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../theme/dex_colors.dart';
import '../theme/dex_theme.dart';
import '../theme/dex_tokens.dart';

/// The Link Rail — the signature element of Open Android DEX.
///
/// It renders the real transport topology as a single instrument: `ADB` →
/// `Device` → `Agent :3698` → `Companion :3699` → `Applications`. Stations come
/// straight from [BootState.stages], so the rail is driven by the contract
/// rather than by a UI-local guess.
///
/// It has one expanded form (used during boot and recovery) and one collapsed
/// form (a live trace once connected), so the user learns a single object.
class LinkRail extends StatelessWidget {
  const LinkRail({required this.stages, super.key});

  final List<BootStage> stages;

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < stages.length; i++)
          _Station(
            stage: stages[i],
            colors: c,
            isLast: i == stages.length - 1,
          ),
      ],
    );
  }
}

class _Station extends StatelessWidget {
  const _Station({
    required this.stage,
    required this.colors,
    required this.isLast,
  });

  final BootStage stage;
  final DexColors colors;
  final bool isLast;

  Color get _color => switch (stage.status) {
        StageStatus.complete => colors.signal,
        StageStatus.active => colors.signal,
        StageStatus.failed => colors.fault,
        StageStatus.pending => colors.muted,
      };

  /// The station's state, spoken the way a person would read the rail.
  String get _semanticStatus => switch (stage.status) {
        StageStatus.complete => 'connected',
        StageStatus.active => 'connecting',
        StageStatus.failed => 'failed',
        StageStatus.pending => 'waiting',
      };

  @override
  Widget build(BuildContext context) {
    final bool isActive = stage.status == StageStatus.active;

    return Semantics(
      label: '${stage.label}, $_semanticStatus',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Column(
              children: <Widget>[
                _StationNode(color: _color, isActive: isActive),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: DexStroke.hairline,
                      margin: const EdgeInsets.symmetric(vertical: DexSpace.xs),
                      color: stage.status == StageStatus.complete
                          ? colors.signal.withValues(alpha: 0.45)
                          : colors.line,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: DexSpace.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: DexSpace.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Station labels carry ports, so they are machine values.
                    Text(
                      stage.label,
                      style: DexTheme.data(
                        colors,
                        color: stage.status == StageStatus.pending
                            ? colors.muted
                            : colors.text,
                      ),
                    ),
                    if (stage.detail != null) ...<Widget>[
                      const SizedBox(height: DexSpace.xs),
                      Text(
                        stage.detail!,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A single station. The active station breathes; every other state is still.
class _StationNode extends StatefulWidget {
  const _StationNode({required this.color, required this.isActive});

  final Color color;
  final bool isActive;

  @override
  State<_StationNode> createState() => _StationNodeState();
}

class _StationNodeState extends State<_StationNode>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(_StationNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.isActive) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double size = 10;
    // Honour the platform's reduced-motion setting: the rail still reads,
    // it just stops breathing.
    final bool animate =
        widget.isActive && !MediaQuery.disableAnimationsOf(context);

    final Widget dot = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: widget.color,
        shape: BoxShape.circle,
      ),
    );

    return SizedBox(
      width: DexHit.minimum,
      height: DexHit.minimum,
      child: Center(
        child: animate
            ? FadeTransition(
                opacity: Tween<double>(begin: 0.35, end: 1).animate(_controller),
                child: dot,
              )
            : dot,
      ),
    );
  }
}
