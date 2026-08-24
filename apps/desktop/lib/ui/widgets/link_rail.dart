import 'package:flutter/material.dart';
import 'package:open_dex_api/open_dex_api.dart';

import '../motion/dex_motion.dart';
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
                    // The rail is one continuous line, not a stack of dashes.
                    // A completed segment fills with signal — the fill is the
                    // progress, so it animates rather than snapping.
                    child: _RailSegment(
                      filled: stage.status == StageStatus.complete,
                      colors: colors,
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

/// One length of rail between two stations. Fills from the top as the stage
/// above it completes.
///
/// The fill is an animated gradient stop rather than a sized child: the rail
/// lives inside an [IntrinsicHeight], and fractional sizing cannot report an
/// intrinsic height.
class _RailSegment extends StatelessWidget {
  const _RailSegment({required this.filled, required this.colors});

  final bool filled;
  final DexColors colors;

  @override
  Widget build(BuildContext context) {
    final Duration duration = DexMotion.enabled(context)
        ? const Duration(milliseconds: 520)
        : Duration.zero;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: filled ? 1 : 0),
      duration: duration,
      curve: DexMotion.arrive,
      builder: (BuildContext context, double t, Widget? child) {
        return Container(
          width: 2,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                colors.signal.withValues(alpha: 0.55),
                colors.signal.withValues(alpha: 0.55),
                colors.line,
                colors.line,
              ],
              stops: <double>[0, t, t, 1],
            ),
          ),
        );
      },
    );
  }
}

/// The Link Rail, collapsed.
///
/// Once the link is up the rail stops being a list of stations and becomes a
/// single live trace: a 4 px band carrying the measurements that say the link
/// is still there. Same instrument, third state — the one the user sees most,
/// so it stays quiet.
class LinkRailTrace extends StatelessWidget {
  const LinkRailTrace({required this.telemetry, this.live = true, super.key});

  final DeviceTelemetry telemetry;

  /// False while recovering: the trace stops travelling and goes to fault.
  final bool live;

  /// Units are formatted here, not in the backend — the contract carries the
  /// value and its unit separately so the UI can say it in the user's terms.
  static String format(TelemetryMeasurement m) {
    switch (m.unit) {
      case TelemetryUnit.milliseconds:
        // Non-breaking space glues the number to its unit.
        return '${m.value.round()} ms';
      case TelemetryUnit.framesPerSecond:
        return '${m.value.round()} fps';
      case TelemetryUnit.bytesPerSecond:
        final double mb = m.value / (1024 * 1024);
        if (mb >= 1) {
          return '${mb.toStringAsFixed(1)} MB/s';
        }
        return '${(m.value / 1024).round()} kB/s';
    }
  }

  @override
  Widget build(BuildContext context) {
    final DexColors c = Theme.of(context).extension<DexColors>()!;
    final Color tint = live ? c.signal : c.fault;

    final List<(String, TelemetryMeasurement?)> readings =
        <(String, TelemetryMeasurement?)>[
          ('latency', telemetry.linkLatency),
          ('throughput', telemetry.throughput),
          ('fps', telemetry.framesPerSecond),
        ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _TraceBand(tint: tint, live: live),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DexSpace.xxl,
            vertical: DexSpace.sm,
          ),
          // Readings are dropped as the window narrows rather than allowed to
          // overflow: latency is the one that says whether the link is healthy,
          // so it is the last to go.
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final int room = constraints.maxWidth >= 820
                  ? 3
                  : constraints.maxWidth >= 620
                  ? 2
                  : 1;
              final List<(String, TelemetryMeasurement)> shown =
                  <(String, TelemetryMeasurement)>[
                    for (final (String label, TelemetryMeasurement? m)
                        in readings)
                      if (m != null) (label, m),
                  ].take(room).toList();

              return Row(
                children: <Widget>[
                  Text(
                    live ? 'linked' : 'link lost',
                    style: DexTheme.data(c, size: 11, color: tint),
                  ),
                  const Spacer(),
                  for (final (String label, TelemetryMeasurement m) in shown)
                    Padding(
                      padding: const EdgeInsets.only(left: DexSpace.xl),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(label, style: DexTheme.data(c, size: 11)),
                          const SizedBox(width: DexSpace.sm),
                          // Tabular figures: these change constantly and must
                          // not make the row jitter.
                          SwapText(
                            format(m),
                            style: DexTheme.data(c, size: 11, color: c.text),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The 4 px band. A signal travels it while the link is live; it goes flat and
/// red when the link is lost.
class _TraceBand extends StatefulWidget {
  const _TraceBand({required this.tint, required this.live});

  final Color tint;
  final bool live;

  @override
  State<_TraceBand> createState() => _TraceBandState();
}

class _TraceBandState extends State<_TraceBand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_TraceBand old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.live) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool animate = widget.live && DexMotion.enabled(context);

    if (!animate) {
      return Container(
        height: DexStroke.railTrace,
        color: widget.tint.withValues(alpha: widget.live ? 0.5 : 0.9),
      );
    }

    return SizedBox(
      height: DexStroke.railTrace,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  widget.tint.withValues(alpha: 0.25),
                  widget.tint,
                  widget.tint.withValues(alpha: 0.25),
                ],
                // A soft pulse travels left to right, so the band reads as
                // carrying something rather than merely being coloured.
                stops: <double>[
                  (_controller.value - 0.16).clamp(0.0, 1.0),
                  _controller.value.clamp(0.0, 1.0),
                  (_controller.value + 0.16).clamp(0.0, 1.0),
                ],
              ),
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}
