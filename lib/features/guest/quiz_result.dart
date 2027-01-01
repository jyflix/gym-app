import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'mono.dart';
import 'suggestion.dart';

/// The end of the questions. Three plates roll in while the plan is put
/// together; each one brings a line with what we suggest and why.
class QuizResult extends ConsumerStatefulWidget {
  const QuizResult({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  ConsumerState<QuizResult> createState() => _QuizResultState();
}

class _QuizResultState extends ConsumerState<QuizResult>
    with SingleTickerProviderStateMixin {
  /// Runs through the whole entrance.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..addListener(_land);
  bool _started = false;
  int _landed = 0;

  /// When each plate starts to roll, in seconds.
  static const _starts = [.25, .65, 1.05];

  double get _seconds => _clock.value * _clock.duration!.inMilliseconds / 1000;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _clock.value = 1;
    } else {
      _clock.forward();
    }
  }

  /// A knock for every plate that comes to a stop.
  void _land() {
    final landed = _starts.where((s) => _seconds > s + .42).length;
    if (landed > _landed) {
      _landed = landed;
      if (!_clock.isCompleted) Haptics.fire(Haptic.medium);
      setState(() {});
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final gym = ref.read(gymProvider);
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final answers = gym.profileOf(me.id);
    final (:program, :coach, :plan) = suggestFor(gym, me.id);
    final skills = coach == null
        ? const <String>[]
        : gym.staff[coach.id]?.skills ?? const <String>[];
    final lines = [
      if (program != null)
        (
          mark: const Icon(Ph.barbellFill, size: 34) as Widget,
          label: 'Your programme',
          title: program.name,
          why: program.goal != answers.goal && answers.level == Level.beginner
              ? 'You are new to this, so you learn the main lifts first.'
              : program.blurb,
        ),
      if (coach != null)
        (
          mark: Mono(child: PersonAvatar(look: coach.look, size: 58)),
          label: 'Your coach',
          title: coach.name,
          why:
              '${program?.authorId == coach.id ? 'Wrote it. ' : ''}'
              'Good with ${_list(skills)}.',
        ),
      if (plan != null)
        (
          mark: Text(
            '${plan.months}',
            textScaler: TextScaler.noScaling,
            style: KType.figure.size(32),
          ),
          label: 'Your plan',
          title: plan.name,
          why:
              'About ${perVisit(plan, answers.weeklyGoal)} a visit if you come ${Fmt.count(answers.weeklyGoal, 'day')} a week.',
        ),
    ];
    final ready = _landed == _starts.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: gutter.copyWith(top: 14, bottom: 14),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, box.maxHeight - 28),
                ),
                child: Column(
                  // The lines stand in the middle of what is left.
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: FlexText(
                        ready
                            ? 'Made for you, ${me.firstName}'
                            : 'Building your plan',
                        style: KType.display.tint(k.onFloor),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Gap.xxl),
                      child: Column(
                        spacing: 44,
                        children: [
                          for (final (i, line) in lines.indexed)
                            _RollIn(
                              clock: _clock,
                              seconds: () => _seconds - _starts[i],
                              mark: line.mark,
                              label: line.label,
                              title: line.title,
                              why: line.why,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: gutter.copyWith(top: 4, bottom: 16),
          child: AnimatedOpacity(
            duration: Motion.slow,
            opacity: ready ? 1 : 0,
            child: KButton(
              'Looks good',
              kind: KButtonKind.floor,
              expand: true,
              onPressed: ready ? widget.onDone : null,
            ),
          ),
        ),
      ],
    );
  }

  static String _list(List<String> words) {
    final w = [for (final s in words) s.toLowerCase()];
    if (w.isEmpty) return 'the floor';
    if (w.length == 1) return w.single;
    return '${w.sublist(0, w.length - 1).join(', ')} and ${w.last}';
  }
}

/// A plate that rolls in from the left and brings a line of text along.
class _RollIn extends StatelessWidget {
  const _RollIn({
    required this.clock,
    required this.seconds,
    required this.mark,
    required this.label,
    required this.title,
    required this.why,
  });

  final Animation<double> clock;

  /// Time since this plate started to roll.
  final double Function() seconds;
  final Widget mark;
  final String label;
  final String title;
  final String why;

  static const _size = 88.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final width = MediaQuery.sizeOf(context).width;
    return AnimatedBuilder(
      animation: clock,
      builder: (context, text) {
        final v = Mass.kg25.at(seconds());
        final away = (1 - v) * (width * .5 + _size);
        final show = ((seconds() - .3) / .35).clamp(0.0, 1.0);
        return Row(
          children: [
            Transform.translate(
              offset: Offset(-away, 0),
              child: PlateDisc(
                plate: Plate.white,
                size: _size,
                detail: PlateDetail.simple,
                turn: -away / (math.pi * _size),
                child: IconTheme.merge(
                  data: IconThemeData(color: Plate.white.onFill),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: Plate.white.onFill),
                    child: ExcludeSemantics(child: mark),
                  ),
                ),
              ),
            ),
            const H(18),
            Expanded(
              child: Opacity(
                opacity: show,
                child: Transform.translate(
                  offset: Offset(
                    -22 * (1 - Curves.easeOutCubic.transform(show)),
                    0,
                  ),
                  child: text,
                ),
              ),
            ),
          ],
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: KType.caption.tint(k.onFloorMuted)),
          const V(2),
          Text(title, style: KType.title.tint(k.onFloor)),
          const V(4),
          Text(why, style: KType.body.tint(k.onFloorMuted)),
        ],
      ),
    );
  }
}
