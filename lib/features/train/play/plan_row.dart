import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../active_workout.dart';
import 'telling_pose.dart';

/// One exercise of the plan: who does what, how much, and how it went before.
class PlanRow extends StatefulWidget {
  const PlanRow({
    super.key,
    required this.item,
    required this.last,
    required this.index,
    required this.playing,
    required this.onOpen,
    required this.onChange,
  });

  final PlannedExercise item;

  /// Sets from the last time this exercise was done.
  final List<LoggedSet> last;

  /// Place in the list, for dragging.
  final int index;

  /// This one is being looked at, so the athlete moves.
  final bool playing;
  final VoidCallback onOpen;
  final VoidCallback onChange;

  @override
  State<PlanRow> createState() => _PlanRowState();
}

class _PlanRowState extends State<PlanRow> {
  bool _touched = false;

  void _touch(bool on) {
    if (mounted && _touched != on) setState(() => _touched = on);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final e = exerciseById(widget.item.exerciseId);
    return Listener(
      onPointerDown: (_) => _touch(true),
      onPointerUp: (_) => _touch(false),
      onPointerCancel: (_) => _touch(false),
      child: Pressable(
        onTap: widget.onOpen,
        scale: .98,
        child: KCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              TellingPose(
                e.motion,
                size: MediaQuery.sizeOf(context).width < 350 ? 76 : 92,
                playing: widget.playing || _touched,
                heroTag: 'figure-${widget.index}',
              ),
              const H(14),
              Expanded(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 34),
                          child: Text(
                            e.name,
                            style: KType.heading.size(17).tint(k.ink),
                          ),
                        ),
                        const V(3),
                        Text(
                          lastTime(e, widget.last),
                          style: KType.caption.tint(k.muted),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.item.note.isNotEmpty) ...[
                          const V(3),
                          Text(
                            widget.item.note,
                            style: KType.caption.weight(620).tint(k.ink),
                          ),
                        ],
                        const V(5),
                        _Target(
                          text: planWords(widget.item),
                          onTap: widget.onChange,
                        ),
                      ],
                    ),
                    Positioned(
                      top: -12,
                      right: -12,
                      child: _Handle(index: widget.index, name: e.name),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Drag it to put an exercise somewhere else.
class _Handle extends StatelessWidget {
  const _Handle({required this.index, required this.name});

  final int index;
  final String name;

  @override
  Widget build(BuildContext context) => ReorderableDragStartListener(
    index: index,
    child: Semantics(
      container: true,
      label: 'Move $name',
      child: SizedBox.square(
        dimension: 48,
        child: Icon(Ph.dotsSixVertical, size: 24, color: context.k.faint),
      ),
    ),
  );
}

/// The numbers of the plan. Tap to change them.
class _Target extends StatelessWidget {
  const _Target({required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      haptic: Haptic.select,
      scale: .95,
      radius: 12,
      label: '$text. Change',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: k.accentSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: KType.label.size(15).tint(k.accentInk),
                  ),
                ),
              ),
              const H(7),
              Icon(Ph.caretDown, size: 13, color: k.accentInk),
            ],
          ),
        ),
      ),
    );
  }
}

/// "4 × 6, 72.5 kg", "3 × 45 sec".
String planWords(PlannedExercise p) {
  final e = exerciseById(p.exerciseId);
  final count = e.timed ? secondsText(p.reps) : '${p.reps}';
  final times = p.sets == 1 && e.timed ? count : '${p.sets} × $count';
  return e.isLoaded && p.kg > 0 ? '$times, ${Fmt.kg(p.kg)}' : times;
}

/// "Last time 72.5 kg for 6, 6, 6, 5". With different weights only the heaviest
/// set is named.
String lastTime(Exercise e, List<LoggedSet> sets) {
  if (sets.isEmpty) return 'New for you';
  final top = sets.reduce((a, b) => b.kg > a.kg ? b : a);
  return sets.every((s) => s.kg == top.kg)
      ? 'Last time ${e.setsWords(top.kg, [for (final s in sets) s.reps])}'
      : 'Last time up to ${e.setWords(top.kg, top.reps)}';
}
