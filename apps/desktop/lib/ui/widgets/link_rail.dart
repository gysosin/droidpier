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
          _Station(stage: stages[i], colors: c, isLast: i == stages.length - 1),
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
    return Semantics(
      label: '${stage.label}, $_semanticStatus',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Column(
              children: <Widget>[
                _StationNode(
                  color: _color,
                  status: stage.status,
                  colors: colors,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      // No margin: the rail is one continuous line, not a
                      // stack of dashes.
                      color: stage.status == StageStatus.complete
                          ? colors.signal.withValues(alpha: 0.55)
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

/// A single station. Complete is filled and calm, active is haloed and
/// breathing, pending is a hollow ring. The three must never look alike — the
/// rail's whole job is to show which one you are waiting on.
class _StationNode extends StatefulWidget {
  const _StationNode({
    required this.color,
    required this.status,
    required this.colors,
  });

  final Color color;
  final StageStatus status;
  final DexColors colors;

  @override
  State<_StationNode> createState() => _StationNodeState();
}

class _StationNodeState extends State<_StationNode>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool get _isActive => widget.status == StageStatus.active;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_StationNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (_isActive) {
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
    final bool animate = _isActive && !MediaQuery.disableAnimationsOf(context);

    final Widget core = switch (widget.status) {
      StageStatus.pending => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: widget.colors.muted, width: 1.5),
        ),
      ),
      StageStatus.complete => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
      StageStatus.failed => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
      StageStatus.active => Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: widget.color.withValues(alpha: 0.55),
              blurRadius: 12,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    };

    return SizedBox(
      width: DexHit.minimum,
      height: DexHit.minimum,
      child: Center(
        child: animate
            ? FadeTransition(
                opacity: Tween<double>(begin: 0.45, end: 1).animate(
                  CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
                ),
                child: core,
              )
            : core,
      ),
    );
  }
}
