import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'exercise_facts.dart';

/// Says that the machine for this exercise does not work, and what to do about
/// it. Only build it when [equipmentTrouble] says so.
class TroubleCard extends StatelessWidget {
  const TroubleCard(this.trouble, {super.key});

  final Trouble trouble;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final instead = trouble.instead;
    final tone = instead == null ? Tone.warn : Tone.bad;
    return KCard(
      color: tone.soft(k),
      padding: const EdgeInsets.fromLTRB(14, 13, 16, 13),
      onTap: instead == null
          ? null
          : () => context.push('/exercise/${instead.id}'),
      child: Row(
        children: [
          Icon(Ph.wrenchFill, size: 24, color: tone.ink(k)),
          const H(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trouble.what, style: KType.strong.tint(k.ink)),
                const V(1),
                Text(trouble.advice, style: KType.caption.tint(k.ink)),
              ],
            ),
          ),
          if (instead != null) ...[
            const H(Gap.sm),
            Icon(Ph.caretRight, size: 16, color: k.ink),
          ],
        ],
      ),
    );
  }
}

/// Something is wrong with the equipment: what, what to do, and when nothing is
/// left the closest exercise to do [instead].
typedef Trouble = ({String what, String advice, Exercise? instead});

/// Null when everything works. Records compare by value, so this can be used in
/// a `select`.
Trouble? equipmentTrouble(GymState gym, Exercise exercise) {
  final all = gym.machinesFor(exercise);
  final down = [
    for (final m in all)
      if (m.status == MachineStatus.down) m,
  ];
  if (down.isEmpty) return null;
  final left = all.length - down.length;
  final what = '${_named(down, all: left == 0)} out of order';
  if (left > 0) {
    return (
      what: what,
      advice: left == 1 ? 'The other one works.' : 'The other $left work.',
      instead: null,
    );
  }
  final instead = similarTo(exercise)
      .where((e) => e.timed == exercise.timed && !gym.isBlocked(e))
      .firstOrNull;
  return (
    what: what,
    advice: instead == null
        ? 'The technician knows about it.'
        : '${instead.name} trains the same muscles.',
    instead: instead,
  );
}

/// "Treadmill 3 is", "The leg press is", "Every treadmill is".
String _named(List<Machine> machines, {required bool all}) {
  final number = RegExp(r' \d+$');
  final names = {for (final m in machines) m.name.replaceFirst(number, '')};
  final first = names.first.toLowerCase();
  if (machines.length > 1) {
    return all && names.length == 1
        ? 'Every $first is'
        : '${listed(machines.map((m) => m.name))} are';
  }
  final only = machines.single.name;
  if (number.hasMatch(only)) return '$only is';
  return 'The $first ${first.endsWith('s') && !first.endsWith('ss') ? 'are' : 'is'}';
}
