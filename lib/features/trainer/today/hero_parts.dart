import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'countdown.dart';

/// Whether the main button of a hero needs every pixel it can get.
bool isShort(BuildContext context) => MediaQuery.sizeOf(context).height < 700;

/// How long until something starts, in the biggest letters of the screen.
class StartsIn extends StatelessWidget {
  const StartsIn({
    super.key,
    required this.start,
    required this.end,
    required this.t,
  });

  final DateTime start;
  final DateTime end;
  final DateTime t;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final live = !t.isBefore(start);
    final today = sameDay(start, t);
    final quiet = KType.body.tint(k.onFloorMuted);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          live
              ? 'Going on'
              : today
              ? 'Starts in'
              : 'Next up',
          style: quiet,
        ),
        const V(4),
        if (live)
          const BigWord('Now')
        else if (today)
          Countdown(start.difference(t), size: isShort(context) ? 48 : 62)
        else
          BigWord(switch (daysBetween(t, start)) {
            1 => 'Tomorrow',
            < 7 => Fmt.weekday(start),
            _ => '${start.day} ${Fmt.shortMonth(start)}',
          }),
        const V(6),
        Text(
          live ? 'until ${Fmt.time(end)}' : 'at ${Fmt.time(start)}',
          style: quiet,
        ),
      ],
    );
  }
}

/// One word on the floor in place of a countdown. Shrinks to fit.
class BigWord extends StatelessWidget {
  const BigWord(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, style: KType.hero.size(46).tint(context.k.onFloor)),
  );
}

/// A portrait on the floor with a rim that fills or runs empty.
class RingedFace extends StatelessWidget {
  const RingedFace({
    super.key,
    required this.who,
    required this.value,
    this.onTap,
  });

  final Person who;

  /// 0 to 1.
  final double value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final size = isShort(context) ? 112.0 : 138.0;
    return PlateRing(
      value: value,
      size: size,
      thickness: 7,
      color: k.floorAccent,
      track: k.floorRaised,
      child: LivingAvatar(
        look: who.look,
        size: size - 26,
        label: who.name,
        onTap: onTap,
      ),
    );
  }
}

/// Share of the last hour before [start] that is left, and after that of the
/// session itself.
double hourLeft(DateTime start, DateTime end, DateTime t) => t.isBefore(start)
    ? (start.difference(t).inSeconds / 3600).clamp(0, 1)
    : (end.difference(t).inSeconds / end.difference(start).inSeconds).clamp(
        0,
        1,
      );

/// Injuries and other things to keep in mind, in plain sight on the floor.
class CareNotes extends StatelessWidget {
  const CareNotes({super.key, required this.notes, this.most = 2});

  final List<(String? who, String text)> notes;
  final int most;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final more = notes.length - most;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: k.floorRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Ph.bandaidsFill, size: 19, color: k.floorAccent),
          ),
          const H(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                for (final (who, text) in notes.take(most))
                  Text.rich(
                    TextSpan(
                      children: [
                        if (who != null)
                          TextSpan(
                            text: '$who: ',
                            style: KType.strong.size(14).tint(k.onFloor),
                          ),
                        TextSpan(text: text),
                      ],
                    ),
                    maxLines: who == null ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.body.size(14).tint(k.onFloor),
                  ),
                if (more > 0)
                  Text(
                    '$more more in the class list',
                    style: KType.caption.tint(k.onFloorMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
