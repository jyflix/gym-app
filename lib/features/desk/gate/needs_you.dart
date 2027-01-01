import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../member/door.dart';
import '../member/plan_words.dart';
import '../members/member_filter.dart';
import '../scan/verdict_body.dart';

/// Only what is waiting for the front desk. A row goes as soon as it is dealt
/// with.
class NeedsYou extends ConsumerWidget {
  const NeedsYou({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    ref
      ..watch(gymProvider.select((_) => dayOf(now())))
      ..watch(gymProvider.select((g) => g.leads))
      // Nobody comes for a class that is called off.
      ..watch(gymProvider.select((g) => g.sessions))
      ..watch(gymProvider.select((g) => g.memberships))
      ..watch(gymProvider.select((g) => g.invoices))
      ..watch(gymProvider.select((g) => g.messages))
      ..watch(gymProvider.select((g) => g.handover));
    bool can(Permission p) => ref.watch(canProvider(p));
    final gym = ref.read(gymProvider);
    final trials = can(Permission.manageLeads) ? gym.trialsOn(now()) : <Lead>[];
    final asked = [
      for (final t in gym.threadsOf(me))
        if (t.unread > 0) t,
    ];
    final sees = can(Permission.viewMembers);
    final ending = sees ? membersFor(gym, MemberFilter.ending) : <Person>[];
    final bills = can(Permission.takePayments)
        ? gym.openInvoices()
        : <Invoice>[];

    void show(MemberFilter filter) {
      ref.read(memberFilterProvider.notifier).show(filter);
      context.go('/desk/members');
    }

    final rows = [
      for (final lead in trials) _Trial(lead: lead),
      for (final t in asked.take(2))
        KRow(
          title: t.other.name,
          subtitle: t.last.text,
          leading: PersonAvatar(look: t.other.look),
          onTap: () => context.push('/chat/${t.other.id}'),
        ),
      if (asked.length > 2)
        KRow(
          title: '${asked.length - 2} more unread messages',
          leading: const IconWell(
            Ph.chatCircleFill,
            tone: Tone.accent,
            size: 44,
          ),
          onTap: () => context.push('/inbox'),
        ),
      if (bills.isNotEmpty)
        KRow(
          title: Fmt.count(bills.length, 'unpaid bill'),
          subtitle: _billWords(bills),
          leading: const IconWell(Ph.receiptFill, tone: Tone.accent, size: 44),
          onTap: () => show(MemberFilter.unpaid),
        ),
      if (ending.isNotEmpty)
        KRow(
          title: ending.length == 1
              ? 'One plan ends this week'
              : '${ending.length} plans end this week',
          subtitle: _endingWords(gym, ending),
          leading: const IconWell(
            Ph.hourglassMediumFill,
            tone: Tone.accent,
            size: 44,
          ),
          onTap: () => show(MemberFilter.ending),
        ),
      if (can(Permission.checkIn)) _Handover(notes: gym.handover),
    ];
    final waiting =
        trials.length +
        asked.length +
        (bills.isEmpty ? 0 : 1) +
        (ending.isEmpty ? 0 : 1);
    return Section(
      title: waiting == 0 ? 'Nothing is waiting' : 'Waiting for you',
      child: KGroup(indent: 72, children: rows),
    );
  }

  static String _billWords(List<Invoice> bills) {
    final sum = bills.fold(0, (s, b) => s + b.amount);
    final late = bills.where((b) => b.isLate(now())).length;
    return late == 0
        ? '${Fmt.money(sum)} in all'
        : '${Fmt.money(sum)} in all, $late late';
  }

  static String _endingWords(GymState gym, List<Person> people) {
    final first = people.first;
    final end = gym.memberships[first.id]?.end ?? now();
    final next = '${first.firstName} ${onDay(end)}';
    return people.length == 1 ? next : '$next is the first';
  }
}

/// Someone who comes to try the club today.
class _Trial extends ConsumerWidget {
  const _Trial({required this.lead});

  final Lead lead;

  void _arrived(BuildContext context, WidgetRef ref) {
    final who = ref.read(gymProvider).personOrNull(lead.personId);
    if (who != null) {
      checkInByHand(context, ref, who);
      return;
    }
    // No account yet, so there is nobody to check in. Their sign-up moves on.
    final store = ref.read(gymProvider.notifier);
    final name = Fmt.firstName(lead.name);
    attempt(
      context,
      () => store.moveLead(lead.id, LeadStage.visited),
      done: '$name is here. Show them around.',
      icon: Ph.handWavingFill,
      action: 'Undo',
      onAction: () => laterFromToast(
        context,
        () => store.moveLead(lead.id, LeadStage.trial),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final at = lead.trialAt ?? now();
    final late = now().difference(at).inMinutes > 20;
    return KRow(
      title: lead.name,
      subtitle: late
          ? 'First visit, was due at ${Fmt.time(at)}'
          : 'First visit at ${Fmt.time(at)}',
      subtitleTone: late ? Tone.warn : null,
      leading: const IconWell(Ph.handWavingFill, tone: Tone.accent, size: 44),
      trailing: KButton(
        'Check in',
        kind: KButtonKind.tonal,
        size: KButtonSize.small,
        onPressed: () => _arrived(context, ref),
      ),
      onTap: () => context.push('/desk/lead/${lead.id}'),
    );
  }
}

/// What the last shift left, or a place for a note to the next one.
class _Handover extends StatelessWidget {
  const _Handover({required this.notes});

  final List<HandoverNote> notes;

  @override
  Widget build(BuildContext context) {
    final open = [
      for (final n in notes)
        if (!n.done) n,
    ];
    return KRow(
      title: open.isEmpty
          ? 'Leave a note for the next shift'
          : Fmt.count(open.length, 'handover note'),
      subtitle: open.firstOrNull?.text,
      subtitleLines: 1,
      leading: IconWell(
        Ph.notePencilFill,
        tone: open.isEmpty ? Tone.neutral : Tone.accent,
        size: 44,
      ),
      onTap: () => context.push('/desk/handover'),
    );
  }
}
