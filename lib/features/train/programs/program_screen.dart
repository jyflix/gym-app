import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/figure/body_map.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../exercise/fold.dart';
import '../exercise/still_figure.dart';
import 'day_plates.dart';
import 'program_day.dart';
import 'program_facts.dart';

/// One programme: what it trains, what a week looks like, and the button to
/// follow it.
class ProgramScreen extends ConsumerWidget {
  const ProgramScreen(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider.select((p) => p?.id));
    final program = ref.watch(gymProvider.select((g) => g.program(id)));
    final mine = program?.forMember == null || program?.forMember == me;
    if (me != null && program != null && mine) {
      return _Program(program, memberId: me, key: ValueKey(id));
    }
    return KScreen(
      title: 'Programme',
      children: [
        EmptyState(
          title: 'This one is gone',
          body: 'The coach who wrote it took it down.',
          action: 'See all programmes',
          onAction: () => context.pushReplacement('/member/programs'),
        ),
      ],
    );
  }
}

class _Program extends ConsumerStatefulWidget {
  const _Program(this.program, {super.key, required this.memberId});

  final Program program;
  final String memberId;

  @override
  ConsumerState<_Program> createState() => _ProgramState();
}

class _ProgramState extends ConsumerState<_Program> {
  /// Days whose plates are lit. They light up one by one when the screen opens,
  /// each with its muscles, so you see how the week adds up.
  int _lit = 0;
  Timer? _countUp;
  bool _started = false;

  /// The only day on show, or null for the whole week.
  int? _only;
  int _rolls = 0;

  List<ProgramDay> get _days => widget.program.days;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _lit = _days.length;
      return;
    }
    _countUp = Timer.periodic(const Duration(milliseconds: 520), (_) {
      if (_lit >= _days.length) return _countUp?.cancel();
      Haptics.fire(Haptic.select);
      setState(() => _lit++);
    });
  }

  @override
  void dispose() {
    _countUp?.cancel();
    super.dispose();
  }

  void _show(int? day) {
    _countUp?.cancel();
    setState(() {
      _lit = _days.length;
      _only = _only == day ? null : day;
    });
  }

  Future<void> _follow() async {
    final program = widget.program;
    final now = ref.read(gymProvider).nextWorkout(widget.memberId);
    if (now != null) {
      final yes = await confirmSheet(
        context,
        title: 'Switch to ${program.name}?',
        body:
            'You are in week ${now.week} of ${now.program.name}. Your workouts '
            'stay in your history, and this one starts at week 1.',
        confirm: 'Switch programme',
        cancel: 'Keep ${now.program.name}',
        destructive: false,
      );
      if (!yes || !mounted) return;
    }
    final done = attempt(
      context,
      () => ref.read(gymProvider.notifier).followProgram(program.id),
      done: 'You follow ${program.name} now',
      icon: Ph.barbellFill,
    );
    if (done) setState(() => _rolls++);
  }

  Future<void> _stop(Assignment assignment) async {
    final coach = ref.read(gymProvider).person(assignment.by);
    final yes = await confirmSheet(
      context,
      title: 'Stop ${widget.program.name}?',
      body: assignment.by == widget.memberId
          ? 'Your workouts stay in your history. You can start again any time.'
          : '${coach.firstName} picked it for you, so let them know. Your '
                'workouts stay in your history.',
      confirm: 'Stop following',
      cancel: 'Keep going',
    );
    if (!yes || !mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).stopProgram(),
      done: 'You stopped ${widget.program.name}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.program;
    // The coach may have taken days away in the meantime.
    final only = (_only ?? _days.length) < _days.length ? _only : null;
    final assignment = ref.watch(
      gymProvider.select((g) => g.assignments[widget.memberId]),
    );
    final next = assignment?.programId == p.id
        ? ref.read(gymProvider).nextWorkout(widget.memberId)
        : null;
    return RepStage(
      child: KScreen(
        title: p.name,
        subtitle: next == null
            ? p.commitment
            : 'You follow this, week ${next.week} of ${p.weeks}',
        hero: _WeekOnBody(
          days: _days,
          heat: only == null
              ? weekHeat(_days.take(_lit))
              : dayHeat(_days[only]),
          lit: (i) => only == null ? i < _lit : i == only,
          rolls: _rolls,
          onTap: _show,
        ),
        bottom: AnimatedSwitcher(
          duration: Motion.base,
          child: next == null || assignment == null
              ? KButton(
                  'Follow this programme',
                  key: const ValueKey('follow'),
                  expand: true,
                  onPressed: _days.isEmpty ? null : _follow,
                )
              : Row(
                  key: const ValueKey('following'),
                  children: [
                    KButton(
                      'Stop',
                      kind: KButtonKind.tonal,
                      onPressed: () => _stop(assignment),
                    ),
                    const H(10),
                    Expanded(
                      child: KButton(
                        'Next workout',
                        expand: true,
                        onPressed: () => context.push('/member/workout'),
                      ),
                    ),
                  ],
                ),
        ),
        // A sliver of its own: as one tall child of the list, the rows that are
        // off screen can break the semantics tree when a sheet closes.
        slivers: [
          SliverPadding(
            padding: KScreen.pagePadding(context).copyWith(top: Gap.xl),
            sliver: SliverToBoxAdapter(
              child: Reveal(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, day) in _days.indexed)
                      Fold(
                        open: only == null || only == i,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 22),
                          child: ProgramDaySection(
                            day,
                            next: next?.index == i,
                            onShowAll: only == null ? null : () => _show(null),
                          ),
                        ),
                      ),
                    _Author(p.authorId),
                  ],
                ),
              ),
            ),
          ),
        ],
        children: [_Intro(p)],
      ),
    );
  }
}

/// The muscles a week trains, and the plates of its days. Tap a plate to see
/// what that day does.
class _WeekOnBody extends StatelessWidget {
  const _WeekOnBody({
    required this.days,
    required this.heat,
    required this.lit,
    required this.rolls,
    required this.onTap,
  });

  final List<ProgramDay> days;
  final Map<Muscle, double> heat;
  final bool Function(int day) lit;
  final int rolls;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final tall = (MediaQuery.sizeOf(context).height * .27)
        .clamp(176.0, 300.0)
        .roundToDouble();
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 16),
      child: Column(
        children: [
          BodyMapPair(heat: heat, height: tall, onFloor: true),
          const V(18),
          if (days.isNotEmpty)
            DayPlates(
              days: days,
              lit: lit,
              rolls: rolls,
              onFloor: true,
              centred: true,
              onTap: onTap,
            ),
        ],
      ),
    );
  }
}

/// What it is about, and how long a day takes.
class _Intro extends StatelessWidget {
  const _Intro(this.program);

  final Program program;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (program.blurb.isNotEmpty) ...[
          Text(program.blurb, style: KType.body.size(16.5).tint(k.ink)),
          const V(5),
        ],
        Text(
          [
            program.purpose,
            if (program.dayLength.isNotEmpty) program.dayLength,
          ].join(', '),
          style: KType.caption.size(14).tint(k.muted),
        ),
      ],
    );
  }
}

class _Author extends ConsumerWidget {
  const _Author(this.id);

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coach = ref.watch(gymProvider.select((g) => g.person(id)));
    final title = ref.watch(gymProvider.select((g) => g.staff[id]?.title));
    return KGroup(
      children: [
        KRow(
          title: 'Written by ${coach.name}',
          subtitle: title,
          leading: PersonAvatar(look: coach.look, size: 46),
          onTap: coach.active && coach.role == Role.trainer
              ? () => context.push('/member/trainer/$id')
              : null,
        ),
      ],
    );
  }
}
