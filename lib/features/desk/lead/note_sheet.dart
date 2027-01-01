import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../leads/lead_words.dart';

/// Opens what the desk knows about someone for editing.
Future<void> editNote(BuildContext context, WidgetRef ref, Lead lead) =>
    showKSheet<void>(
      context,
      title: 'About ${firstNameOf(lead)}',
      builder: (_) => _NoteForm(lead.id, lead.note),
    );

class _NoteForm extends ConsumerStatefulWidget {
  const _NoteForm(this.leadId, this.note);

  final String leadId;
  final String note;

  @override
  ConsumerState<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends ConsumerState<_NoteForm> {
  late final _text = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final ok = attempt(context, () {
      final lead = ref.read(gymProvider).lead(widget.leadId);
      if (lead == null) throw const GymRule('That sign-up was removed.');
      ref
          .read(gymProvider.notifier)
          .editLead(lead.copyWith(note: _text.text.trim()));
    }, done: 'Note saved');
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Note',
        hint: 'What they want, what they worry about, when to call',
        controller: _text,
        autofocus: true,
        maxLines: 5,
        maxLength: 400,
        capitalization: TextCapitalization.sentences,
      ),
      const V(Gap.lg),
      KButton('Save note', expand: true, onPressed: _save),
    ],
  );
}
