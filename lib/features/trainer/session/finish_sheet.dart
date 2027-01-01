import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Writes up a session and closes it.
Future<void> finishSession(
  BuildContext context,
  Appointment session,
  Person who,
) => showKSheet<void>(
  context,
  title: 'How did it go?',
  subtitle: '${who.firstName} reads this in the app.',
  builder: (_) => _FinishForm(session: session),
);

class _FinishForm extends ConsumerStatefulWidget {
  const _FinishForm({required this.session});

  final Appointment session;

  @override
  ConsumerState<_FinishForm> createState() => _FinishFormState();
}

class _FinishFormState extends ConsumerState<_FinishForm> {
  final _note = TextEditingController();

  /// For hands that still hold a dumbbell.
  static const _phrases = [
    'Great work today.',
    'Add 2.5 kg next time.',
    'Same weight next time.',
    'Rest well tonight.',
  ];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool _has(String phrase) => _note.text.contains(phrase);

  /// Adds a phrase to the note, or takes it out again.
  void _toggle(String phrase) => setState(() {
    final text = _has(phrase)
        ? _note.text.replaceFirst(phrase, '').replaceAll('  ', ' ').trim()
        : [_note.text.trim(), phrase].where((s) => s.isNotEmpty).join(' ');
    _note.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  });

  Future<bool?> _finish() async {
    final navigator = Navigator.of(context);
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .finishAppointment(widget.session.id, note: _note.text),
      done: _note.text.trim().isEmpty
          ? 'Session finished'
          : 'Session finished, note sent',
    );
    if (!ok) return false;
    // Long enough to see the plate arrive.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (navigator.mounted) navigator.pop();
    return true;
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
        hint: 'Depth is there. Next time, pause at the bottom.',
        capitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
      ),
      const V(6),
      Wrap(
        spacing: Gap.sm,
        children: [
          for (final p in _phrases)
            KChip(p, selected: _has(p), onTap: () => _toggle(p)),
        ],
      ),
      const V(Gap.lg),
      SlideToAct('Slide to finish', onFloor: false, onDone: _finish),
    ],
  );
}
