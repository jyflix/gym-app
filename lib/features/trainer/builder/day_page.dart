import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../programs/program_menu.dart';
import 'draft.dart';
import 'exercise_card.dart';
import 'program_math.dart';
import 'spring_reorder.dart';

/// The exercises of one day, in the order they are done.
class DayPage extends StatefulWidget {
  const DayPage({
    super.key,
    required this.day,
    required this.at,
    required this.open,
    required this.addKey,
    required this.first,
    required this.onMenu,
    required this.onAdd,
    required this.onOpen,
    required this.onLift,
    required this.onMove,
    required this.onChanged,
    required this.onChoice,
  });

  final DraftDay day;

  /// Which day of the week's plan it is, to know where it slides in from.
  final int at;

  /// The exercise that shows its steppers.
  final int? open;
  final GlobalKey addKey;

  /// Nothing is planned on any day, so adding is the one thing to do.
  final bool first;

  /// Null when the day can only be read.
  final VoidCallback? onMenu;
  final VoidCallback? onAdd;
  final ValueChanged<DraftItem> onOpen;
  final VoidCallback onLift;
  final void Function(int from, int to) onMove;
  final void Function(DraftItem item, PlannedExercise plan) onChanged;
  final void Function(DraftItem item, ItemChoice choice) onChoice;

  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  /// 0 until another day was opened, then the side it comes from.
  double _side = 0;

  @override
  void didUpdateWidget(DayPage old) {
    super.didUpdateWidget(old);
    if (old.day.key != widget.day.key) _side = widget.at > old.at ? 1 : -1;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final day = widget.day;
    final edits = widget.onAdd != null;
    final byKey = {for (final i in day.items) i.key: i};
    return SpringBuilder(
      key: ValueKey(day.key),
      from: _side == 0 ? 1 : 0,
      to: 1,
      mass: Mass.kg5,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.translate(
          offset: Offset((1 - v) * 46 * _side, 0),
          child: child,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(day.name, style: KType.title.tint(k.ink)),
                    ),
                    const V(2),
                    Text(
                      day.items.isEmpty
                          ? 'Nothing planned yet'
                          : '${Fmt.count(day.items.length, 'exercise')}, about ${Fmt.minutes(minutesOf(day.plan))}',
                      style: KType.caption.size(14).tint(k.muted),
                    ),
                  ],
                ),
              ),
              if (widget.onMenu != null)
                KIconButton(
                  Ph.dotsThree,
                  label: 'Rename, copy or remove ${day.name}',
                  onPressed: widget.onMenu,
                ),
            ],
          ),
          const V(Gap.lg),
          SpringReorder(
            ids: [for (final i in day.items) i.key],
            enabled: edits,
            onMove: widget.onMove,
            onLift: (_) => widget.onLift(),
            builder: (context, id) {
              final item = byKey[id];
              if (item == null) return const SizedBox.shrink();
              return ExerciseCard(
                item: item,
                open: widget.open == id,
                onTap: () => widget.onOpen(item),
                onChanged: edits
                    ? (plan) => widget.onChanged(item, plan)
                    : null,
                onChoice: edits ? (c) => widget.onChoice(item, c) : null,
              );
            },
          ),
          if (edits)
            KButton(
              key: widget.addKey,
              'Add an exercise',
              icon: Ph.plus,
              kind: day.items.isEmpty ? KButtonKind.filled : KButtonKind.tonal,
              expand: true,
              onPressed: widget.onAdd,
            ),
        ],
      ),
    );
  }
}

/// What is good to know while writing: who it is for, who already trains by it,
/// and why it can't be changed.
class BuilderNotes extends ConsumerWidget {
  const BuilderNotes({
    super.key,
    required this.program,
    required this.client,
    required this.edits,
    required this.writes,
  });

  final Program? program;
  final Person? client;
  final bool edits;
  final bool writes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = program?.id ?? '';
    final n = ref.watch(gymProvider.select((g) => followersOf(g, id)));
    final reads = ref.watch(canProvider(Permission.viewProgress));
    final gym = ref.read(gymProvider);
    final about = client == null || !reads
        ? ''
        : ref.watch(gymProvider.select((g) => g.profileOf(client!.id).notes));
    final lines = [
      if (!writes)
        'You can read this one. Writing programmes is switched off for you. The owner can switch it on under Control, Roles.'
      else if (!edits)
        '${gym.person(program?.authorId ?? '').firstName} wrote this, so only they can change it.',
      if (edits && client == null && n > 0)
        '${Fmt.count(n, 'person trains', 'people train')} by this. They see your changes as soon as you save.',
    ];
    if (client == null && lines.isEmpty) return const SizedBox.shrink();
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (client case final who?)
          Row(
            children: [
              PersonAvatar(look: who.look, size: 44),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Only for ${who.firstName}',
                      style: KType.strong.tint(k.ink),
                    ),
                    if (about.isNotEmpty)
                      Text(about, style: KType.caption.size(14).tint(k.warn)),
                  ],
                ),
              ),
            ],
          ),
        for (final line in lines)
          Padding(
            padding: EdgeInsets.only(top: client == null ? 0 : Gap.md),
            child: Text(line, style: KType.caption.size(14).tint(k.muted)),
          ),
      ],
    );
  }
}
