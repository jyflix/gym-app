import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../../shared/plan_picker.dart';
import 'promo_chips.dart';

/// Sells [who] a plan: the one they have for longer, another one, or their
/// first. Returns the payment, or null when nothing was sold.
Future<Payment?> sellPlan(
  BuildContext context,
  WidgetRef ref,
  Person who,
) async {
  final gym = ref.read(gymProvider);
  final held = gym.memberships[who.id];
  // Buying ends a pause, and the days of it come back first.
  final paused = held?.frozenSince != null;
  final m = paused ? held!.thaw(now()) : held;
  final left = m == null ? 0 : daysBetween(now(), m.end);
  final choice = ValueNotifier<_Choice>((
    plan:
        gym.planById(m?.planId) ??
        gym.plans.firstWhere((p) => p.popular, orElse: () => gym.plans.first),
    code: null,
  ));
  final payment = await showKSheet<Payment>(
    context,
    title: m == null ? 'Pick a plan' : 'Renew or change',
    subtitle: left > 0
        ? '${who.firstName} has ${Fmt.count(left, 'day')} left. The new time comes on top${paused ? ', and the pause ends' : ''}.'
        : paused
        ? 'The pause ends with it.'
        : null,
    builder: (_) => _Plans(
      choice: choice,
      gym: gym,
      who: who,
      current: m?.planId,
      left: left,
      base: left > 0 ? m!.end : now(),
    ),
    footer: (_) => _TakeButton(choice: choice, who: who),
  );
  // The sheet still shows the choice while it slides away.
  Future.delayed(const Duration(milliseconds: 400), choice.dispose);
  return payment;
}

typedef _Choice = ({Plan plan, String? code});

class _Plans extends StatelessWidget {
  const _Plans({
    required this.choice,
    required this.gym,
    required this.who,
    required this.current,
    required this.left,
    required this.base,
  });

  final ValueNotifier<_Choice> choice;
  final GymState gym;
  final Person who;

  /// Id of the plan they have now.
  final String? current;

  /// Days that are paid for already.
  final int left;

  /// The day the new time starts.
  final DateTime base;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return ValueListenableBuilder(
      valueListenable: choice,
      builder: (context, picked, _) {
        final until = Fmt.fullDate(addMonths(base, picked.plan.months));
        final lost = gym.lostWith(picked.plan.id, who.id).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PlanPicker(
              plans: gym.plans,
              value: picked.plan.id,
              current: current,
              onChanged: (p) => choice.value = (plan: p, code: picked.code),
            ),
            // The days that are left move over to the new plan.
            SmoothSize(
              duration: Motion.base,
              alignment: Alignment.topLeft,
              child: left <= 0 || picked.plan.id == current
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: Gap.md),
                      child: Text(
                        [
                          '${picked.plan.name} starts today. It also counts for the ${Fmt.count(left, 'day')} they have left.',
                          if (lost > 0)
                            '${Fmt.count(lost, 'class they booked is', 'classes they booked are')} outside its hours and ${lost == 1 ? 'goes' : 'go'} to someone else.',
                        ].join(' '),
                        style: KType.caption.size(14).tint(k.warn),
                      ),
                    ),
            ),
            const V(Gap.xl),
            PromoChips(
              promos: gym.promos,
              value: picked.code,
              onChanged: (c) => choice.value = (plan: picked.plan, code: c),
            ),
            const V(Gap.lg),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Covers ${who.firstName} until',
                    style: KType.body.tint(k.muted),
                  ),
                ),
                const H(Gap.md),
                AnimatedSwitcher(
                  duration: Motion.base,
                  child: Text(
                    until,
                    key: ValueKey(until),
                    style: KType.heading.tint(k.ink),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _TakeButton extends ConsumerStatefulWidget {
  const _TakeButton({required this.choice, required this.who});

  final ValueNotifier<_Choice> choice;
  final Person who;

  @override
  ConsumerState<_TakeButton> createState() => _TakeButtonState();
}

class _TakeButtonState extends ConsumerState<_TakeButton> {
  int _price(_Choice c) => priceOf(ref, c.plan, c.code);

  Future<void> _take() async {
    final picked = widget.choice.value;
    final method = await payWith(
      context,
      amount: _price(picked),
      title: '${picked.plan.name} for ${widget.who.firstName}',
      atDesk: true,
    );
    if (method == null || !mounted) return;
    final store = ref.read(gymProvider.notifier);
    Payment? payment;
    final ok = attempt(
      context,
      () => payment = store.buyPlan(
        picked.plan.id,
        method,
        memberId: widget.who.id,
        code: picked.code,
      ),
    );
    if (ok && mounted) Navigator.pop(context, payment);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: widget.choice,
    builder: (context, picked, _) => KButton(
      'Take ${Fmt.money(_price(picked))}',
      expand: true,
      onPressed: _take,
    ),
  );
}

/// What [plan] costs with [code]. A code that ran out in the meantime is no
/// code.
int priceOf(WidgetRef ref, Plan plan, String? code) {
  try {
    return ref.read(gymProvider.notifier).quote(plan.id, code: code).price;
  } on GymRule {
    return plan.price;
  }
}
