import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'chat_bubble.dart';
import 'chat_composer.dart';
import 'chat_drafts.dart';
import 'chat_flight.dart';
import 'chat_header.dart';
import 'chat_lines.dart';
import 'chat_typing.dart';
import 'new_chat.dart';

/// A conversation with one person.
///
/// Words have weight here: what you send lifts off the field, flies to its
/// place and pushes the rest up.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.personId, this.heroTag});

  final String personId;

  /// The portrait that was tapped, when it is not the one in the list.
  final Object? heroTag;

  /// Hero tag of a person's portrait in the list of conversations.
  static String portraitOf(String id) => 'chat-$id';

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> with NewDay {
  final _scroll = ScrollController();
  final _typing = GlobalKey();

  /// Messages and days that have been on screen. Others make an entrance.
  Set<String>? _known;
  final Set<String> _newDays = {};
  final Map<String, Arrival> _arrivals = {};
  Launch? _launch;

  /// The message that shows its time.
  String? _open;

  /// Scrolled up into older messages.
  bool _away = false;
  int _missed = 0;
  Person? _me;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_watchScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _watchScroll() {
    final away = _scroll.hasClients && _scroll.offset > 140;
    if (away == _away) return;
    setState(() {
      _away = away;
      if (!away) _missed = 0;
    });
  }

  void _toLatest() {
    if (!_scroll.hasClients || _scroll.offset < 1) return;
    Motion.reduced(context)
        ? _scroll.jumpTo(0)
        : _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move);
  }

  void _send(String text, Launch? from) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _launch = from;
    final sent = attempt(
      context,
      () => ref.read(gymProvider.notifier).sendMessage(widget.personId, text),
    );
    if (!sent) _launch = null;
  }

  void _read() {
    if (!mounted) return;
    ref.read(gymProvider.notifier).readThread(widget.personId);
  }

  /// Notes which lines are new and where they come from.
  void _meet(List<ChatLine> lines) {
    final first = _known == null;
    final known = _known ??= {};
    for (final line in lines) {
      switch (line) {
        case DayLine(:final day):
          if (known.add(_dayId(day)) && !first) _newDays.add(_dayId(day));
        case MessageLine(:final message, :final mine):
          if (!known.add(message.id) || first) continue;
          if (!mine && _away) {
            _missed++;
            continue;
          }
          final k = context.k;
          _arrivals[message.id] = Arrival(
            from: mine
                ? _launch
                : Launch.of(
                    _typing,
                    color: k.surface,
                    radius: 20,
                    inset: ChatBubble.inset,
                  ),
          );
          if (mine) _launch = null;
      }
    }
  }

  static String _dayId(DateTime day) => 'day ${day.millisecondsSinceEpoch}';

  void _landed(String id) {
    if (mounted) setState(() => _arrivals.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final me = _me = ref.watch(meProvider) ?? _me;
    final other =
        ref.watch(gymProvider.select((g) => g.personOrNull(widget.personId))) ??
        ref.read(gymProvider).person(widget.personId);
    if (me == null) return ColoredBox(color: context.k.bg);
    if (me.id == other.id) return const _JustYou();

    ref.watch(gymProvider.select((g) => g.messages));
    final thread = ref.read(gymProvider).thread(me.id, other.id);
    final writing = ref.watch(
      typingProvider.select((t) => t.contains(other.id)),
    );
    final lines = chatLines(thread, me.id, writing: writing);
    _meet(lines);
    // What came in below the edge of the screen waits until you scroll down.
    if (!_away && thread.any((m) => m.from == other.id && !m.seen)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _read());
    }

    final k = context.k;
    return PhoneBars(
      darkBottom: k.isDark,
      child: Scaffold(
        backgroundColor: k.bg,
        // Built from the floor up, so that a bubble on its way is drawn above
        // the field it leaves and below the header.
        body: LayoutBuilder(
          builder: (context, box) => Column(
            verticalDirection: VerticalDirection.up,
            children: [
              if (other.active)
                ChatComposer(
                  hint: 'Write to ${other.firstName}',
                  // Small phone, keyboard up: leave some of the conversation.
                  lines: box.maxHeight < 420 ? 2 : 5,
                  draft: ref.read(chatDraftsProvider)[other.id] ?? '',
                  replies: quickReplies(me, other, thread),
                  onDraft: (words) => ref
                      .read(chatDraftsProvider.notifier)
                      .keep(other.id, words),
                  onSend: _send,
                )
              else
                const _Closed(),
              Expanded(
                child: ChatPage(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          // A tap next to the bubbles puts the keyboard away.
                          onTap: FocusScope.of(context).unfocus,
                          child: thread.isEmpty
                              ? _FirstWords(person: other)
                              : _list(lines, me, other, writing),
                        ),
                      ),
                      Positioned(
                        right: KScreen.pagePadding(context).right,
                        bottom: 10,
                        child: _ToLatest(
                          show: _away,
                          missed: _missed,
                          onTap: _toLatest,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ChatHeader(
                person: other,
                me: me,
                heroTag: widget.heroTag ?? ChatScreen.portraitOf(other.id),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(List<ChatLine> lines, Person me, Person other, bool writing) {
    final latest = lines
        .whereType<MessageLine>()
        .where((l) => l.mine)
        .lastOrNull
        ?.message
        .id;
    final places = {
      for (final (i, line) in lines.reversed.indexed) _keyOf(line): i + 1,
    };
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      // Bubbles fly in from outside the list.
      clipBehavior: _arrivals.isEmpty ? Clip.hardEdge : Clip.none,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: KScreen.pagePadding(context).copyWith(top: 16, bottom: 14),
      itemCount: lines.length + 1,
      findChildIndexCallback: (key) => places[key],
      itemBuilder: (context, i) {
        if (i == 0) {
          return TypingBubble(
            on: writing,
            name: other.firstName,
            boxKey: _typing,
          );
        }
        final line = lines[lines.length - i];
        return switch (line) {
          DayLine(:final day) => Center(
            key: _keyOf(line),
            child: DayMark(day, fresh: _newDays.contains(_dayId(day))),
          ),
          MessageLine(:final message, :final mine) => ChatBubble(
            key: _keyOf(line),
            line: line,
            name: mine ? 'You' : other.firstName,
            open: _open == message.id,
            latest: latest == message.id,
            arrival: _arrivals[message.id],
            onLanded: () => _landed(message.id),
            onTap: () =>
                setState(() => _open = _open == message.id ? null : message.id),
          ),
        };
      },
    );
  }

  static Key _keyOf(ChatLine line) => ValueKey(switch (line) {
    DayLine(:final day) => _dayId(day),
    MessageLine(:final message) => message.id,
  });
}

/// Back down to the newest message, with how many came in meanwhile.
class _ToLatest extends StatelessWidget {
  const _ToLatest({
    required this.show,
    required this.missed,
    required this.onTap,
  });

  final bool show;
  final int missed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: show ? 1 : 0,
      mass: Mass.kg5,
      builder: (context, v, child) => v <= .01
          ? const SizedBox.shrink()
          : Opacity(
              opacity: v.clamp(0, 1),
              child: Transform.translate(
                offset: Offset(0, 50 * (1 - v)),
                child: child,
              ),
            ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: k.isDark ? .5 : .18),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: KIconButton(
              Ph.arrowDown,
              label: missed > 0
                  ? '${Fmt.count(missed, 'new message')}. Go to the latest'
                  : 'Go to the latest message',
              background: k.raised,
              onPressed: onTap,
            ),
          ),
          if (missed > 0)
            Positioned(top: -4, right: -4, child: CountBadge(missed)),
        ],
      ),
    );
  }
}

/// A conversation that has not started: who they are, in their own words.
class _FirstWords extends StatelessWidget {
  const _FirstWords({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Center(
      child: SingleChildScrollView(
        reverse: true,
        padding: const EdgeInsets.symmetric(horizontal: 44, vertical: Gap.lg),
        child: Reveal(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LivingAvatar(look: person.look, size: 116, label: person.name),
              const V(Gap.lg),
              Text(
                person.active
                    ? 'Say hello to ${person.firstName}'
                    : 'Nobody here any more',
                textAlign: TextAlign.center,
                style: KType.title.tint(k.ink),
              ),
              if (person.active && person.bio.isNotEmpty) ...[
                const V(6),
                Text(
                  person.bio,
                  textAlign: TextAlign.center,
                  style: KType.body.tint(k.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Stands where the field would be when the other account is closed.
class _Closed extends StatelessWidget {
  const _Closed();

  @override
  Widget build(BuildContext context) => Padding(
    padding:
        KScreen.pagePadding(context) +
        EdgeInsets.only(
          top: Gap.md,
          bottom: math.max(MediaQuery.paddingOf(context).bottom, Gap.lg),
        ),
    child: Text(
      'This account is closed, so nobody would read a new message.',
      textAlign: TextAlign.center,
      style: KType.caption.tint(context.k.muted),
    ),
  );
}

/// Someone opened a conversation with themselves.
class _JustYou extends ConsumerWidget {
  const _JustYou();

  @override
  Widget build(BuildContext context, WidgetRef ref) => KScreen(
    children: [
      EmptyState(
        title: 'This is you',
        body: 'You can write to anyone else at the club.',
        action: 'Pick someone',
        onAction: () => startConversation(context, ref, replace: true),
      ),
    ],
  );
}
