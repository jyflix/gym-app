import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'inbox_floor.dart';
import 'inbox_row.dart';
import 'new_chat.dart';
import 'presence.dart';

/// All conversations of the signed-in person. A tab for trainers and the
/// nutritionist, and a pushed screen for everyone else.
///
/// People who are in the club stand on the floor at the top. A new message
/// lifts its conversation to the first place.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> with NewDay {
  String _query = '';

  /// Which portrait of a person flies to the conversation: the one on the
  /// floor, or the one in the list.
  bool _fromFloor = false;

  void _open(String id, {bool fromFloor = false}) {
    setState(() => _fromFloor = fromFloor);
    context.push('/chat/$id');
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final isTab = !(ModalRoute.of(context)?.canPop ?? false);
    final unread = ref.watch(
      gymProvider.select((g) => g.unreadMessages(me.id)),
    );
    return KScreen(
      title: 'Inbox',
      subtitle: unread == 0
          ? 'You have read everything.'
          : Fmt.count(unread, 'new message'),
      leading: isTab ? const MeButton() : null,
      actions: [
        BarAction(
          Ph.notePencil,
          'Write to someone',
          () => startConversation(context, ref),
        ),
        if (isTab) bell(context, ref),
      ],
      hero: InboxFloor(
        me: me,
        fly: _fromFloor,
        onTap: (id) => _open(id, fromFloor: true),
      ),
      gap: Gap.lg,
      children: [
        KSearchField(
          hint: 'Find a person or a message',
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        _Conversations(
          me: me,
          query: _query,
          fly: !_fromFloor,
          onOpen: _open,
          onNew: () => startConversation(context, ref),
        ),
      ],
    );
  }
}

class _Conversations extends ConsumerWidget {
  const _Conversations({
    required this.me,
    required this.query,
    required this.fly,
    required this.onOpen,
    required this.onNew,
  });

  final Person me;
  final String query;
  final bool fly;
  final ValueChanged<String> onOpen;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref
      ..watch(gymProvider.select((g) => g.messages))
      ..watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    final threads = gym.threadsOf(me.id);
    if (threads.isEmpty && query.isEmpty) {
      return EmptyState(
        title: 'No messages yet',
        body: me.role.isStaff
            ? 'Write to a member or someone from the team.'
            : 'Ask the team anything. They like questions.',
        action: 'Write to someone',
        onAction: onNew,
      );
    }

    final rows = query.isEmpty
        ? [
            for (final t in threads)
              InboxEntry(person: t.other, last: t.last, unread: t.unread),
          ]
        : findConversations(gym, me, query);
    if (rows.isEmpty) {
      return EmptyState(
        title: 'Nothing found',
        body: 'No person and no message has "$query" in it.',
        action: 'Show all people',
        onAction: onNew,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: context.k.surface,
        child: Column(
          // Built from the bottom up, so the conversation that moves to the top
          // passes in front of the others.
          verticalDirection: VerticalDirection.up,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in rows.indexed.toList().reversed)
              Glide(
                key: ValueKey(row.person.id),
                lifts: true,
                child: InboxRow(
                  entry: row,
                  me: me,
                  first: i == 0,
                  fly: fly,
                  onTap: () => onOpen(row.person.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Conversations with [query] in the name or in a message, then people you have
/// not written to yet.
List<InboxEntry> findConversations(GymState gym, Person me, String query) {
  final q = query.toLowerCase();
  bool named(Person p) => p.name.toLowerCase().contains(q);
  final threads = gym.threadsOf(me.id);
  final known = {for (final t in threads) t.other.id};
  return [
    for (final t in threads)
      if (named(t.other))
        InboxEntry(person: t.other, last: t.last, unread: t.unread)
      else if (gym
              .thread(me.id, t.other.id)
              .where((m) => m.text.toLowerCase().contains(q))
              .lastOrNull
          case final hit?)
        InboxEntry(person: t.other, last: hit, unread: t.unread),
    for (final p in contactsOf(gym, me))
      if (!known.contains(p.id) && named(p)) InboxEntry(person: p),
  ];
}
