import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'mini_bar.dart';
import 'progress_numbers.dart';
import 'progress_strength.dart';
import 'words.dart';

enum _Order {
  newest('Newest first'),
  heaviest('Heaviest first');

  const _Order(this.label);

  final String label;
}

/// Every best lift there is. Change the order and the cards are shuffled.
class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key, this.lift});

  /// Opens the history of this exercise right away.
  final String? lift;

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> with NewDay {
  _Order _order = _Order.newest;

  String get _me => ref.read(sessionProvider).personId ?? '';

  @override
  void initState() {
    super.initState();
    if (widget.lift == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lift = ref
          .read(gymProvider)
          .liftsOf(_me)
          .where((l) => l.exercise.id == widget.lift)
          .firstOrNull;
      if (lift != null) showLift(context, memberId: _me, lift: lift);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final lifts = ref.read(gymProvider).liftsOf(_me);
    if (_order == _Order.heaviest) {
      lifts.sort((a, b) {
        final kg = b.best.kg.compareTo(a.best.kg);
        return kg != 0 ? kg : b.best.reps.compareTo(a.best.reps);
      });
    }
    final month = now().subtract(const Duration(days: 30));
    final fresh = lifts.where((l) => !l.isNew && l.at.isAfter(month)).length;
    return KScreen(
      title: 'Best lifts',
      subtitle: switch (fresh) {
        _ when lifts.isEmpty => null,
        0 => 'No new record in the last 30 days.',
        _ => '${Fmt.count(fresh, 'new record')} in the last 30 days.',
      },
      children: [
        if (lifts.isEmpty)
          EmptyState(
            title: 'No lifts yet',
            body:
                'The first time you do an exercise sets the mark. After that '
                'you can beat it.',
            action: 'Go to training',
            onAction: () => context.go('/member/train'),
          )
        else ...[
          KSegmented<_Order>(
            options: _Order.values,
            value: _order,
            labelOf: (o) => o.label,
            onChanged: (o) => setState(() => _order = o),
          ),
          Column(
            spacing: 10,
            children: [
              for (final l in lifts)
                Glide(
                  key: ValueKey(l.exercise.id),
                  lifts: true,
                  child: LiftCard(
                    lift: l,
                    onTap: () => showLift(context, memberId: _me, lift: l),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A best set with what it grew from.
class LiftCard extends StatelessWidget {
  const LiftCard({super.key, required this.lift, required this.onTap});

  final Lift lift;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(Gap.lg, 13, Gap.lg, 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lift.exercise.name, style: KType.label.tint(k.muted)),
                const V(2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    setText(lift.best),
                    style: KType.title.size(20).tint(k.ink),
                  ),
                ),
                const V(3),
                Text(
                  facts([
                    Fmt.day(lift.at),
                    if (!lift.isNew) 'started at ${lift.startText}',
                  ]),
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
          const H(Gap.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 6,
            children: [
              MiniBar(lift),
              if (!lift.isNew)
                StatusTag(lift.gainText, tone: Tone.good, icon: Ph.arrowUp),
            ],
          ),
        ],
      ),
    );
  }
}

/// How a lift got to where it is: the board, and every step up.
Future<void> showLift(
  BuildContext context, {
  required String memberId,
  required Lift lift,
}) => showKSheet<void>(
  context,
  title: lift.exercise.name,
  builder: (context) => _LiftHistory(memberId: memberId, lift: lift),
);

class _LiftHistory extends ConsumerWidget {
  const _LiftHistory({required this.memberId, required this.lift});

  final String memberId;
  final Lift lift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final steps = ref
        .read(gymProvider)
        .milestonesOf(memberId, lift.exercise.id)
        .reversed
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiftBoard(memberId: memberId, lift: lift),
        const V(Gap.xl),
        SectionTitle(
          steps.length == 1 ? 'First time' : 'Every step up',
          action: 'How to do it',
          onAction: () {
            Navigator.pop(context);
            context.push('/exercise/${lift.exercise.id}');
          },
        ),
        const V(Gap.sm),
        KGroup(
          children: [
            for (final (i, s) in steps.indexed)
              KRow(
                title: setText(s.set),
                subtitle: i == steps.length - 1
                    ? '${Fmt.date(s.at)}, the first time'
                    : Fmt.date(s.at),
                trailing: i == 0 && steps.length > 1
                    ? Icon(Ph.medalFill, size: 22, color: k.accentInk)
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}
