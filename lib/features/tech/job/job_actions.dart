import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../words.dart';
import 'sheet_parts.dart';

/// Picks a job up, or goes on once the parts are there. Returns whether it
/// worked.
bool startJob(BuildContext context, WidgetRef ref, Ticket job) =>
    attempt(context, () => ref.read(gymProvider.notifier).startJob(job.id));

/// Puts a job aside until the parts are there. Returns whether it is waiting.
Future<bool> waitForParts(
  BuildContext context,
  WidgetRef ref,
  Ticket job,
) async {
  final store = ref.read(gymProvider.notifier);
  final order = await showKSheet<(String, int)>(
    context,
    title: 'What do you need?',
    subtitle: job.title,
    builder: (_) => _PartsForm(job: job),
  );
  if (order == null) return false;
  // The sheet leaves first, so that everyone sees where the job goes.
  await Future<void>.delayed(const Duration(milliseconds: 220));
  if (!context.mounted) return false;
  final (part, cost) = order;
  return attempt(
    context,
    () => store.waitForParts(
      job.id,
      part.isEmpty ? '' : 'Ordered: ${sentence(lower(part))}',
      cost: cost,
    ),
    done: 'Waiting for parts',
    icon: Ph.packageFill,
  );
}

class _PartsForm extends StatefulWidget {
  const _PartsForm({required this.job});

  final Ticket job;

  @override
  State<_PartsForm> createState() => _PartsFormState();
}

class _PartsFormState extends State<_PartsForm> {
  static const _common = ['Belt', 'Bearing', 'Cable', 'Bolts', 'Battery'];

  final _part = TextEditingController();
  final _cost = TextEditingController();

  @override
  void dispose() {
    _part.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ListenableBuilder(
        listenable: _part,
        builder: (context, _) => QuickWords(
          words: _common,
          picked: [_part.text],
          onTap: (w) => _part.text = _part.text == w ? '' : w,
        ),
      ),
      const V(Gap.md),
      KField(
        label: 'The part',
        controller: _part,
        hint: 'Left pulley bearing',
        maxLength: 80,
        capitalization: TextCapitalization.sentences,
      ),
      const V(Gap.lg),
      CostField(
        controller: _cost,
        label: 'What it costs',
        helper: widget.job.cost > 0
            ? '${Fmt.money(widget.job.cost)} is on the job already.'
            : null,
      ),
      const V(Gap.xl),
      KButton(
        'Wait for parts',
        expand: true,
        onPressed: () => Navigator.pop(context, (
          _part.text.trim(),
          CostField.amountIn(_cost),
        )),
      ),
    ],
  );
}

/// Writes something down on a job.
Future<void> addNote(BuildContext context, WidgetRef ref, Ticket job) async {
  final store = ref.read(gymProvider.notifier);
  final note = await showKSheet<String>(
    context,
    title: 'Add a note',
    subtitle: 'Everyone who opens this job can read it.',
    builder: (_) => const _NoteForm(),
  );
  if (note == null || !context.mounted) return;
  attempt(context, () => store.addJobNote(job.id, note), done: 'Written down');
}

class _NoteForm extends StatefulWidget {
  const _NoteForm();

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  static const _common = [
    'Safe to use for now',
    'Found the fault',
    'Needs two people',
    'Out of order sign is on',
  ];

  final _picked = <String>{};
  final _words = TextEditingController();

  String get _note => [
    for (final w in _picked) sentence(w),
    sentence(_words.text),
  ].where((s) => s.isNotEmpty).join(' ');

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      QuickWords(
        words: _common,
        picked: _picked,
        onTap: (w) => setState(() {
          if (!_picked.remove(w)) _picked.add(w);
        }),
      ),
      const V(Gap.md),
      KField(
        label: 'In your own words',
        controller: _words,
        maxLines: 3,
        maxLength: 240,
        capitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
      ),
      const V(Gap.xl),
      KButton(
        'Add the note',
        expand: true,
        onPressed: _note.isEmpty ? null : () => Navigator.pop(context, _note),
      ),
    ],
  );
}

/// Asks how soon a job has to be done.
Future<void> changeUrgency(
  BuildContext context,
  WidgetRef ref,
  Ticket job,
) async {
  final store = ref.read(gymProvider.notifier);
  final next = await showKSheet<Priority>(
    context,
    title: 'How soon?',
    builder: (context) => KGroup(
      indent: 70,
      children: [
        for (final p in Priority.values.reversed)
          KRow(
            title: p.label,
            subtitle: switch (p) {
              Priority.urgent => 'It goes to the top of the list',
              Priority.normal => 'After everything for today',
              Priority.low => 'When nothing else is broken',
            },
            leading: IconWell(
              p == Priority.urgent ? Ph.warningFill : Ph.clockFill,
              tone: p == Priority.urgent ? Tone.bad : Tone.neutral,
            ),
            trailing: p == job.priority
                ? Icon(Ph.check, size: 20, color: context.k.accentInk)
                : const SizedBox.shrink(),
            onTap: () => Navigator.pop(context, p),
          ),
      ],
    ),
  );
  if (next == null || next == job.priority || !context.mounted) return;
  attempt(
    context,
    () => store.setPriority(job.id, next),
    done: switch (next) {
      Priority.urgent => 'Moved to today',
      Priority.normal => 'Moved to this week',
      Priority.low => 'It can wait',
    },
    action: 'Undo',
    onAction: () => store.setPriority(job.id, job.priority),
  );
}
