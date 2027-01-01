import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../today/words.dart';
import 'roster_state.dart';

/// What to do with someone on the list.
enum PersonChoice { tick, untick, passOn, write, open }

/// Shows who someone is and what you can do. Returns what was picked.
///
/// [passTo] is the first person in line, when the spot can be given away.
Future<PersonChoice?> showPerson(
  BuildContext context,
  Attendee person, {
  required bool canTick,
  required bool canOpen,
  Person? passTo,
}) => showKSheet<PersonChoice>(
  context,
  builder: (_) => _PersonSheet(
    person: person,
    canTick: canTick,
    canOpen: canOpen,
    passTo: passTo,
  ),
);

class _PersonSheet extends ConsumerWidget {
  const _PersonSheet({
    required this.person,
    required this.canTick,
    required this.canOpen,
    required this.passTo,
  });

  final Attendee person;
  final bool canTick;
  final bool canOpen;
  final Person? passTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final who = person.who;
    final profile = gym.profileOf(who.id);
    final classes = gym.sessions
        .where((s) => s.attended.contains(who.id))
        .length;
    void pick(PersonChoice c) => Navigator.pop(context, c);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            LivingAvatar(look: who.look, size: 84, label: who.name),
            const H(Gap.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(who.name, style: KType.title.tint(k.ink)),
                  const V(3),
                  Text(
                    person.newFor == null
                        ? '${profile.goal.label}, ${profile.level.short.toLowerCase()}'
                        : sentence(newWords(who, person.newFor ?? 0)),
                    style: KType.body.tint(k.muted),
                  ),
                  if (classes > 0)
                    Text(
                      '${Fmt.count(classes, 'class', 'classes')} in the last weeks',
                      style: KType.body.tint(k.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (person.note.isNotEmpty) ...[
          const V(Gap.lg),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: k.warnSoft,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(Ph.bandaidsFill, size: 21, color: k.warn),
                const H(Gap.md),
                Expanded(
                  child: Text(person.note, style: KType.strong.tint(k.ink)),
                ),
              ],
            ),
          ),
        ],
        const V(Gap.lg),
        KGroup(
          indent: 70,
          children: [
            if (canTick)
              KRow(
                title: person.here ? 'Not here after all' : 'Mark as here',
                leading: IconWell(
                  person.here ? Ph.arrowCounterClockwise : Ph.check,
                  tone: person.here ? Tone.neutral : Tone.good,
                ),
                showCaret: false,
                onTap: () =>
                    pick(person.here ? PersonChoice.untick : PersonChoice.tick),
              ),
            if (passTo case final next?)
              KRow(
                title: 'Give the spot to ${next.firstName}',
                subtitle: 'First in line. They get a notice.',
                leading: const IconWell(Ph.swap),
                showCaret: false,
                onTap: () => pick(PersonChoice.passOn),
              ),
            KRow(
              title: 'Write to ${who.firstName}',
              leading: const IconWell(Ph.chatCircle),
              onTap: () => pick(PersonChoice.write),
            ),
            if (canOpen)
              KRow(
                title: 'Open their page',
                leading: const IconWell(Ph.userCircle),
                onTap: () => pick(PersonChoice.open),
              ),
          ],
        ),
      ],
    );
  }
}
