import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../data/data.dart';
import '../train/active_workout.dart';
import '../train/play/running_bar.dart';

/// Today's workout on the gym floor, ready to start.
class TodayHero extends ConsumerWidget {
  const TodayHero({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(memberId)));
    final last = ref.watch(
      gymProvider.select((g) => g.workoutsOf(memberId).firstOrNull),
    );
    final k = context.k;

    final running = ref.watch(activeWorkoutProvider);
    if (running != null) {
      final over = running.end != null;
      return _Stand(
        motions: [
          over ? 'celebrate' : running.item?.exercise.motion ?? 'sit_rest',
        ],
        title: over ? 'Nicely done' : 'You are in the middle of it',
        detail: over
            ? 'Save it, so it counts.'
            : 'Pick up right where you left off.',
        action: const RunningBar(),
      );
    }

    if (next == null) {
      return _Stand(
        motions: const ['walk'],
        title: 'No programme yet',
        detail: 'Pick one that fits your week.',
        action: KButton(
          'Find a programme',
          kind: KButtonKind.floor,
          expand: true,
          onPressed: () => context.push('/member/programs'),
        ),
      );
    }

    final names = [for (final i in next.day.items) exerciseById(i.exerciseId)];
    if (last != null && sameDay(last.start, now())) {
      return _Stand(
        motions: const ['celebrate'],
        title: '${last.name} is done',
        detail: '${next.day.name} is next. Rest up.',
        action: KButton(
          'Train again anyway',
          kind: KButtonKind.floor,
          expand: true,
          onPressed: () => context.push('/member/workout'),
        ),
      );
    }
    return _Stand(
      motions: [for (final e in names) e.motion],
      captions: [for (final e in names) e.name],
      title: next.day.name,
      detail:
          '${Fmt.count(next.day.items.length, 'exercise')}, about ${Fmt.minutes(next.day.minutes)}',
      trailing: Pressable(
        onTap: () => context.push('/member/workout'),
        radius: 12,
        scale: .94,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('See plan', style: KType.label.tint(k.floorAccent)),
              const H(3),
              Icon(Ph.caretRight, size: 13, color: k.floorAccent),
            ],
          ),
        ),
      ),
      action: SlideToAct(
        'Slide to start',
        onDone: () async {
          context.push('/member/play');
          return true;
        },
      ),
    );
  }
}

class _Stand extends StatelessWidget {
  const _Stand({
    required this.motions,
    required this.title,
    required this.detail,
    required this.action,
    this.captions = const [],
    this.trailing,
  });

  final List<String> motions;
  final List<String> captions;
  final String title;
  final String detail;
  final Widget action;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WorkoutTrailer(motions: motions, captions: captions),
          const V(18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: KType.title.size(25).tint(k.onFloor)),
                    const V(3),
                    Text(detail, style: KType.body.tint(k.onFloorMuted)),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const V(Gap.lg),
          action,
        ],
      ),
    );
  }
}

/// Plays a few reps of each exercise in turn, like a trailer for the workout.
/// Tap to skip ahead.
class WorkoutTrailer extends StatefulWidget {
  const WorkoutTrailer({
    super.key,
    required this.motions,
    this.captions = const [],
    this.height = 204,
  });

  final List<String> motions;
  final List<String> captions;
  final double height;

  @override
  State<WorkoutTrailer> createState() => _WorkoutTrailerState();
}

class _WorkoutTrailerState extends State<WorkoutTrailer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 6600),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _next();
      });
  int _at = 0;

  bool get _many => widget.motions.length > 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_many && !Motion.reduced(context) && !_clock.isAnimating) {
      _clock.forward();
    }
  }

  @override
  void didUpdateWidget(WorkoutTrailer old) {
    super.didUpdateWidget(old);
    if (listEquals(old.motions, widget.motions)) return;
    _at = 0;
    _clock.reset();
    if (_many && !Motion.reduced(context)) _clock.forward();
  }

  void _next() {
    setState(() => _at = (_at + 1) % widget.motions.length);
    if (!Motion.reduced(context)) _clock.forward(from: 0);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final at = _at % widget.motions.length;
    final caption = at < widget.captions.length ? widget.captions[at] : null;
    final figure = AnimatedSwitcher(
      duration: Motion.slow,
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(.12, 0),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: ExerciseFigure(
        widget.motions[at],
        key: ValueKey(at),
        height: widget.height,
        showTrack: true,
        label: caption == null ? null : 'Animated demonstration of $caption',
      ),
    );
    if (!_many) return figure;
    return Pressable(
      onTap: _next,
      scale: .985,
      haptic: Haptic.select,
      label: '$caption. Tap for the next exercise',
      child: Column(
        children: [
          figure,
          const V(Gap.md),
          Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.base,
                  layoutBuilder: (child, old) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...old, ?child],
                  ),
                  child: Text(
                    caption ?? '',
                    key: ValueKey(at),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.label.tint(k.onFloorMuted),
                  ),
                ),
              ),
              for (var i = 0; i < widget.motions.length; i++)
                _Pip(active: i == at, clock: _clock),
            ],
          ),
        ],
      ),
    );
  }
}

/// A progress pip. The active one fills up until the next exercise.
class _Pip extends StatelessWidget {
  const _Pip({required this.active, required this.clock});

  final bool active;
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: active ? 22 : 6,
      mass: Mass.kg5,
      builder: (context, w, _) => Container(
        margin: const EdgeInsets.only(left: 5),
        width: w.clamp(6, 30),
        height: 6,
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: k.onFloor.withValues(alpha: .26),
          borderRadius: BorderRadius.circular(3),
        ),
        child: active
            ? AnimatedBuilder(
                animation: clock,
                builder: (context, _) => FractionallySizedBox(
                  widthFactor: clock.value.clamp(.0, 1),
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: k.onFloor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
