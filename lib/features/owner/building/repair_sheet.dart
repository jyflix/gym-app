import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'building_words.dart';

/// Everything about one repair. The owner can move it up, or ask about it.
Future<void> showRepair(BuildContext context, Ticket ticket) =>
    showKSheet<void>(
      context,
      title: ticket.title,
      builder: (context) => _Repair(id: ticket.id),
    );

class _Repair extends ConsumerWidget {
  const _Repair({required this.id});

  final String id;

  void _hurry(BuildContext context, WidgetRef ref, Ticket t) {
    final store = ref.read(gymProvider.notifier);
    final before = t.priority;
    attempt(
      context,
      () {
        store
          ..setPriority(t.id, Priority.urgent)
          ..tellRole(
            Role.technician,
            'Urgent now: ${t.title}',
            body: '${store.me.firstName} moved it to the top of the list.',
            kind: NoticeKind.repair,
            route: '/tech/job/${t.id}',
          );
      },
      done: 'It is at the top of the list now',
      action: 'Undo',
      onAction: () => store.setPriority(t.id, before),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final ticket = ref.watch(gymProvider.select((g) => g.ticket(id)));
    ref.watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    final may = ref.watch(canProvider(Permission.manageTickets));
    if (ticket == null) {
      return Text('This job is gone.', style: KType.body.tint(k.muted));
    }
    final t = ticket;
    final tech =
        gym.personOrNull(t.assigneeId) ??
        gym.withRole(Role.technician).firstOrNull;
    final reporter = gym.person(t.reporterId);
    final urgent = t.priority == Priority.urgent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            StatusTag(
              t.isOpen ? t.priority.label : 'Fixed',
              tone: !t.isOpen
                  ? Tone.good
                  : urgent
                  ? Tone.bad
                  : Tone.neutral,
              icon: !t.isOpen
                  ? Ph.checkCircleFill
                  : urgent
                  ? Ph.warningFill
                  : Ph.clockFill,
            ),
            if (t.isOpen) StatusTag(stateOfJob(t, gym)),
            if (t.cost > 0)
              StatusTag('${Fmt.money(t.cost)} in parts', icon: Ph.coinsFill),
          ],
        ),
        const V(Gap.lg),
        KGroup(
          indent: 66,
          children: [
            _Step(
              who: reporter,
              text: t.detail.isEmpty ? 'Reported it.' : t.detail,
              at: t.opened,
            ),
            for (final u in t.updates)
              _Step(who: gym.person(u.by), text: u.text, at: u.at),
          ],
        ),
        Effect(
          t.isOpen && urgent
              ? 'It is at the top of ${tech == null ? 'the' : '${tech.firstName}\'s'} list.'
              : null,
        ),
        const V(Gap.xl),
        if (t.isOpen && may && !urgent) ...[
          KButton(
            'Make it urgent',
            icon: Ph.arrowFatLineUp,
            expand: true,
            onPressed: () => _hurry(context, ref, t),
          ),
          const V(Gap.sm),
        ],
        if (tech != null)
          KButton(
            'Write to ${tech.firstName}',
            icon: Ph.chatCircle,
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              router.push('/chat/${tech.id}');
            },
          ),
      ],
    );
  }
}

/// Something someone did about it.
class _Step extends StatelessWidget {
  const _Step({required this.who, required this.text, required this.at});

  final Person who;
  final String text;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonAvatar(look: who.look, size: 40),
          const H(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: KType.body.size(15).tint(k.ink)),
                const V(3),
                Text(
                  '${who.firstName}, ${Fmt.ago(at)}',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
