import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'note_strip.dart';

/// Who is at the desk next, in words: "Nisha starts tomorrow at 2:00 pm."
String nextShift(GymState gym, String me, DateTime at) {
  ({Person who, DateTime start})? next;
  for (final who in gym.withRole(Role.reception)) {
    final work = gym.staff[who.id];
    if (who.id == me || !who.active || work == null) continue;
    for (var d = 0; d < 8; d++) {
      final start = DateTime(
        at.year,
        at.month,
        at.day + d,
        0,
        work.startMinute,
      );
      if (!start.isAfter(at) || work.daysOff.contains(start.weekday)) continue;
      if (next == null || start.isBefore(next.start)) {
        next = (who: who, start: start);
      }
      break;
    }
  }
  if (next == null) return 'Whoever is at the desk next reads it.';
  final day = Fmt.day(next.start);
  final near = daysBetween(at, next.start) <= 1;
  return '${next.who.firstName} is next at the desk, '
      '${near ? day.toLowerCase() : 'on $day'} at ${Fmt.time(next.start)}.';
}

/// Asks for a note. The text stays in [draft] when the sheet is closed early.
/// Returns whether to leave it.
Future<bool> writeNote(
  BuildContext context, {
  required TextEditingController draft,
  required String next,
}) async {
  final yes = await showKSheet<bool>(
    context,
    title: 'Note for the next shift',
    subtitle: next,
    builder: (_) => KField(
      label: 'What should they know?',
      controller: draft,
      autofocus: true,
      maxLines: 4,
      capitalization: TextCapitalization.sentences,
      keyboardType: TextInputType.multiline,
    ),
    footer: (sheet) => ListenableBuilder(
      listenable: draft,
      builder: (context, _) => KButton(
        'Leave the note',
        expand: true,
        haptic: Haptic.medium,
        onPressed: draft.text.trim().isEmpty
            ? null
            : () => Navigator.pop(sheet, true),
      ),
    ),
  );
  return yes ?? false;
}

/// What is on the done pile, and a way back for what isn't done after all.
Future<void> showDone(
  BuildContext context, {
  required ValueChanged<String> onBack,
}) => showKSheet<void>(
  context,
  title: 'Done',
  builder: (_) => _Done(onBack: onBack),
);

class _Done extends ConsumerWidget {
  const _Done({required this.onBack});

  final ValueChanged<String> onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final notes = ref.watch(gymProvider.select((g) => g.handover));
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final gym = ref.read(gymProvider);
    final done = notes.where((n) => n.done).take(30);
    if (done.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Gap.lg),
        child: Text(
          'The pile is empty. Notes you tick off land here.',
          style: KType.body.tint(k.muted),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final n in done)
          KRow(
            key: ValueKey(n.id),
            title: n.text,
            subtitle: noteFrom(gym, n, me),
            padding: const EdgeInsets.symmetric(vertical: 10),
            leading: PersonAvatar(look: gym.person(n.by).look, size: 40),
            trailing: KIconButton(
              Ph.arrowUUpLeft,
              label: 'Not done yet: ${n.text}',
              size: 44,
              iconSize: 19,
              onPressed: () => onBack(n.id),
            ),
          ),
      ],
    );
  }
}
