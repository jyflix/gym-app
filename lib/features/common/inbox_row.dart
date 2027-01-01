import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'chat_drafts.dart';
import 'chat_typing.dart';
import 'new_chat.dart';
import 'presence.dart';

/// Someone to talk to, with the last thing that was said, if any.
class InboxEntry {
  const InboxEntry({required this.person, this.last, this.unread = 0});

  final Person person;
  final Message? last;
  final int unread;
}

/// One conversation in the list.
class InboxRow extends ConsumerWidget {
  const InboxRow({
    super.key,
    required this.entry,
    required this.me,
    required this.first,
    required this.fly,
    required this.onTap,
  });

  final InboxEntry entry;
  final Person me;

  /// Leaves out the hairline on top.
  final bool first;

  /// Whether this portrait carries over to the conversation.
  final bool fly;
  final VoidCallback onTap;

  static String _when(DateTime t) => switch (daysBetween(t, now())) {
    0 => Fmt.time(t),
    1 => 'Yesterday',
    < 7 => Fmt.shortWeekday(t),
    _ => '${t.day} ${Fmt.shortMonth(t)}',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final person = entry.person;
    final last = entry.last;
    final fresh = entry.unread > 0;
    final here = ref.watch(
      gymProvider.select((g) => person.active && presenceOf(g, person).here),
    );
    final writing = ref.watch(
      typingProvider.select((t) => t.contains(person.id)),
    );
    final draft = ref.watch(chatDraftsProvider.select((d) => d[person.id]));
    final line = draft != null
        ? 'Not sent: ${draft.trim()}'
        : last == null
        ? noteOn(ref.read(gymProvider), person)
        : last.from == me.id
        ? 'You: ${last.text}'
        : last.text;
    return ColoredBox(
      color: k.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!first)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 78),
              child: ColoredBox(
                color: k.line,
                child: const SizedBox(height: 1),
              ),
            ),
          Pressable(
            onTap: onTap,
            scale: .985,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
              child: Row(
                children: [
                  HeroMode(
                    enabled: fly,
                    child: Hero(
                      tag: 'chat-${person.id}',
                      child: PersonAvatar(
                        look: person.look,
                        size: 52,
                        present: here,
                      ),
                    ),
                  ),
                  const H(Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KType.strong
                                    .weight(fresh ? 720 : 620)
                                    .tint(k.ink),
                              ),
                            ),
                            if (last != null) ...[
                              const H(Gap.sm),
                              Text(
                                _when(last.at),
                                style: KType.caption.tint(
                                  fresh ? k.accentInk : k.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const V(3),
                        Row(
                          children: [
                            Expanded(
                              child: writing
                                  ? const _Writing()
                                  : Text(
                                      line,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: KType.caption
                                          .size(14)
                                          .weight(fresh ? 580 : 460)
                                          .tint(
                                            draft != null
                                                ? k.accentInk
                                                : fresh
                                                ? k.ink
                                                : k.muted,
                                          ),
                                    ),
                            ),
                            if (fresh) ...[
                              const H(Gap.sm),
                              CountBadge(
                                entry.unread,
                                color: k.accent,
                                onColor: k.onAccent,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Writing extends StatelessWidget {
  const _Writing();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const BouncingPlates(size: 9),
      const H(Gap.xs),
      Flexible(
        child: Text(
          'writing',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KType.caption.size(14).tint(context.k.muted),
        ),
      ),
    ],
  );
}
