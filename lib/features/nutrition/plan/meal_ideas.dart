import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'starters.dart';

IconData slotIcon(MealSlot slot) => switch (slot) {
  MealSlot.breakfast => Ph.sunHorizonFill,
  MealSlot.lunch => Ph.sunFill,
  MealSlot.snack => Ph.orangeFill,
  MealSlot.dinner => Ph.moonFill,
};

/// One idea for every meal of the day.
class MealIdeas extends StatelessWidget {
  const MealIdeas({
    super.key,
    required this.meals,
    required this.eating,
    this.onChanged,
  });

  final Map<MealSlot, PlannedMeal> meals;
  final Eating eating;

  /// Null for people who may only look. Empty words take the idea out.
  final void Function(MealSlot slot, String title, String detail)? onChanged;

  Future<void> _edit(BuildContext context, MealSlot slot) async {
    final idea = await showKSheet<(String, String)>(
      context,
      title: slot.label,
      subtitle: 'Shown in the app when it is time for it.',
      builder: (_) =>
          _IdeaForm(meal: meals[slot], ideas: ideasFor(slot, eating)),
    );
    if (idea != null) onChanged?.call(slot, idea.$1, idea.$2);
  }

  @override
  Widget build(BuildContext context) => KGroup(
    indent: 70,
    children: [
      for (final slot in MealSlot.values)
        KRow(
          leading: IconWell(
            slotIcon(slot),
            tone: meals.containsKey(slot) ? Tone.accent : Tone.neutral,
          ),
          title: slot.label,
          subtitle: switch (meals[slot]) {
            null when onChanged == null => 'No idea written down',
            null => 'Nothing yet. Add an idea',
            final m when m.detail.isEmpty || m.title == slot.label =>
              m.detail.isEmpty ? m.title : m.detail,
            final m => '${m.title}. ${m.detail}',
          },
          subtitleLines: 3,
          onTap: onChanged == null ? null : () => _edit(context, slot),
        ),
    ],
  );
}

class _IdeaForm extends StatefulWidget {
  const _IdeaForm({required this.meal, required this.ideas});

  final PlannedMeal? meal;
  final List<PlannedMeal> ideas;

  @override
  State<_IdeaForm> createState() => _IdeaFormState();
}

class _IdeaFormState extends State<_IdeaForm> {
  late final _title = TextEditingController(text: widget.meal?.title);
  late final _detail = TextEditingController(text: widget.meal?.detail);

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    super.dispose();
  }

  void _use(PlannedMeal idea) => setState(() {
    _title.text = idea.title;
    _detail.text = idea.detail;
  });

  @override
  Widget build(BuildContext context) {
    final empty = _title.text.trim().isEmpty && _detail.text.trim().isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Gap.sm,
          runSpacing: Gap.xs,
          children: [
            for (final idea in widget.ideas)
              KChip(
                idea.title,
                selected: _title.text == idea.title,
                onTap: () => _use(idea),
              ),
          ],
        ),
        const V(Gap.lg),
        KField(
          label: 'In a few words',
          controller: _title,
          maxLength: 40,
          hint: 'Soup and toast',
          capitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        const V(Gap.md),
        KField(
          label: 'How much, and what else',
          controller: _detail,
          maxLines: 3,
          maxLength: 160,
          hint: 'A big bowl, and one slice.',
          capitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        const V(Gap.lg),
        KButton(
          'Put it in the plan',
          expand: true,
          onPressed: empty
              ? null
              : () => Navigator.pop(context, (_title.text, _detail.text)),
        ),
        if (widget.meal != null) ...[
          const V(Gap.sm),
          KButton(
            'Take it out',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () => Navigator.pop(context, ('', '')),
          ),
        ],
      ],
    );
  }
}
