import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/new_day.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/pay_sheet.dart';
import '../../shared/receipt.dart';
import 'cancel_sheet.dart';
import 'guest_passes.dart';
import 'pause_sheet.dart';
import 'plan_hero.dart';
import 'training_card.dart';

/// What a member pays for, and until when.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> with NewDay {
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final m = ref.watch(gymProvider.select((g) => g.memberships[me.id]));
    final plan = ref.watch(gymProvider.select((g) => g.planOf(me.id)));
    if (m == null || plan == null) {
      return KScreen(
        title: 'Your plan',
        children: [
          EmptyState(
            title: 'No plan yet',
            body: 'Pick one and the gate opens for you, day and night.',
            action: 'See the plans',
            onAction: () => PlanHero.renew(context, ref),
          ),
          _Payments(memberId: me.id),
        ],
      );
    }
    final running = stillRuns(m);
    return KScreen(
      title: plan.name,
      subtitle:
          '${Fmt.money(plan.price)} ${plan.months == 1 ? 'a month' : 'for ${plan.months} months'}',
      hero: PlanHero(membership: m),
      children: [
        if (ref.watch(gymProvider.select((g) => g.owedBy(me.id) > 0)))
          _Bills(memberId: me.id),
        _Settings(membership: m, plan: plan),
        TrainingCard(memberId: me.id),
        GuestPasses(membership: m),
        _Payments(memberId: me.id),
        if (running && !m.cancelled)
          Center(
            child: Pressable(
              onTap: () => cancelPlan(context, ref, m),
              scale: .95,
              radius: 12,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Cancel my plan',
                  style: KType.label.tint(context.k.muted),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Bills that are still open, each with its own way out.
class _Bills extends ConsumerWidget {
  const _Bills({required this.memberId});

  final String memberId;

  Future<void> _pay(BuildContext context, WidgetRef ref, Invoice bill) async {
    final method = await payWith(
      context,
      amount: bill.amount,
      title: bill.reason,
    );
    if (method == null || !context.mounted) return;
    if (!attempt(
      context,
      () => ref.read(gymProvider.notifier).payInvoice(bill.id, method),
    )) {
      return;
    }
    final payment = ref.read(gymProvider).paymentsOf(memberId).first;
    paidToast(context, ref, 'Paid. Thank you.', payment);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.invoices));
    final bills = ref.read(gymProvider).openInvoices(memberId);
    return Section(
      title: bills.length == 1 ? 'One open bill' : 'Open bills',
      child: KGroup(
        children: [
          for (final b in bills)
            KRow(
              title: b.reason,
              subtitle: b.isLate(now())
                  ? 'Was due on ${Fmt.date(b.due)}'
                  : 'Due on ${Fmt.date(b.due)}',
              subtitleTone: b.isLate(now()) ? Tone.bad : null,
              trailing: KButton(
                'Pay ${Fmt.money(b.amount)}',
                size: KButtonSize.small,
                onPressed: () => _pay(context, ref, b),
              ),
            ),
        ],
      ),
    );
  }
}

/// What is included, and how the plan goes on.
class _Settings extends ConsumerWidget {
  const _Settings({required this.membership, required this.plan});

  final Membership membership;
  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = membership;
    final state = m.stateAt(now());
    final running = stillRuns(m);
    return KGroup(
      children: [
        KRow(
          title: 'What is included',
          subtitle: plan.tagline,
          onTap: () => _perks(context),
        ),
        if (running && !m.cancelled)
          SettingRow(
            title: 'Renew by itself',
            subtitle: m.autoRenew
                ? '${Fmt.money(plan.price)} on ${Fmt.date(m.lastDay)}'
                : 'Ends on ${Fmt.date(m.lastDay)}. Nothing is charged.',
            control: KSwitch(
              value: m.autoRenew,
              label: 'Renew by itself',
              onChanged: (on) => attempt(
                context,
                () => ref.read(gymProvider.notifier).setAutoRenew(on: on),
              ),
            ),
          ),
        if (state.canEnter)
          KRow(
            title: 'Take a break',
            subtitle: m.freezeDaysLeft == 0
                ? 'You have used all your pause days.'
                : 'You can pause for ${Fmt.count(m.freezeDaysLeft, 'day')}.',
            onTap: m.freezeDaysLeft == 0 ? null : () => pausePlan(context),
          ),
      ],
    );
  }

  void _perks(BuildContext context) => showKSheet<void>(
    context,
    title: plan.name,
    subtitle: plan.tagline,
    builder: (context) {
      final k = context.k;
      return Column(
        spacing: 14,
        children: [
          for (final perk in plan.perks)
            Row(
              children: [
                Icon(Ph.checkCircleFill, size: 22, color: k.accentInk),
                const H(Gap.md),
                Expanded(child: Text(perk, style: KType.body.tint(k.ink))),
              ],
            ),
        ],
      );
    },
  );
}

/// Everything this member has paid, newest first.
class _Payments extends ConsumerStatefulWidget {
  const _Payments({required this.memberId});

  final String memberId;

  @override
  ConsumerState<_Payments> createState() => _PaymentsState();
}

class _PaymentsState extends ConsumerState<_Payments> {
  static const _few = 3;
  bool _all = false;

  static IconData _icon(PayKind kind) => switch (kind) {
    PayKind.membership => Ph.identificationCardFill,
    PayKind.training => Ph.barbellFill,
    PayKind.shop => Ph.basketFill,
    PayKind.dayPass => Ph.ticketFill,
    PayKind.other => Ph.receiptFill,
  };

  static String _name(Payment p) => switch (p.lines) {
    [] => p.kind.label,
    [final one] => one.qty == 1 ? one.name : '${one.qty} × ${one.name}',
    [final first, ...final more] => '${first.name} and ${more.length} more',
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.payments));
    final all = ref.read(gymProvider).paymentsOf(widget.memberId);
    if (all.isEmpty) return const SizedBox.shrink();
    final fold = !_all && all.length > _few + 1;
    final shown = fold ? all.take(_few).toList() : all;
    return Section(
      title: 'Payments',
      child: SmoothSize(
        duration: Motion.slow,
        alignment: Alignment.topCenter,
        child: KGroup(
          indent: 70,
          children: [
            for (final p in shown)
              KRow(
                title: _name(p),
                subtitle: p.refunded
                    ? 'Refunded, ${Fmt.fullDate(p.at)}'
                    : '${Fmt.fullDate(p.at)}, ${p.method.label}',
                leading: IconWell(_icon(p.kind)),
                trailing: Text(
                  Fmt.money(p.amount),
                  style: KType.strong.tabular
                      .tint(p.refunded ? k.faint : k.ink)
                      .copyWith(
                        decoration: p.refunded
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                ),
                onTap: () => openReceipt(context, ref, p),
              ),
            if (fold)
              Pressable(
                onTap: () => setState(() => _all = true),
                scale: .985,
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: Text(
                    'Show all ${all.length}',
                    textAlign: TextAlign.center,
                    style: KType.label.tint(k.accentInk),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
