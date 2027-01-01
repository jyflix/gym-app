import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../log/open_client.dart';
import '../log/words.dart';
import 'openings.dart';

/// Writes to a client about one day of food. Returns whether a note was sent.
Future<bool> leaveNote(
  BuildContext context, {
  required ClientLog log,
  required int daysAgo,
}) async {
  final t = log.today;
  final day = DateTime(t.year, t.month, t.day - daysAgo);
  final sent = await showKSheet<bool>(
    context,
    title: 'A note for ${log.who.firstName}',
    subtitle: 'About the food ${dayWords(day)}.',
    builder: (_) => _NoteForm(log: log, daysAgo: daysAgo),
  );
  return sent ?? false;
}

class _NoteForm extends ConsumerStatefulWidget {
  const _NoteForm({required this.log, required this.daysAgo});

  final ClientLog log;
  final int daysAgo;

  @override
  ConsumerState<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends ConsumerState<_NoteForm> {
  final _text = TextEditingController();
  late final List<Opening> _openings = openingsFor(
    ref.read(gymProvider),
    widget.log,
    widget.daysAgo,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send() {
    final who = widget.log.who;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).addDietNote(who.id, _text.text),
      done: '${who.firstName} has your note',
      icon: Ph.paperPlaneTiltFill,
    );
    if (ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.log.who.firstName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final o in _openings)
              KChip(
                o.label,
                selected: _text.has(o.text),
                onTap: () => setState(() => _text.toggle(o.text)),
              ),
          ],
        ),
        const V(Gap.md),
        KField(
          label: 'Your note',
          controller: _text,
          maxLines: 5,
          maxLength: 400,
          hint: 'Tap a start above, or write your own.',
          capitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        const V(Gap.lg),
        KButton(
          'Send to $name',
          icon: Ph.paperPlaneTiltFill,
          expand: true,
          onPressed: _text.text.trim().isEmpty ? null : _send,
        ),
      ],
    );
  }
}
