import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/keep_awake.dart';
import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'interval_clock.dart';
import 'interval_plan.dart';
import 'interval_stage.dart';
import 'timer_setup.dart';

/// The interval timer for a whole room. Set it up, put the phone down, and read
/// it from ten metres away.
class TimerScreen extends ConsumerStatefulWidget {
  const TimerScreen({super.key, this.sessionId});

  /// The class it is for. The athlete does what the class does.
  final String? sessionId;

  @override
  ConsumerState<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends ConsumerState<TimerScreen>
    with TickerProviderStateMixin {
  late IntervalPlan _plan =
      ref.read(lastPlanProvider) ?? planForClass(_type?.id);
  IntervalClock? _clock;

  /// Clocks that were stopped. Their last picture may still be fading out.
  final List<IntervalClock> _stopped = [];

  /// The dark look of the role, whatever the rest of the app uses.
  late final ThemeData _night = buildKTheme(
    ref.read(roleProvider).plate,
    Brightness.dark,
  );

  late final ClassType? _type = () {
    final gym = ref.read(gymProvider);
    final session = gym.session(widget.sessionId);
    return session == null ? null : gym.classType(session.typeId);
  }();

  void _start() {
    KeepAwake.start();
    ref.read(lastPlanProvider.notifier).keep(_plan);
    setState(() {
      _clock = IntervalClock(
        vsync: this,
        plan: _plan,
        onChange: _onChange,
        onCount: (_) => Haptics.fire(Haptic.medium),
      )..run();
    });
  }

  void _onChange(IntervalMoment m) {
    // A double knock, so it can be felt through a pocket.
    Haptics.fire(Haptic.heavy);
    Future.delayed(
      const Duration(milliseconds: 130),
      () => Haptics.fire(Haptic.heavy),
    );
    if (m.phase == IntervalPhase.done) KeepAwake.stop();
  }

  void _again() {
    KeepAwake.start();
    _clock?.restart();
  }

  /// Back to the numbers.
  void _setUp() {
    KeepAwake.stop();
    setState(() {
      if (_clock case final clock?) _stopped.add(clock..pause());
      _clock = null;
    });
  }

  Future<void> _leave() async {
    final clock = _clock;
    if (clock == null || clock.isOver) {
      Navigator.pop(context);
      return;
    }
    final ran = clock.isRunning;
    clock.pause();
    final sure = await confirmSheet(
      context,
      title: 'Stop the timer?',
      body:
          'The room is in round ${clock.moment.value.round + 1} of ${clock.plan.rounds}.',
      confirm: 'Stop it',
      cancel: 'Keep going',
    );
    if (!mounted) return;
    if (sure) {
      _setUp();
    } else if (ran) {
      clock.run();
    }
  }

  @override
  void dispose() {
    KeepAwake.stop();
    for (final clock in [..._stopped, ?_clock]) {
      clock.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock = _clock;
    return Theme(
      data: _night,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Builder(
          builder: (context) => PopScope(
            canPop: clock == null || clock.isOver,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) _leave();
            },
            child: Scaffold(
              backgroundColor: context.k.floor,
              body: AnimatedSwitcher(
                duration: Motion.slow,
                switchInCurve: Motion.enter,
                switchOutCurve: Motion.exit,
                child: clock == null
                    ? RubberFloor(
                        key: const ValueKey('setup'),
                        seed: 7,
                        density: .8,
                        child: TimerSetup(
                          plan: _plan,
                          className: _type?.name,
                          onChanged: (p) => setState(() => _plan = p),
                          onStart: _start,
                          onClose: () => Navigator.maybePop(context),
                        ),
                      )
                    : IntervalStage(
                        key: ObjectKey(clock),
                        clock: clock,
                        motion: _type?.motion ?? 'burpee',
                        onLeave: _leave,
                        onAgain: _again,
                        onSetUp: _setUp,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
