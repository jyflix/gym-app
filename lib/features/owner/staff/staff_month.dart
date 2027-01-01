import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'staff_math.dart';

/// The running month of someone on the team: what they did, what that brought
/// in, and what they cost.
class StaffMonthCard extends ConsumerWidget {
  const StaffMonthCard({super.key, required this.person});

  final Person person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = person.id;
    ref
      ..watch(gymProvider.select((g) => g.appointments))
      ..watch(gymProvider.select((g) => g.sessions))
      ..watch(gymProvider.select((g) => g.payments))
      ..watch(gymProvider.select((g) => g.tickets))
      ..watch(gymProvider.select((g) => g.visits.firstOrNull?.id))
      ..watch(gymProvider.select((g) => g.staff[id]));
    final m = StaffMonth.of(ref.read(gymProvider), id, now());
    final money = ref.watch(canProvider(Permission.viewMoney));
    final role = person.role;
    return Section(
      title: '${Fmt.month(now())} so far',
      child: KGroup(
        children: [
          if (earnsShare(role) || m.sessions > 0)
            _Line(
              title: m.sessions == 0
                  ? 'No sessions yet'
                  : Fmt.count(m.sessions, 'session'),
              detail: 'Brought in at ${Fmt.money(m.each)} each',
              amount: money && m.sessions > 0 ? m.brought : null,
            ),
          if (role == Role.trainer || m.classes > 0)
            _Line(
              title: m.classes == 0
                  ? 'No classes yet'
                  : Fmt.count(m.classes, 'class', 'classes'),
              detail: m.classes == 0
                  ? 'They belong to the plans'
                  : '${Fmt.count(m.guests, 'person', 'people')} came, ${Fmt.percent(m.fill)} full',
            ),
          if (role == Role.reception || m.payments > 0)
            _Line(
              title: Fmt.count(m.payments, 'payment'),
              detail: 'Taken at the front desk',
              amount: money ? m.taken : null,
            ),
          if (role == Role.reception)
            _Line(
              title: Fmt.count(m.checkIns, 'check-in'),
              detail: 'People they let in by hand',
            ),
          if (role == Role.technician || m.fixed > 0)
            _Line(
              title: m.fixed == 1 ? '1 repair done' : '${m.fixed} repairs done',
              detail: m.open == 0
                  ? 'Nothing else is waiting'
                  : '${m.open} more in progress',
            ),
          if (money)
            _Line(
              title: 'Cost',
              detail: m.commission == 0
                  ? 'Pay for the month'
                  : '${Fmt.money(m.pay)} pay, ${Fmt.money(m.commission)} for sessions',
              amount: m.cost,
            ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.title, required this.detail, this.amount});

  final String title;
  final String detail;
  final int? amount;

  @override
  Widget build(BuildContext context) => KRow(
    title: title,
    subtitle: detail,
    trailing: amount == null
        ? null
        : Text(Fmt.money(amount!), style: KType.heading.tint(context.k.ink)),
  );
}
