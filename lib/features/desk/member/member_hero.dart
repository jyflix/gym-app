import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../scan/fix.dart';
import '../scan/verdict.dart';
import 'door.dart';
import 'member_face.dart';
import 'plan_words.dart';

/// One person on the floor, in the ring of their plan. The ring empties as the
/// days go by and fills up with a swing when they renew.
class MemberHero extends ConsumerWidget {
  const MemberHero({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final size = math.min(136.0, width * .36);
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _PlanRing(who: who, size: size),
              const H(20),
              Expanded(child: _Standing(who: who)),
            ],
          ),
          const V(Gap.xl),
          _NextStep(who: who),
        ],
      ),
    );
  }
}

class _PlanRing extends ConsumerWidget {
  const _PlanRing({required this.who, required this.size});

  final Person who;
  final double size;

  /// Share of the plan that is still ahead.
  static double _left(GymState g, String id) {
    final m = g.memberships[id];
    final t = now();
    if (m == null || t.isAfter(m.end)) return 0;
    return 1 - m.usedAt(t);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final left = ref.watch(gymProvider.select((g) => _left(g, who.id)));
    final paused = ref.watch(
      gymProvider.select(
        (g) => g.membershipState(who.id) == MembershipState.frozen,
      ),
    );
    return PlateRing(
      value: left,
      size: size,
      thickness: 8,
      color: paused ? k.onFloorMuted : k.floorAccent,
      track: k.floorRaised,
      delay: const Duration(milliseconds: 260),
      label: 'Time left on the plan',
      child: MemberFace(
        id: who.id,
        look: who.look,
        size: size - 26,
        child: LivingAvatar(look: who.look, size: size - 26, label: who.name),
      ),
    );
  }
}

/// How many days are left, and whether they are here.
class _Standing extends ConsumerWidget {
  const _Standing({required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final id = who.id;
    final m = ref.watch(gymProvider.select((g) => g.memberships[id]));
    final plan = ref.watch(gymProvider.select((g) => g.planOf(id)?.name));
    final state = m?.stateAt(now()) ?? MembershipState.none;
    final words = ref.watch(gymProvider.select((g) => standing(g, who)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (who.active && m != null && state.canEnter)
          _DaysLeft(days: daysBetween(now(), m.end), plan: plan ?? 'Plan')
        else ...[
          Text(words.loud, style: KType.title.size(25).tint(k.onFloor)),
          const V(3),
          Text(words.rest, style: KType.body.tint(k.onFloorMuted)),
        ],
        const V(Gap.md),
        _Presence(id: id),
      ],
    );
  }
}

class _DaysLeft extends StatelessWidget {
  const _DaysLeft({required this.days, required this.plan});

  final int days;
  final String plan;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              RollingNumber(
                days,
                mass: Mass.kg25,
                style: KType.hero.size(46).tint(k.onFloor),
                semanticLabel: Fmt.count(days, 'day'),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 5),
                child: Text(
                  days == 1 ? 'day left' : 'days left',
                  style: KType.heading.tint(k.onFloor),
                ),
              ),
            ],
          ),
        ),
        Text(plan, style: KType.body.tint(k.onFloorMuted)),
      ],
    );
  }
}

/// A green light while they are in the club, and their locker.
class _Presence extends ConsumerWidget {
  const _Presence({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final inside = ref.watch(gymProvider.select((g) => g.isInside(id)));
    final text = ref.watch(gymProvider.select((g) => presenceWords(g, id)));
    final locker = ref.watch(gymProvider.select((g) => g.lockerOf(id)?.number));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SpringBuilder(
          to: inside ? 1 : 0,
          mass: Mass.kg5,
          builder: (context, v, child) => Align(
            widthFactor: v.clamp(0, 1),
            heightFactor: 1,
            child: Transform.scale(scale: v.clamp(0, 1.4), child: child),
          ),
          child: Container(
            width: 10,
            height: 10,
            margin: const EdgeInsets.only(top: 6, right: 8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Plate.green.inkOnDark,
            ),
          ),
        ),
        Expanded(
          child: Text(
            locker == null ? text : '$text, locker $locker',
            style: KType.strong.size(15).tint(k.onFloor),
          ),
        ),
      ],
    );
  }
}

/// The one thing to do for this person now.
class _NextStep extends ConsumerWidget {
  const _NextStep({required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.visits))
      ..watch(gymProvider.select((g) => g.memberships))
      ..watch(gymProvider.select((g) => g.invoices))
      ..watch(gymProvider.select((g) => g.leads));
    final verdict = judge(ref.read(gymProvider), who, now());
    final needs = verdict.opens
        ? Permission.checkIn
        : verdict.fix?.permission ?? Permission.checkIn;
    if (!ref.watch(canProvider(needs))) return const SizedBox.shrink();
    return KButton(
      verdict.opens ? 'Check in' : fixLabel(verdict, atTheGate: false),
      kind: KButtonKind.floor,
      expand: true,
      haptic: Haptic.medium,
      onPressed: () {
        if (verdict.opens) {
          letIn(context, ref, who);
        } else {
          _fix(context, ref, verdict);
        }
      },
    );
  }

  Future<void> _fix(
    BuildContext context,
    WidgetRef ref,
    Verdict verdict,
  ) async {
    final result = await applyFix(context, ref, verdict, atTheGate: false);
    if (result != Fixed.done || !context.mounted) return;
    final gym = ref.read(gymProvider);
    KToast.show(context, switch (verdict.fix) {
      Fix.resume => 'The plan runs again',
      Fix.switchOn => 'The account is on again',
      _ => 'Good until ${Fmt.date(gym.memberships[who.id]?.end ?? now())}',
    });
  }
}
