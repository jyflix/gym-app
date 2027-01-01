import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/open_client.dart';

/// Closes a consult with a note the client can read.
Future<void> writeUp(
  BuildContext context, {
  required Appointment consult,
  required Person who,
}) => showKSheet<void>(
  context,
  title: 'How did it go?',
  subtitle: '${who.firstName} reads this in the app.',
  builder: (_) => _WriteUp(consult: consult, who: who),
);

class _WriteUp extends ConsumerStatefulWidget {
  const _WriteUp({required this.consult, required this.who});

  final Appointment consult;
  final Person who;

  @override
  ConsumerState<_WriteUp> createState() => _WriteUpState();
}

class _WriteUpState extends ConsumerState<_WriteUp> {
  final _note = TextEditingController();

  static const _openings = [
    'Protein first, the rest follows.',
    'Keep logging, also at the weekend.',
    'Your plan is up to date.',
    'See you next week.',
  ];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<bool?> _finish() async {
    final navigator = Navigator.of(context);
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .finishAppointment(widget.consult.id, note: _note.text),
      done: _note.text.trim().isEmpty
          ? 'Consult finished'
          : 'Consult finished, note sent',
    );
    if (!ok) return false;
    // Long enough to see the plate arrive.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (navigator.mounted) navigator.pop();
    return true;
  }

  Future<void> _missed() async {
    final name = widget.who.firstName;
    final yes = await confirmSheet(
      context,
      title: '$name didn\'t come?',
      body:
          'The consult is marked as missed and stays on the bill. You can plan a new one on ${name.endsWith('s') ? '$name\'' : '$name\'s'} page.',
      confirm: 'Mark as missed',
      cancel: 'Go back',
    );
    if (!yes || !mounted) return;
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .finishAppointment(widget.consult.id, missed: true),
      done: 'Marked as missed',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: 'Your note',
        controller: _note,
        maxLines: 4,
        maxLength: 400,
        hint: 'What you agreed on, in a sentence or two.',
        capitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
      ),
      const V(6),
      Wrap(
        spacing: Gap.sm,
        children: [
          for (final o in _openings)
            KChip(
              o,
              selected: _note.has(o),
              onTap: () => setState(() => _note.toggle(o)),
            ),
        ],
      ),
      const V(Gap.lg),
      SlideToAct('Slide to finish', onFloor: false, onDone: _finish),
      const V(Gap.xs),
      Center(
        child: KButton(
          '${widget.who.firstName} didn\'t come',
          kind: KButtonKind.ghost,
          size: KButtonSize.medium,
          onPressed: _missed,
        ),
      ),
    ],
  );
}
