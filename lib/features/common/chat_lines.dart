import '../../core/core.dart';
import '../../data/data.dart';

/// What a conversation shows, from top to bottom.
sealed class ChatLine {
  const ChatLine();
}

/// Opens a new day.
class DayLine extends ChatLine {
  const DayLine(this.day);

  final DateTime day;
}

/// One message. Messages sent shortly after each other stick together.
class MessageLine extends ChatLine {
  const MessageLine(
    this.message, {
    required this.mine,
    required this.opens,
    required this.closes,
    required this.seen,
  });

  final Message message;
  final bool mine;

  /// Whether it is the first and the last of its bunch.
  final bool opens;
  final bool closes;

  /// The other person has read it, or has answered since.
  final bool seen;
}

/// Turns messages (oldest first) into lines, as [me] sees them. While the other
/// person is [writing] they have read everything.
List<ChatLine> chatLines(
  List<Message> thread,
  String me, {
  bool writing = false,
}) {
  final lines = <ChatLine>[];
  // Nobody answers what they have not read.
  final answered = thread.lastIndexWhere((m) => m.from != me);
  for (final (i, m) in thread.indexed) {
    final before = i == 0 ? null : thread[i - 1];
    final after = i == thread.length - 1 ? null : thread[i + 1];
    if (before == null || !sameDay(before.at, m.at)) {
      lines.add(DayLine(dayOf(m.at)));
    }
    final mine = m.from == me;
    lines.add(
      MessageLine(
        m,
        mine: mine,
        opens: !_together(before, m),
        closes: !_together(m, after),
        seen: mine && (writing || m.seen || i < answered),
      ),
    );
  }
  return lines;
}

bool _together(Message? a, Message? b) =>
    a != null &&
    b != null &&
    a.from == b.from &&
    sameDay(a.at, b.at) &&
    b.at.difference(a.at).inMinutes < 5;

/// Short answers that fit what was said last, and both sides of the desk.
/// Until you have said something, they help you to start.
List<String> quickReplies(Person me, Person other, List<Message> thread) {
  final last = thread.lastOrNull;
  if (last != null && last.from == other.id && last.text.endsWith('?')) {
    return const ['Yes', 'Not today', 'Let me check', 'Call me'];
  }
  if (!thread.any((m) => m.from == me.id)) return _openers(me, other);
  return const ['See you there', 'Running late', 'On my way', 'Thank you'];
}

List<String> _openers(Person me, Person other) {
  if (me.role.isStaff) {
    return other.role.isStaff
        ? const ['Have a minute?', 'Can we swap shifts?', 'All good today?']
        : const ['How did it go?', 'See you this week?', 'How do you feel?'];
  }
  return switch (other.role) {
    Role.trainer => const [
      'Can we book a session?',
      'Is my weight too heavy?',
      'My knee hurts a little',
    ],
    Role.nutritionist => const [
      'What should I eat before training?',
      'A good snack for work?',
      'Can we talk this week?',
    ],
    Role.reception => const [
      'Is the sauna open late?',
      'Can I get a tour?',
      'I forgot something',
    ],
    _ => const ['Hi!', 'See you at the gym', 'Well done today'],
  };
}

/// How heavy words are. Long ones travel slower and land harder.
Mass weightOf(String text) => switch (text.length) {
  < 14 => Mass.kg5,
  < 110 => Mass.kg15,
  _ => Mass.kg25,
};
