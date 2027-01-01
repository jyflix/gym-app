import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'mono.dart';
import 'suggestion.dart';

/// The programme, the coach and the plan that fit someone's answers.
class MadeForYou extends ConsumerWidget {
  const MadeForYou({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.profileOf(memberId)))
      ..watch(gymProvider.select((g) => g.programs))
      ..watch(gymProvider.select((g) => g.plans));
    final gym = ref.read(gymProvider);
    final (:program, :coach, :plan) = suggestFor(gym, memberId);
    if (program == null && coach == null && plan == null) {
      return const SizedBox.shrink();
    }
    return Section(
      title: 'Made for you',
      action: 'Change',
      onAction: () => context.push('/start/quiz'),
      child: KGroup(
        indent: 70,
        children: [
          if (program != null)
            KRow(
              title: program.name,
              subtitle:
                  'Programme, ${Fmt.count(program.days.length, 'day')} a week for ${Fmt.count(program.weeks, 'week')}',
              leading: const IconWell(Ph.barbellFill),
              onTap: () => showProgram(context, program, coach),
            ),
          if (coach != null)
            KRow(
              title: coach.name,
              subtitle: gym.staff[coach.id]?.title,
              leading: Mono(child: PersonAvatar(look: coach.look, size: 42)),
              onTap: () => showCoach(context, coach, gym.staff[coach.id]),
            ),
          if (plan != null)
            KRow(
              title: '${plan.name} plan',
              subtitle: '${Fmt.money(plan.perMonth)} a month',
              leading: const IconWell(Ph.tagFill),
              onTap: () => context.go('/start/plans?plan=${plan.id}'),
            ),
        ],
      ),
    );
  }
}

/// What is in a programme, day by day.
Future<void> showProgram(
  BuildContext context,
  Program program,
  Person? coach,
) => showKSheet<void>(
  context,
  title: program.name,
  subtitle: program.blurb,
  builder: (context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in program.days) ...[
          Row(
            children: [
              SizedBox(
                width: 84,
                child: ExerciseFigure(
                  exerciseById(day.items.first.exerciseId).motion,
                  height: 66,
                  onFloor: false,
                  glow: false,
                ),
              ),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(day.name, style: KType.heading.tint(k.ink)),
                    const V(2),
                    Text(
                      [
                        for (final i in day.items)
                          exerciseById(i.exerciseId).name,
                      ].join(', '),
                      style: KType.caption.tint(k.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const V(Gap.lg),
        ],
        Text(
          'It is ready on your first day as a member.',
          style: KType.body.tint(k.muted),
        ),
      ],
    );
  },
);

/// A few words about a coach and a way to ask them something.
Future<void> showCoach(
  BuildContext context,
  Person coach,
  StaffProfile? work,
) => showKSheet<void>(
  context,
  builder: (sheet) {
    final k = sheet.k;
    return Column(
      children: [
        const V(Gap.sm),
        Mono(
          child: LivingAvatar(look: coach.look, size: 124, label: coach.name),
        ),
        const V(Gap.lg),
        Text(
          coach.name,
          textAlign: TextAlign.center,
          style: KType.title.tint(k.ink),
        ),
        if (work != null) ...[
          const V(4),
          Text(
            [
              work.title,
              Fmt.count(work.years, 'year'),
              if (work.ratings > 0)
                '${Fmt.plain(work.rating)} of 5 from ${work.ratings} people',
            ].join(', '),
            textAlign: TextAlign.center,
            style: KType.caption.size(14).tint(k.muted),
          ),
        ],
        const V(Gap.lg),
        Text(
          coach.bio,
          textAlign: TextAlign.center,
          style: KType.body.tint(k.ink),
        ),
        const V(Gap.xl),
        KButton(
          'Ask ${coach.firstName} something',
          icon: Ph.chatCircleDots,
          expand: true,
          onPressed: () {
            Navigator.pop(sheet);
            context.push('/chat/${coach.id}');
          },
        ),
      ],
    );
  },
);
