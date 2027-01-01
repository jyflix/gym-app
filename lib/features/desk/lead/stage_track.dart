import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_token.dart';
import '../leads/stage_rail.dart';

/// How far someone is on the way to joining. They are a plate on a steel bar,
/// and it rolls to the next stop when they take a step.
class StageTrack extends StatefulWidget {
  const StageTrack({super.key, required this.lead, required this.onTap});

  final Lead lead;
  final ValueChanged<LeadStage> onTap;

  static const stops = [
    LeadStage.fresh,
    LeadStage.contacted,
    LeadStage.trial,
    LeadStage.visited,
    LeadStage.joined,
  ];

  @override
  State<StageTrack> createState() => _StageTrackState();
}

class _StageTrackState extends State<StageTrack>
    with SingleTickerProviderStateMixin {
  static const _plate = 66.0;
  static const _bar = 8.0;

  late final AnimationController _at = AnimationController.unbounded(
    vsync: this,
    value: _stop,
  );
  Timer? _wait;

  double get _stop =>
      math.max(0, StageTrack.stops.indexOf(widget.lead.stage)).toDouble();

  @override
  void didUpdateWidget(StageTrack old) {
    super.didUpdateWidget(old);
    if (old.lead.stage == widget.lead.stage) return;
    if (Motion.reduced(context)) {
      _at.value = _stop;
      return;
    }
    // Most steps are taken in a sheet. Let it get out of the way first.
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 240), () {
      if (!mounted) return;
      Haptics.fire(Haptic.medium);
      _at.springTo(_stop, mass: Mass.kg25);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / StageTrack.stops.length;
        return Stack(
          children: [
            AnimatedBuilder(
              animation: _at,
              builder: (context, _) {
                final x = (_at.value + .5) * slot;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: _plate,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: x - _plate / 2,
                            top: 0,
                            child: Hero(
                              tag: LeadToken.tagOf(widget.lead.id),
                              flightShuttleBuilder: (_, _, _, _, _) =>
                                  FittedBox(
                                    child: LeadToken(
                                      lead: widget.lead,
                                      size: _plate,
                                    ),
                                  ),
                              child: LeadToken(
                                lead: widget.lead,
                                size: _plate,
                                turn:
                                    (_at.value - _stop) *
                                    slot /
                                    (math.pi * _plate),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    CustomPaint(
                      size: const Size(double.infinity, _bar),
                      painter: SteelBarPainter(
                        filled: x.clamp(0, box.maxWidth),
                        fill: k.accent,
                      ),
                    ),
                    const V(10),
                    ExcludeSemantics(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, s) in StageTrack.stops.indexed)
                            Expanded(
                              child: _Name(
                                s,
                                near: (1 - (_at.value - i).abs())
                                    .clamp(0, 1)
                                    .toDouble(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            Positioned.fill(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final s in StageTrack.stops)
                    Expanded(
                      child: Pressable(
                        onTap: () => widget.onTap(s),
                        selected: s == widget.lead.stage,
                        haptic: Haptic.select,
                        radius: 14,
                        label: s.label,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Name extends StatelessWidget {
  const _Name(this.stage, {required this.near});

  final LeadStage stage;

  /// 1 while the plate stands above it.
  final double near;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        stage == LeadStage.trial ? 'Trial' : stage.label,
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(maxScaleFactor: 1.15),
        style: KType.micro
            .size(12)
            .tint(Color.lerp(k.onFloorMuted, k.onFloor, near)!),
      ),
    );
  }
}
