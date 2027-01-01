import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'class_words.dart';

/// Whether someone on the team is at the club, and until or from when.
typedef Presence = ({bool here, String words});

Presence presenceOf(GymState gym, String staffId) {
  final t = now();
  final work = gym.staff[staffId];
  if (gym.isInside(staffId) || (work?.worksAt(t) ?? false)) {
    return (
      here: true,
      words: work != null && work.worksAt(t)
          ? 'Here until ${Fmt.minuteOfDay(work.endMinute)}'
          : 'Here right now',
    );
  }
  if (work == null) return (here: false, words: 'Not in today');
  for (var d = 0; d < 8; d++) {
    final start = DateTime(
      t.year,
      t.month,
      t.day + d,
      work.startMinute ~/ 60,
      work.startMinute % 60,
    );
    if (start.isAfter(t) && !work.daysOff.contains(start.weekday)) {
      return (here: false, words: 'Back ${atTime(start)}');
    }
  }
  return (here: false, words: 'Away for now');
}

/// A dot and a few words: here until when, or back when.
class PresenceLine extends StatelessWidget {
  const PresenceLine(this.presence, {super.key, this.onFloor = false});

  final Presence presence;

  /// Colours for the dark floor.
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final quiet = onFloor ? k.onFloorMuted : k.muted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (presence.here) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: onFloor ? Plate.green.inkOnDark : k.good,
            ),
          ),
          const H(7),
        ],
        Flexible(
          child: Text(
            presence.words,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KType.caption
                .weight(presence.here ? 580 : 480)
                .tint(presence.here ? (onFloor ? k.onFloor : k.ink) : quiet),
          ),
        ),
      ],
    );
  }
}
