import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'ground_wipe.dart';
import 'interval_clock.dart';
import 'interval_page.dart';
import 'interval_plan.dart';
import 'load_bar.dart';

/// The timer while it runs. Tap anywhere to pause it, tap again to go on.
class IntervalStage extends StatefulWidget {
  const IntervalStage({
    super.key,
    required this.clock,
    required this.motion,
    required this.onLeave,
    required this.onAgain,
    required this.onSetUp,
  });

  final IntervalClock clock;

  /// The movement of the class.
  final String motion;
  final VoidCallback onLeave;
  final VoidCallback onAgain;

  /// Changes the plan.
  final VoidCallback onSetUp;

  @override
  State<IntervalStage> createState() => _IntervalStageState();
}

class _IntervalStageState extends State<IntervalStage> {
  /// Share of the work of this round that is left, for the plate on the bar.
  final _roundLeft = ValueNotifier<double>(1);
  final _athlete = GlobalKey();

  late IntervalMoment _shown = widget.clock.moment.value;

  /// Counts the grounds, so each one has a key of its own.
  int _ground = 0;
  bool _ran = true;

  IntervalClock get _clock => widget.clock;

  @override
  void initState() {
    super.initState();
    _clock
      ..moment.addListener(_onMoment)
      ..addListener(_onFrame);
  }

  @override
  void dispose() {
    _clock
      ..moment.removeListener(_onMoment)
      ..removeListener(_onFrame);
    _roundLeft.dispose();
    super.dispose();
  }

  void _onMoment() {
    final m = _clock.moment.value;
    setState(() {
      if (!m.sameStretch(_shown)) _ground++;
      _shown = m;
    });
    if (m.phase != IntervalPhase.done) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final athlete = _athlete.currentContext;
      if (athlete != null) ChalkLayer.clapFrom(athlete, power: 2);
    });
  }

  void _onFrame() {
    final m = _clock.exact;
    _roundLeft.value = switch (m.phase) {
      IntervalPhase.ready => 1,
      IntervalPhase.work => m.share,
      _ => 0,
    };
    if (_ran != _clock.isRunning) setState(() => _ran = _clock.isRunning);
  }

  void _toggle() {
    if (_clock.isOver) return;
    Haptics.fire(Haptic.medium);
    _clock.isRunning ? _clock.pause() : _clock.run();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final m = _shown;
    final over = m.phase == IntervalPhase.done;
    final paused = !_ran && !over;
    final ink = m.phase == IntervalPhase.work ? k.onAccent : k.onFloor;
    const top = 104.0;
    final ground = m;
    return Semantics(
      container: true,
      label: paused ? 'Paused. Tap to go on' : 'Tap anywhere to pause',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: over ? null : _toggle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GroundWipe(
              up: m.phase == IntervalPhase.work,
              child: IntervalPage(
                key: ValueKey(_ground),
                moment: m,
                motion: widget.motion,
                frames: _clock,
                // A ground that is being covered stays as it was.
                share: () {
                  final now = _clock.exact;
                  return now.sameStretch(ground) ? now.share : 0;
                },
                runs: _ran || over,
                top: top,
                plan: _clock.plan,
                athlete: over ? _athlete : null,
              ),
            ),
            AnimatedOpacity(
              opacity: paused ? 1 : 0,
              duration: Motion.fast,
              child: const IgnorePointer(
                child: ColoredBox(color: Color(0x99000000)),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        KIconButton(
                          Ph.x,
                          label: over ? 'Close' : 'Stop the timer',
                          color: ink,
                          background: Colors.black.withValues(alpha: .22),
                          onPressed: widget.onLeave,
                        ),
                        const Spacer(),
                        MediaQuery.withNoTextScaling(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              RollingNumber(
                                math.min(m.round + 1, _clock.plan.rounds),
                                style: KType.hero.size(40).tint(ink),
                                rollIn: false,
                              ),
                              const H(7),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text(
                                  'of ${_clock.plan.rounds}',
                                  style: KType.title
                                      .size(23)
                                      .tint(ink.withValues(alpha: .82)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const V(14),
                    RoundPips(
                      rounds: _clock.plan.rounds,
                      round: over ? _clock.plan.rounds : m.round,
                      left: _roundLeft,
                    ),
                    const Spacer(),
                    _Foot(
                      over: over,
                      paused: paused,
                      next: _clock.next,
                      ink: ink,
                      onSkip: () {
                        Haptics.fire(Haptic.medium);
                        _clock.skip();
                      },
                      onGoOn: _toggle,
                      onRestart: widget.onAgain,
                      onSetUp: widget.onSetUp,
                    ),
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

/// What comes next, with a way to get there sooner. Paused, it offers the ways
/// to go on.
class _Foot extends StatelessWidget {
  const _Foot({
    required this.over,
    required this.paused,
    required this.next,
    required this.ink,
    required this.onSkip,
    required this.onGoOn,
    required this.onRestart,
    required this.onSetUp,
  });

  final bool over;
  final bool paused;
  final IntervalMoment? next;
  final Color ink;
  final VoidCallback onSkip;
  final VoidCallback onGoOn;
  final VoidCallback onRestart;
  final VoidCallback onSetUp;

  @override
  Widget build(BuildContext context) {
    if (over || paused) {
      return Row(
        children: [
          Expanded(
            child: KButton(
              over ? 'Change it' : 'Start over',
              kind: KButtonKind.floorQuiet,
              expand: true,
              onPressed: over ? onSetUp : onRestart,
            ),
          ),
          const H(10),
          Expanded(
            child: KButton(
              over ? 'Once more' : 'Go on',
              icon: over ? Ph.arrowClockwise : Ph.playFill,
              kind: KButtonKind.floor,
              expand: true,
              onPressed: over ? onRestart : onGoOn,
            ),
          ),
        ],
      );
    }
    final n = next;
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          Expanded(
            child: Text(
              switch (n?.phase) {
                null || IntervalPhase.done => 'Last one',
                final phase =>
                  'Next: ${phase.label.toLowerCase()}, ${lengthWords((n?.length ?? 0) ~/ 1000)}',
              },
              maxLines: 2,
              style: KType.label.size(16).tint(ink.withValues(alpha: .86)),
            ),
          ),
          Pressable(
            onTap: onSkip,
            scale: .92,
            radius: 17,
            haptic: Haptic.none,
            label: 'Skip to what is next',
            child: Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .22),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Skip', style: KType.label.size(16).tint(ink)),
                  const H(8),
                  Icon(Ph.skipForwardFill, size: 19, color: ink),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
