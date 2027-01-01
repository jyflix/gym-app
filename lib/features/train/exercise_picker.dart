import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'exercise/exercise_facts.dart';
import 'exercise/exercise_search.dart';
import 'exercise/still_figure.dart';

/// Lets someone pick an exercise from the library. Returns null when closed.
///
/// [like] puts exercises for the same muscles first, for swapping one out.
Future<Exercise?> pickExercise(BuildContext context, {Exercise? like}) =>
    showKSheet<Exercise>(
      context,
      title: like == null ? 'Add an exercise' : 'Swap ${like.name}',
      builder: (context) => _Picker(like: like),
    );

class _Picker extends StatefulWidget {
  const _Picker({required this.like});

  final Exercise? like;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Kit? _kit;

  late final Set<String> _similar = {
    if (widget.like case final like?)
      for (final e in similarTo(like)) e.id,
  };

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) {
    setState(change);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Headings and exercises, from top to bottom.
  List<Object> get _rows {
    final found = [
      for (final e in findExercises(kit: _kit, query: _search.text).best)
        if (e.id != widget.like?.id) e,
    ];
    final ids = {for (final e in found) e.id};
    final close = [
      if (widget.like case final like?)
        for (final e in similarTo(like))
          if (ids.contains(e.id)) e,
    ];
    final rest = [
      for (final e in found)
        if (!_similar.contains(e.id)) e,
    ];
    return [
      if (close.isNotEmpty) ...['For the same muscles', ...close],
      if (close.isNotEmpty && rest.isNotEmpty) 'Everything else',
      ...rest,
    ];
  }

  /// What is left of the sheet below the search box, above the keyboard.
  double _room(BuildContext context) {
    final media = MediaQuery.of(context);
    final sheet = (media.size.height - media.viewInsets.bottom) * .92;
    final above = media.textScaler.scale(150) + 90 + media.padding.bottom;
    return math.max(180, sheet - above);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return RepStage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KSearchField(
            controller: _search,
            hint: 'Name or muscle',
            onChanged: (_) => _change(() {}),
          ),
          const V(Gap.xs),
          ChipBar<Kit?>(
            padding: EdgeInsets.zero,
            options: const [null, ...Kit.values],
            value: _kit,
            labelOf: (kit) => kit?.label ?? 'All kit',
            onChanged: (kit) => _change(() => _kit = kit),
          ),
          SizedBox(
            height: _room(context),
            child: rows.isEmpty
                ? _Nothing(
                    onClear: () => _change(() {
                      _search.clear();
                      _kit = null;
                    }),
                  )
                : ListView.builder(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: rows.length,
                    itemBuilder: (context, i) => switch (rows[i]) {
                      final Exercise e => _Choice(e, key: ValueKey(e.id)),
                      final text => _Heading('$text', first: i == 0),
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends ConsumerWidget {
  const _Choice(this.exercise, {super.key});

  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(gymProvider.select((g) => g.isBlocked(exercise)));
    return PerformOnTouch(
      exercise: exercise,
      child: KRow(
        title: exercise.name,
        subtitle: blocked
            ? 'Out of order right now'
            : '${exercise.kit.label}. ${exercise.mainMuscles}',
        subtitleTone: blocked ? Tone.bad : null,
        padding: const EdgeInsets.symmetric(vertical: 7),
        leading: SizedBox(width: 80, child: StillFigure(exercise, height: 56)),
        showCaret: false,
        onTap: () => Navigator.pop(context, exercise),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.first});

  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? 10 : 22, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: KType.heading.tint(context.k.ink)),
    ),
  );
}

class _Nothing extends StatelessWidget {
  const _Nothing({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'No exercise fits. Try a shorter word.',
            textAlign: TextAlign.center,
            style: KType.body.tint(context.k.muted),
          ),
          const V(Gap.lg),
          KButton(
            'Show all exercises',
            size: KButtonSize.medium,
            kind: KButtonKind.tonal,
            onPressed: onClear,
          ),
        ],
      ),
    ),
  );
}
