import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../member/bills.dart';
import '../member/door.dart';
import '../member/renew_sheet.dart';
import 'verdict.dart';

/// What came out of a [Fix].
enum Fixed {
  /// It is done, and nobody went through the gate for it.
  done,

  /// They are in now.
  letIn,

  /// They are out now.
  letOut,

  /// Nothing changed.
  nothing,
}

/// What the button for [verdict] says.
String fixLabel(Verdict verdict, {bool atTheGate = true}) {
  final fix = verdict.fix;
  final bill = verdict.bill;
  if (fix == null) return '';
  if (fix == Fix.payBill && bill != null) {
    return 'Take ${Fmt.money(bill.amount)} and ${atTheGate ? 'let in' : 'renew'}';
  }
  return atTheGate ? fix.atTheGate : fix.label;
}

/// Gets someone past a gate that stays shut: takes the payment, resumes the
/// plan, or whatever it needs. With [atTheGate] they come in right after it, when
/// nothing else is in the way.
Future<Fixed> applyFix(
  BuildContext context,
  WidgetRef ref,
  Verdict verdict, {
  bool atTheGate = true,
}) async {
  final who = verdict.person;
  if (who == null) return Fixed.nothing;
  final store = ref.read(gymProvider.notifier);

  Fixed open() {
    final gym = ref.read(gymProvider);
    final same = gym.person(who.id);
    return attempt(context, () => store.open(gym, same))
        ? Fixed.letIn
        : Fixed.nothing;
  }

  switch (verdict.fix) {
    case null:
      return Fixed.nothing;
    case Fix.checkOut:
      return await letOut(context, ref, who) ? Fixed.letOut : Fixed.nothing;
    case Fix.letIn || Fix.letInAnyway:
      return open();
    case Fix.resume:
      if (!attempt(context, () => store.resumePlan(memberId: who.id))) {
        return Fixed.nothing;
      }
    case Fix.switchOn:
      if (!attempt(context, () => store.setActive(who.id, active: true))) {
        return Fixed.nothing;
      }
    case Fix.renew || Fix.pickPlan:
      if (await sellPlan(context, ref, who) == null) return Fixed.nothing;
    case Fix.payBill:
      final bill = verdict.bill;
      if (bill == null || await takeBill(context, ref, bill) == null) {
        return Fixed.nothing;
      }
    case Fix.signUp:
      final joined = await signUp(context, ref, who);
      if (!joined || !context.mounted) return Fixed.nothing;
      // The sign-up may have checked them in already.
      if (ref.read(gymProvider).isInside(who.id)) return Fixed.letIn;
      return Fixed.done;
  }
  if (!context.mounted) return Fixed.nothing;
  // Their plan may have ended in the meantime, or is not for this time of day,
  // so the gate looks again.
  final gym = ref.read(gymProvider);
  final opens = judge(gym, gym.person(who.id), now()).opens;
  return atTheGate && opens ? open() : Fixed.done;
}

/// Makes a member of [who], who has an account already. The front desk does it
/// with the plate, everyone else with a list of plans. Returns whether they
/// joined.
Future<bool> signUp(BuildContext context, WidgetRef ref, Person who) async {
  final lead = ref.read(gymProvider).leadOf(who.id);
  if (lead == null || ref.read(roleProvider) != Role.reception) {
    return await sellPlan(context, ref, who) != null;
  }
  await context.push('/desk/join?lead=${lead.id}');
  return context.mounted &&
      ref.read(gymProvider).person(who.id).role == Role.member;
}
