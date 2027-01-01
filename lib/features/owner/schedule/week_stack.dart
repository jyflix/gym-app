import 'package:material_ui/material_ui.dart';

import 'placed.dart';
import 'week_plan.dart';

/// All classes of a week, each at its time. Changed ones travel, new ones land
/// and removed ones leave. The small week on the wall and the big lanes are
/// both made of this, so they always move together.
class WeekStack extends StatefulWidget {
  const WeekStack({
    super.key,
    required this.classes,
    required this.keyOf,
    required this.day,
    required this.minute,
    required this.builder,
  });

  final List<PlannedClass> classes;

  /// A class keeps its block when its id changes.
  final String Function(String id) keyOf;

  /// Width of a day and height of a minute, in logical pixels.
  final double day;
  final double minute;
  final Widget Function(BuildContext context, PlannedClass c) builder;

  @override
  State<WeekStack> createState() => _WeekStackState();
}

class _WeekStackState extends State<WeekStack> {
  final _leaving = <String, PlannedClass>{};
  final _added = <String>{};

  /// What moved last passes in front of the others.
  String? _last;

  @override
  void didUpdateWidget(WeekStack old) {
    super.didUpdateWidget(old);
    final before = {for (final c in old.classes) widget.keyOf(c.id): c};
    final after = {for (final c in widget.classes) widget.keyOf(c.id): c};
    for (final MapEntry(key: id, value: c) in before.entries) {
      if (!after.containsKey(id)) {
        _leaving[id] = c;
        _added.remove(id);
      }
    }
    for (final MapEntry(key: id, value: c) in after.entries) {
      _leaving.remove(id);
      final was = before[id];
      if (was == null) {
        _added.add(id);
        _last = id;
      } else if (was.slot.weekday != c.slot.weekday ||
          was.slot.minute != c.slot.minute) {
        _last = id;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = {
      ..._leaving,
      for (final c in widget.classes) widget.keyOf(c.id): c,
    };
    final top = all.remove(_last);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final MapEntry(key: id, value: c) in [
          ...all.entries,
          if (top != null) MapEntry(_last ?? '', top),
        ])
          Placed(
            key: ValueKey(id),
            place: c.place,
            day: widget.day,
            minute: widget.minute,
            lands: _added.contains(id),
            leaving: _leaving.containsKey(id),
            onGone: () => setState(() => _leaving.remove(id)),
            child: widget.builder(context, c),
          ),
      ],
    );
  }
}
