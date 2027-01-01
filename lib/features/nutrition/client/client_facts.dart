import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'plan_consult.dart';

/// The next time you see this client, and what the team should know.
class ClientFacts extends ConsumerWidget {
  const ClientFacts({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.appointments));
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final notes = ref.watch(
      gymProvider.select((g) => g.profileOf(who.id).notes),
    );
    final edits = ref.watch(canProvider(Permission.viewProgress));
    final t = now();
    final next = ref
        .read(gymProvider)
        .appointmentsFor(who.id)
        .where((a) => a.staffId == me && a.isOpen && a.end.isAfter(t))
        .firstOrNull;
    final asked = next?.status == AppointmentStatus.requested;
    return KGroup(
      indent: 70,
      children: [
        KRow(
          leading: const IconWell(Ph.calendarCheckFill, tone: Tone.accent),
          title: next == null
              ? 'Plan a consult'
              : asked
              ? '${who.firstName} wants to see you'
              : 'Next consult',
          subtitle: next == null
              ? 'Nothing planned with ${who.firstName} yet'
              : [
                  Fmt.dayTime(next.start),
                  if (next.focus.isNotEmpty) next.focus,
                ].join('\n'),
          onTap: () => next == null
              ? planConsult(context, who: who)
              : asked
              ? context.go('/nutrition/today')
              : _showConsult(context, ref, next),
        ),
        KRow(
          leading: const IconWell(Ph.notepadFill, tone: Tone.accent),
          title: 'Good to know',
          subtitle: notes.isEmpty
              ? 'Allergies, injuries, dislikes. Only staff can read this.'
              : notes,
          subtitleLines: 6,
          onTap: edits ? () => _editNotes(context, notes) : null,
        ),
      ],
    );
  }

  void _showConsult(BuildContext context, WidgetRef ref, Appointment a) {
    showKSheet<void>(
      context,
      title: Fmt.dayTime(a.start),
      subtitle:
          '${a.focus.isEmpty ? a.kind.label : a.focus} with ${who.firstName}, ${Fmt.minutes(a.minutes)}.',
      builder: (sheet) => KButton(
        'Cancel this consult',
        kind: KButtonKind.danger,
        expand: true,
        onPressed: () async {
          final yes = await confirmSheet(
            sheet,
            title: 'Cancel this consult?',
            body:
                '${who.firstName} is told right away, and it comes off the bill.',
            confirm: 'Cancel consult',
          );
          if (!yes || !sheet.mounted) return;
          final ok = attempt(
            sheet,
            () => ref.read(gymProvider.notifier).cancelAppointment(a.id),
            done: 'Cancelled. ${who.firstName} knows',
          );
          if (ok) Navigator.pop(sheet);
        },
      ),
    );
  }

  void _editNotes(BuildContext context, String notes) => showKSheet<void>(
    context,
    title: 'Good to know',
    subtitle:
        'Allergies, injuries, dislikes. The trainer and the front desk read this too, ${who.firstName} does not.',
    builder: (_) => _NotesForm(who: who, notes: notes),
  );
}

class _NotesForm extends ConsumerStatefulWidget {
  const _NotesForm({required this.who, required this.notes});

  final Person who;
  final String notes;

  @override
  ConsumerState<_NotesForm> createState() => _NotesFormState();
}

class _NotesFormState extends ConsumerState<_NotesForm> {
  late final _text = TextEditingController(text: widget.notes);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .saveClientNotes(widget.who.id, _text.text),
      done: 'Saved',
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Notes on ${widget.who.firstName}',
        controller: _text,
        maxLines: 5,
        maxLength: 300,
        hint: 'No peanuts. Hates mornings.',
        capitalization: TextCapitalization.sentences,
      ),
      const V(Gap.lg),
      KButton('Save', expand: true, onPressed: _save),
    ],
  );
}
