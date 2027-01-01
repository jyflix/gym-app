import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/words.dart';

/// Notes the client got before, newest first. Two of them, and the rest on
/// demand.
class NotesCard extends ConsumerStatefulWidget {
  const NotesCard({super.key, required this.who});

  final Person who;

  @override
  ConsumerState<NotesCard> createState() => _NotesCardState();
}

class _NotesCardState extends ConsumerState<NotesCard> {
  static const _few = 2;
  bool _all = false;

  /// Notes that were here when the page opened. A new one drops in.
  Set<String>? _known;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final who = widget.who;
    ref.watch(gymProvider.select((g) => g.dietNotes));
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final gym = ref.read(gymProvider);
    final notes = gym.dietNotesFor(who.id);
    final known = _known ??= {for (final n in notes) n.id};
    final shown = _all ? notes : notes.take(_few).toList();
    return Section(
      title: notes.isEmpty ? 'Notes' : 'Earlier notes',
      action: !_all && notes.length > _few ? 'All ${notes.length}' : null,
      onAction: () => setState(() => _all = true),
      child: notes.isEmpty
          ? Text(
              'None yet. ${who.firstName} gets your first one as a notice, and sees it next to the day\'s meals.',
              style: KType.body.tint(k.muted),
            )
          : AnimatedSize(
              duration: Motion.base,
              curve: Motion.move,
              alignment: Alignment.topCenter,
              child: KGroup(
                children: [
                  for (final n in shown)
                    _NoteRow(
                      key: ValueKey(n.id),
                      note: n,
                      by: n.by == me ? 'You' : gym.person(n.by).firstName,
                      fresh: !known.contains(n.id),
                    ),
                ],
              ),
            ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({
    super.key,
    required this.note,
    required this.by,
    required this.fresh,
  });

  final DietNote note;
  final String by;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final row = Padding(
      padding: const EdgeInsets.all(Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(note.text, style: KType.body.tint(k.ink)),
          const V(4),
          Text(
            '$by, ${unbroken(Fmt.ago(note.at))}',
            style: KType.caption.tint(k.muted),
          ),
        ],
      ),
    );
    return fresh ? Reveal(from: const Offset(0, -18), child: row) : row;
  }
}
