import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../../shared/receipt.dart';

/// Personal training that is already paid for, and how to get more.
class TrainingCard extends ConsumerWidget {
  const TrainingCard({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final (credits, coachId) = ref.watch(
      gymProvider.select((g) {
        final p = g.profileOf(memberId);
        return (p.ptCredits, p.trainerId);
      }),
    );
    // Someone who left or does another job now doesn't train anybody.
    final coach = ref.watch(
      gymProvider.select(
        (g) =>
            g.withRole(Role.trainer).where((p) => p.id == coachId).firstOrNull,
      ),
    );
    final sells = ref.watch(
      gymProvider.select((g) => (g.staff[coachId]?.sessionRate ?? 0) > 0),
    );
    return Section(
      title: 'Personal training',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          RollingNumber(
                            credits,
                            style: KType.figure.size(34).tint(k.ink),
                          ),
                          const H(Gap.sm),
                          Flexible(
                            child: Text(
                              credits == 1 ? 'session left' : 'sessions left',
                              style: KType.heading.tint(k.ink),
                            ),
                          ),
                        ],
                      ),
                      const V(2),
                      Text(
                        coach == null
                            ? 'You have no trainer yet.'
                            : 'With ${coach.name}',
                        style: KType.caption.tint(k.muted),
                      ),
                    ],
                  ),
                ),
                if (coach != null) PersonAvatar(look: coach.look, size: 56),
              ],
            ),
            const V(Gap.lg),
            if (coach == null || !sells)
              KButton(
                'Meet the trainers',
                kind: KButtonKind.tonal,
                size: KButtonSize.medium,
                expand: true,
                onPressed: () => context.push('/member/trainers'),
              )
            else
              _SideBySide(
                children: [
                  if (credits > 0)
                    KButton(
                      'Book one',
                      kind: KButtonKind.tonal,
                      size: KButtonSize.medium,
                      expand: true,
                      onPressed: () =>
                          context.push('/member/trainer/${coach.id}'),
                    ),
                  KButton(
                    'Buy more',
                    kind: KButtonKind.tonal,
                    size: KButtonSize.medium,
                    expand: true,
                    onPressed: () => _buy(context, ref, coach),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _buy(BuildContext context, WidgetRef ref, Person coach) async {
    final rate = ref.read(gymProvider).staff[coach.id]?.sessionRate ?? 0;
    final count = await showKSheet<int>(
      context,
      title: 'Train with ${coach.firstName}',
      subtitle: '${Fmt.money(rate)} an hour. Ten or more are 10% off.',
      builder: (context) => _Sessions(rate: rate),
    );
    if (count == null || !context.mounted) return;
    final method = await payWith(
      context,
      amount: _Sessions.price(rate, count),
      title: Fmt.count(count, 'session'),
    );
    if (method == null || !context.mounted) return;
    Payment? payment;
    if (attempt(
      context,
      () => payment = ref
          .read(gymProvider.notifier)
          .buyTraining(coach.id, count, method),
    )) {
      paidToast(context, ref, '${Fmt.count(count, 'session')} added', payment!);
    }
  }
}

/// Buttons in a row, or below each other on a small phone with large text.
class _SideBySide extends StatelessWidget {
  const _SideBySide({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final room = MediaQuery.sizeOf(context).width;
    return MediaQuery.textScalerOf(context).scale(1) * 262 > room
        ? Column(spacing: Gap.sm, children: children)
        : Row(
            spacing: 10,
            children: [for (final c in children) Expanded(child: c)],
          );
  }
}

/// Picks how many sessions to buy, with the price rolling along.
class _Sessions extends StatefulWidget {
  const _Sessions({required this.rate});

  final int rate;

  static bool cheaper(int count) => count >= 10;

  /// What the store will ask for.
  static int price(int rate, int count) {
    final sum = rate * count;
    return cheaper(count) ? sum - (sum * .1).round() : sum;
  }

  @override
  State<_Sessions> createState() => _SessionsState();
}

class _SessionsState extends State<_Sessions> {
  int _count = 4;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final price = _Sessions.price(widget.rate, _count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: KStepper(
            value: _count.toDouble(),
            min: 1,
            max: 40,
            label: 'sessions',
            onChanged: (v) => setState(() => _count = v.round()),
          ),
        ),
        const V(4),
        AnimatedSwitcher(
          duration: Motion.base,
          child: Text(
            _Sessions.cheaper(_count)
                ? 'You save ${Fmt.money(widget.rate * _count - price)}'
                : _count == 1
                ? 'session'
                : 'sessions',
            key: ValueKey(_Sessions.cheaper(_count) ? _count : -1),
            textAlign: TextAlign.center,
            style: KType.caption.tint(
              _Sessions.cheaper(_count) ? k.good : k.muted,
            ),
          ),
        ),
        const V(Gap.xl),
        KButton(
          'Continue with ${Fmt.money(price)}',
          expand: true,
          onPressed: () => Navigator.pop(context, _count),
        ),
      ],
    );
  }
}
