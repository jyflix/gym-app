import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'draft.dart';

/// Asks for the name, goal, level and length. Returns [draft] with the answers,
/// or null when it was closed.
///
/// [confirm] is what happens next, such as "Save programme".
Future<Draft?> editFacts(
  BuildContext context,
  Draft draft, {
  String title = 'Name and goal',
  String confirm = 'Done',
}) => showKSheet<Draft>(
  context,
  title: title,
  builder: (_) => _FactsSheet(draft: draft, confirm: confirm),
);

class _FactsSheet extends StatefulWidget {
  const _FactsSheet({required this.draft, required this.confirm});

  final Draft draft;
  final String confirm;

  @override
  State<_FactsSheet> createState() => _FactsSheetState();
}

class _FactsSheetState extends State<_FactsSheet> {
  late final _name = TextEditingController(text: widget.draft.name);
  late Goal _goal = widget.draft.goal;
  late Level _level = widget.draft.level;
  late int _weeks = widget.draft.weeks;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() => Navigator.pop(
    context,
    widget.draft.copyWith(
      name: _name.text.trim(),
      goal: _goal,
      level: _level,
      weeks: _weeks,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KField(
          label: 'Name',
          hint: 'Strong in six weeks',
          controller: _name,
          maxLength: 40,
          autofocus: widget.draft.name.isEmpty,
          capitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
        ),
        const V(Gap.lg),
        Text('Goal', style: KType.label.tint(k.muted)),
        const V(3),
        Wrap(
          spacing: 8,
          children: [
            for (final g in Goal.values)
              KChip(
                g.label,
                selected: g == _goal,
                onTap: () => setState(() => _goal = g),
              ),
          ],
        ),
        const V(Gap.md),
        Text('For someone who is', style: KType.label.tint(k.muted)),
        const V(3),
        Wrap(
          spacing: 8,
          children: [
            for (final l in Level.values)
              KChip(
                l.short,
                selected: l == _level,
                onTap: () => setState(() => _level = l),
              ),
          ],
        ),
        const V(Gap.md),
        Row(
          children: [
            Expanded(child: Text('Weeks', style: KType.label.tint(k.muted))),
            KStepper(
              label: 'weeks',
              value: _weeks.toDouble(),
              min: 1,
              max: 26,
              compact: true,
              onChanged: (v) => setState(() => _weeks = v.round()),
            ),
          ],
        ),
        const V(Gap.lg),
        ListenableBuilder(
          listenable: _name,
          builder: (context, _) => KButton(
            widget.confirm,
            expand: true,
            haptic: Haptic.medium,
            onPressed: _name.text.trim().isEmpty ? null : _done,
          ),
        ),
      ],
    );
  }
}

/// Asks for one line of text. Returns null when it was closed. [optional] lets
/// it be empty.
Future<String?> askLine(
  BuildContext context, {
  required String title,
  required String label,
  required String confirm,
  String initial = '',
  String? hint,
  int maxLength = 24,
  bool optional = false,
}) => showKSheet<String>(
  context,
  title: title,
  builder: (_) => _LineSheet(
    label: label,
    confirm: confirm,
    initial: initial,
    hint: hint,
    maxLength: maxLength,
    optional: optional,
  ),
);

class _LineSheet extends StatefulWidget {
  const _LineSheet({
    required this.label,
    required this.confirm,
    required this.initial,
    required this.hint,
    required this.maxLength,
    required this.optional,
  });

  final String label;
  final String confirm;
  final String initial;
  final String? hint;
  final int maxLength;
  final bool optional;

  @override
  State<_LineSheet> createState() => _LineSheetState();
}

class _LineSheetState extends State<_LineSheet> {
  late final _text = TextEditingController(text: widget.initial);

  bool get _ok => widget.optional || _text.text.trim().isNotEmpty;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    if (_ok) Navigator.pop(context, _text.text.trim());
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KField(
        label: widget.label,
        hint: widget.hint,
        controller: _text,
        maxLength: widget.maxLength,
        autofocus: true,
        capitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _done(),
      ),
      const V(Gap.xl),
      ListenableBuilder(
        listenable: _text,
        builder: (context, _) => KButton(
          widget.confirm,
          expand: true,
          onPressed: _ok ? _done : null,
        ),
      ),
    ],
  );
}

enum DayChoice { rename, copy, remove }

/// What can be done with a day.
Future<DayChoice?> showDayMenu(
  BuildContext context,
  String name, {
  required bool canCopy,
  required bool canRemove,
}) => showKSheet<DayChoice>(
  context,
  title: name,
  builder: (context) {
    KRow row(DayChoice c, String title, String words, IconWell icon) => KRow(
      title: title,
      subtitle: words,
      leading: icon,
      showCaret: false,
      onTap: () => Navigator.pop(context, c),
    );
    return KGroup(
      indent: 70,
      children: [
        row(
          DayChoice.rename,
          'Rename',
          'Push, legs, upper body',
          const IconWell(Ph.pencilSimple),
        ),
        if (canCopy)
          row(
            DayChoice.copy,
            'Copy this day',
            'Same exercises, on a day of its own',
            const IconWell(Ph.copy),
          ),
        if (canRemove)
          row(
            DayChoice.remove,
            'Remove',
            'With its exercises',
            const IconWell(Ph.trash, tone: Tone.bad),
          ),
      ],
    );
  },
);
