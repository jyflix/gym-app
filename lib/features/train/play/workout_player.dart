import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../active_workout.dart';
import '../exercise_picker.dart';
import 'countdown.dart';
import '../../../app/keep_awake.dart';
import 'load_panel.dart';
import 'night.dart';
import 'overview_sheet.dart';
import 'player_bar.dart';
import 'player_layout.dart';
import 'player_stage.dart';
import 'player_title.dart';
import 'rest_plate.dart';
import 'set_strip.dart';
import 'slab.dart';

/// Takes someone through their workout, one set at a time.
///
/// The screen has two states. Before a set you see the athlete, the numbers and
/// one big button. After it the button rolls up into a plate that drains while
/// you rest, and the numbers below already show the next set.
class WorkoutPlayer extends ConsumerStatefulWidget {
  const WorkoutPlayer({super.key});

  @override
  ConsumerState<WorkoutPlayer> createState() => _WorkoutPlayerState();
}

class _WorkoutPlayerState extends ConsumerState<WorkoutPlayer>
    with TickerProviderStateMixin {
  /// 0 while the slab is a button, 1 while it is a plate.
  late final AnimationController _morph = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final Countdown _rest = Countdown(
    vsync: this,
    onSecond: (s) => s <= 3 ? Haptics.fire(Haptic.medium) : null,
    onOver: _restOver,
  );
  late final Countdown _hold = Countdown(
    vsync: this,
    onSecond: _holdBeat,
    onOver: () => _complete(),
  );
  late final AppLifecycleListener _life = AppLifecycleListener(
    onResume: () => _sync(again: true),
  );
  final _slab = GlobalKey();
  Timer? _moment;

  /// What the clocks are running for.
  RestBreak? _resting;
  DateTime? _holding;

  /// When the button last did something. What it does changes right after, so
  /// the second tap of a double tap must not count.
  DateTime? _acted;

  /// A new best, shown on the plate for a moment.
  String? _best;

  /// The break is over and the plate says so.
  bool _go = false;

  /// The slab is a plate, or on its way there.
  bool _up = false;
  bool _started = false;

  /// What is on screen. Stays when the workout is thrown away, so the page
  /// doesn't go blank on its way out.
  ActiveWorkout? _shown;

  ActiveWorkoutStore get _store => ref.read(activeWorkoutProvider.notifier);
  ActiveWorkout? get _workout => ref.read(activeWorkoutProvider);

  @override
  void initState() {
    super.initState();
    _life;
    if (ref.read(prefsProvider).keepAwake) KeepAwake.start();
    ref.listenManual(activeWorkoutProvider, (_, _) => _sync());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _workout == null ? _begin() : _align(still: true);
  }

  /// Starts the next workout, unless one is waiting on the device.
  Future<void> _begin() async {
    await _store.ready;
    if (!mounted || _workout != null) return;
    if (!_store.beginNext()) _store.beginFree();
  }

  @override
  void dispose() {
    _moment?.cancel();
    _life.dispose();
    _rest.dispose();
    _hold.dispose();
    _morph.dispose();
    KeepAwake.stop();
    super.dispose();
  }

  void _sync({bool again = false}) {
    if (!mounted || !_started || _workout == null) return;
    _align(again: again);
    setState(() {});
  }

  /// Brings the clocks and the plate in line with the workout. [again] also
  /// puts running clocks right, [still] skips the way there.
  void _align({bool again = false, bool still = false}) {
    final w = _shown = _workout;
    final rest = w?.rest;
    if (!identical(rest, _resting) || again) {
      _resting = rest;
      if (rest == null) {
        _rest.stop();
      } else if (!rest.until.isAfter(now())) {
        Future.microtask(() => mounted ? _store.endRest() : null);
      } else if (rest.until.difference(now()) > rest.length) {
        Future.microtask(() => mounted ? _store.mendTime() : null);
      } else if (!_go) {
        _rest.aim(rest.until, total: rest.length.inMilliseconds / 1000);
      }
    }
    final clock = w?.clock;
    if (clock != _holding || again) {
      _holding = clock;
      final item = w?.item;
      if (clock == null || item?.next == null) {
        _hold.stop();
      } else if (clock.difference(now()) > ActiveWorkoutStore.lead) {
        Future.microtask(() => mounted ? _store.mendTime() : null);
      } else {
        final seconds = item!.sets[item.next!].reps;
        _hold.aim(
          clock.add(Duration(seconds: seconds)),
          total: seconds.toDouble(),
        );
      }
    }
    final up = rest != null || _best != null || _go;
    if (up == _up) return;
    _up = up;
    still || Motion.reduced(context)
        ? _morph.value = up ? 1 : 0
        : _morph.springTo(up ? 1 : 0, mass: Mass.kg15);
  }

  // The button ----------------------------------------------------------------

  void _press() {
    final w = _workout;
    final item = w?.item;
    if (w == null) return;
    final t = now();
    final last = _acted;
    if (last != null && t.difference(last).inMilliseconds.abs() < 600) return;
    _acted = t;
    if (w.isComplete) return _finish();
    if (item == null || w.setsLeft == 0) {
      _addExercise();
    } else if (item.isOver) {
      _store.goTo(w.openAfter(w.at) ?? w.at);
    } else if (!item.exercise.timed) {
      _complete();
    } else if (w.clock == null) {
      _store.startClock();
    } else {
      _stopHold();
    }
  }

  String _label(ActiveWorkout? w) {
    final item = w?.item;
    if (w == null) return '';
    if (w.isComplete) return 'Finish workout';
    if (item == null || w.setsLeft == 0) return 'Choose an exercise';
    if (item.isOver) return 'Next exercise';
    if (!item.exercise.timed) return 'Done';
    return w.clock == null
        ? 'Start'
        : _waiting
        ? 'Cancel'
        : 'Stop';
  }

  /// A timed set was started, and there are a few seconds to get ready.
  bool get _waiting => _holding != null && _hold.left > _hold.total;

  void _complete({int? reps}) {
    if (!mounted) return;
    final item = _workout?.item;
    final i = item?.next;
    if (item == null || i == null) return;
    // A timed set may end by itself just before someone taps.
    _acted = now();
    final set = item.sets[i];
    final best = _store.complete(reps: reps);
    if (!best) return;
    _best = item.exercise.setWords(set.kg, reps ?? set.reps);
    final slab = _slab.currentContext;
    if (slab != null) ChalkLayer.clapFrom(slab, power: 1.5);
    _moment?.cancel();
    _moment = Timer(const Duration(milliseconds: 2300), () {
      _best = null;
      _sync();
    });
    _sync();
  }

  /// A beat before a timed set starts, and for its last seconds.
  void _holdBeat(int left) {
    final ready = left - _hold.total.round();
    if (ready == 0) {
      Haptics.fire(Haptic.heavy);
    } else if (ready > 0 && ready <= 3 || left <= 3) {
      Haptics.fire(Haptic.medium);
    }
    // The button now stops instead of cancelling.
    if (ready == 0) setState(() {});
  }

  /// Stopped by hand: count what was held, if it had started at all.
  void _stopHold() {
    final held = (_hold.total - _hold.left).floor();
    held < 1 ? _store.stopClock() : _complete(reps: held);
  }

  void _restOver() {
    if (!mounted) return;
    Haptics.fire(Haptic.heavy);
    _go = true;
    _moment?.cancel();
    _best = null;
    _moment = Timer(const Duration(milliseconds: 800), () {
      _go = false;
      _store.endRest();
      _sync();
    });
    _sync();
  }

  void _skipRest() {
    _moment?.cancel();
    _best = null;
    _go = false;
    _store.endRest();
    _sync();
  }

  // Leaving -------------------------------------------------------------------

  void _leave() {
    // An empty workout is nothing to come back to.
    if (_workout?.items.isEmpty ?? false) _store.drop();
    context.canPop() ? context.pop() : context.go('/member/train');
  }

  void _finish() {
    _store.finish();
    context.pushReplacement('/member/done');
  }

  Future<void> _openSets() async {
    final choice = await showOverview(context, _workout?.name ?? '');
    if (!mounted || choice == null) return;
    switch (choice) {
      case OverviewChoice.finish:
        _finish();
      case OverviewChoice.throwAway:
        KToast.show(context, 'Workout thrown away', icon: Ph.trashFill);
        _store.drop();
        _leave();
    }
  }

  Future<void> _addExercise() async {
    final e = await pickExercise(context);
    if (e != null && mounted) _store.addExercise(e);
  }

  // The stage -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final w = _shown;
    final auto = ref.watch(prefsProvider.select((p) => p.autoRest));
    final byHand =
        !auto &&
        w != null &&
        w.setsDone > 0 &&
        w.setsLeft > 0 &&
        w.clock == null;
    return Night(
      child: SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LayoutBuilder(
                builder: (_, box) => _layout(w, box.biggest, byHand: byHand),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Everything scales with the height, so the numbers are as big as the phone
  /// allows.
  Widget _layout(ActiveWorkout? w, Size room, {required bool byHand}) {
    final h = room.height;
    final button = (h * .104).clamp(58.0, 88.0);
    return TweenAnimationBuilder(
      tween: Tween<double>(end: byHand ? button + 10 : 0),
      duration: Motion.base,
      curve: Motion.move,
      builder: (context, aside, _) => CustomMultiChildLayout(
        delegate: PlayerLayout(
          morph: _morph,
          buttonHeight: button,
          aside: aside,
        ),
        children: [
          LayoutId(
            id: PlayerPart.stage,
            child: PlayerStage(
              morph: _morph,
              workout: w,
              resting: _up,
              onTurn: _store.goTo,
              onOpen: (e) => context.push('/exercise/${e.id}'),
            ),
          ),
          LayoutId(
            id: PlayerPart.slab,
            child: GestureDetector(
              // The pages are behind the plate now, so it turns them instead.
              onHorizontalDragEnd: _up && w != null
                  ? (d) => _store.goTo(
                      w.at - (d.primaryVelocity ?? 0).sign.toInt(),
                    )
                  : null,
              child: Slab(
                key: _slab,
                morph: _morph,
                frames: Listenable.merge([_rest.frames, _hold.frames]),
                share: () =>
                    _go || _best != null || _resting == null ? 1 : _rest.share,
                progress: w?.clock == null ? null : () => 1 - _hold.share,
                label: _label(w),
                onTap: _up || w == null ? null : _press,
                face: PlateFace(rest: _rest, best: _best, go: _go),
              ),
            ),
          ),
          LayoutId(
            id: PlayerPart.resting,
            child: PlateAthlete(
              morph: _morph,
              motion: _best != null
                  ? 'celebrate'
                  : _go
                  ? 'idle'
                  : 'sit_rest',
            ),
          ),
          LayoutId(
            id: PlayerPart.bar,
            child: PlayerBar(
              workout: w,
              onLeave: _leave,
              onOpenSets: _openSets,
            ),
          ),
          LayoutId(
            id: PlayerPart.strip,
            child: w == null
                ? const SizedBox(height: SetStrip.height)
                : SetStrip(workout: w, onTap: _store.goTo),
          ),
          LayoutId(
            id: PlayerPart.title,
            child: PlayerTitle(
              workout: w,
              size: (h * .038).clamp(23, 32),
              resting: _resting != null,
              waiting: _waiting,
            ),
          ),
          LayoutId(
            id: PlayerPart.panel,
            child: LoadPanel(
              workout: w,
              // The round buttons beside a number are as wide as it is high. A
              // tall narrow phone has to leave room between them.
              dialHeight: math
                  .min(h * .112, room.width * .25)
                  .clamp(54.0, 92.0),
              brief: _up && h < 560,
              hold: _hold,
              onOpenSets: _openSets,
            ),
          ),
          LayoutId(
            id: PlayerPart.actions,
            child: RestActions(
              morph: _morph,
              resting: _resting != null,
              onMore: () => _store.moreRest(15),
              onSkip: _skipRest,
              onStart: byHand ? _store.startRest : null,
            ),
          ),
        ],
      ),
    );
  }
}
