import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'words.dart';

/// How a member's plan stands, in a few words, and whether that is a problem.
({String words, Tone tone}) planWords(GymState g, String id, DateTime t) {
  final m = g.memberships[id];
  final plan = g.planOf(id)?.name ?? 'Plan';
  if (m == null) return (words: 'No plan', tone: Tone.neutral);
  return switch (m.stateAt(t)) {
    MembershipState.frozen => (
      words: switch (m.frozenUntil) {
        final until? => '$plan, paused until ${unbroken(Fmt.date(until))}',
        null => '$plan, paused',
      },
      tone: Tone.neutral,
    ),
    MembershipState.expired || MembershipState.cancelled => (
      words: '$plan, ended ${Fmt.ago(m.end)}',
      tone: Tone.bad,
    ),
    _ when m.cancelled => (
      words: '$plan, cancelled, ends ${dayWords(m.end)}',
      tone: Tone.warn,
    ),
    MembershipState.endingSoon when !m.autoRenew => (
      words: '$plan, ends ${dayWords(m.end)}',
      tone: Tone.warn,
    ),
    MembershipState.endingSoon => (
      words: '$plan, renews ${dayWords(m.end)}',
      tone: Tone.neutral,
    ),
    _ => (
      words: '$plan, ${Fmt.count(daysBetween(t, m.end), 'day')} left',
      tone: Tone.neutral,
    ),
  };
}

/// One member: who they are, whether they are here, and how their plan stands.
class MemberRow extends StatelessWidget {
  const MemberRow({
    super.key,
    required this.who,
    required this.words,
    required this.tone,
    required this.inside,
    required this.onTap,
    this.trailing,
  });

  final Person who;
  final String words;
  final Tone tone;
  final bool inside;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      scale: .985,
      radius: 16,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            PersonAvatar(look: who.look, size: 46, present: inside),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    who.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.size(16).tint(k.ink),
                  ),
                  const V(1),
                  Text(
                    words,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption
                        .weight(tone == Tone.neutral ? 480 : 600)
                        .tint(tone.ink(k)),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const H(Gap.sm), trailing!],
          ],
        ),
      ),
    );
  }
}
