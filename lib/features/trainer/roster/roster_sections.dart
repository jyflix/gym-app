import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../today/words.dart';
import 'roster_state.dart';

/// Injuries first, then people who are new to the club.
class KeepInMind extends StatelessWidget {
  const KeepInMind({super.key, required this.people, required this.onTap});

  final List<Attendee> people;
  final ValueChanged<Attendee> onTap;

  /// Whether there is anything to say about these people.
  static bool any(List<Attendee> people) =>
      people.any((p) => p.note.isNotEmpty || p.newFor != null);

  @override
  Widget build(BuildContext context) {
    final sorted = [
      for (final p in people)
        if (p.note.isNotEmpty) p,
      for (final p in people)
        if (p.note.isEmpty && p.newFor != null) p,
    ];
    return Section(
      title: 'Keep in mind',
      child: KGroup(
        indent: 72,
        children: [
          for (final p in sorted)
            KRow(
              title: p.who.name,
              subtitle: p.note.isEmpty
                  ? sentence(newWords(p.who, p.newFor ?? 0))
                  : p.note,
              subtitleLines: 4,
              leading: PersonAvatar(look: p.who.look),
              trailing: Icon(
                p.note.isEmpty ? Ph.handWavingFill : Ph.bandaidsFill,
                size: 20,
                color: p.note.isEmpty
                    ? context.k.accentInk
                    : Tone.warn.ink(context.k),
              ),
              onTap: () => onTap(p),
            ),
        ],
      ),
    );
  }
}

/// People waiting for a spot, in order.
class WaitingLine extends ConsumerWidget {
  const WaitingLine({
    super.key,
    required this.ids,
    required this.phase,
    required this.inside,
    required this.room,
    required this.onLetIn,
    required this.onTap,
  });

  final List<String> ids;
  final RosterPhase phase;

  /// Ids of people who are in the building.
  final Set<String> inside;

  /// How many more people fit in the room right now.
  final int room;

  /// Null when this is not ours to decide.
  final ValueChanged<Person>? onLetIn;
  final ValueChanged<Person> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final open = phase.counts && onLetIn != null;
    return Section(
      title: Fmt.count(ids.length, 'person in line', 'people in line'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KGroup(
            indent: 72,
            children: [
              for (final (i, p) in ids.map(gym.person).indexed)
                KRow(
                  key: ValueKey(p.id),
                  title: p.name,
                  subtitle: '${place(i + 1)} in line',
                  leading: PersonAvatar(
                    look: p.look,
                    present: inside.contains(p.id),
                  ),
                  trailing: open
                      ? KButton(
                          'Let in',
                          size: KButtonSize.small,
                          kind: KButtonKind.tonal,
                          haptic: Haptic.medium,
                          onPressed: room > 0 ? () => onLetIn!(p) : null,
                        )
                      : null,
                  onTap: () => onTap(p),
                ),
            ],
          ),
          const V(Gap.sm),
          Text(switch (phase) {
            RosterPhase.ahead => 'The first one moves up as soon as someone cancels. They get a notice.',
            _ when room <= 0 => 'The room is full, so nobody else fits in.',
            _ =>
              '${Fmt.count(room, 'spot is', 'spots are')} still empty. Let someone in when it is time to start.',
          }, style: KType.caption.tint(k.muted)),
        ],
      ),
    );
  }
}

/// People who reached something with this class.
class Wins extends StatelessWidget {
  const Wins({super.key, required this.wins});

  final List<Win> wins;

  static const _most = 4;

  @override
  Widget build(BuildContext context) => Section(
    title: 'Worth a word',
    child: KGroup(
      indent: 72,
      children: [
        for (final w in wins.take(_most))
          KRow(
            title: w.who.name,
            subtitle: winWords(w),
            leading: PersonAvatar(look: w.who.look),
            trailing: Icon(Ph.chatCircle, size: 20, color: context.k.accentInk),
            onTap: () => context.push('/chat/${w.who.id}'),
          ),
      ],
    ),
  );
}

/// People who had a spot and were not there. A message brings them back.
class MissedIt extends StatelessWidget {
  const MissedIt({super.key, required this.people});

  final List<Attendee> people;

  @override
  Widget build(BuildContext context) => Section(
    title: 'Who missed it',
    child: KGroup(
      indent: 72,
      children: [
        for (final p in people)
          KRow(
            title: p.who.name,
            leading: PersonAvatar(look: p.who.look),
            trailing: Icon(Ph.chatCircle, size: 20, color: context.k.accentInk),
            onTap: () => context.push('/chat/${p.who.id}'),
          ),
      ],
    ),
  );
}

/// Whose class this is, when it is someone else's.
class TaughtBy extends StatelessWidget {
  const TaughtBy({super.key, required this.coach});

  final Person coach;

  @override
  Widget build(BuildContext context) => KGroup(
    children: [
      KRow(
        title: '${coach.firstName} teaches this one',
        subtitle: 'You can read along.',
        leading: PersonAvatar(look: coach.look),
        trailing: Icon(Ph.chatCircle, size: 20, color: context.k.accentInk),
        onTap: () => context.push('/chat/${coach.id}'),
      ),
    ],
  );
}
