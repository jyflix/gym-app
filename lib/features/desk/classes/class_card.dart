import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'class_people.dart';
import 'spot_bar.dart';

/// One class at a glance: when, what, and how many spots are left. Tap it to see
/// who is on the list.
class ClassCard extends ConsumerWidget {
  const ClassCard({super.key, required this.session});

  final ClassSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final s = session;
    final type = ref.watch(gymProvider.select((g) => g.classType(s.typeId)));
    final coach = ref.watch(
      gymProvider.select((g) => g.person(s.trainerId).firstName),
    );
    final open = s.isOpenAt(now());
    return KCard(
      onTap: () => showPeople(context, s.id),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      open
                          ? Fmt.span(s.start, s.minutes)
                          : 'On now, until ${Fmt.time(s.end)}',
                      style: KType.label.tint(k.accentInk),
                    ),
                    const V(3),
                    Text(type.name, style: KType.heading.size(19).tint(k.ink)),
                    const V(1),
                    Text(
                      'With $coach, ${type.zone.label.toLowerCase()}',
                      style: KType.caption.tint(k.muted),
                    ),
                  ],
                ),
              ),
              if (open && ref.watch(canProvider(Permission.checkIn)))
                KButton(
                  'Add',
                  icon: Ph.plus,
                  size: KButtonSize.small,
                  kind: s.isFull ? KButtonKind.tonal : KButtonKind.filled,
                  onPressed: () => addSomeone(context, ref, s),
                ),
            ],
          ),
          const V(14),
          SpotBar(
            booked: s.booked.length,
            capacity: s.capacity,
            waiting: s.waitlist.length,
          ),
          const V(10),
          _Spots(session: s),
        ],
      ),
    );
  }
}

class _Spots extends StatelessWidget {
  const _Spots({required this.session});

  final ClassSession session;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final s = session;
    final style = KType.strong.size(15);
    if (!s.isOpenAt(now())) {
      return Text(
        '${s.booked.length} of ${s.capacity} spots were taken',
        style: style.tint(k.ink),
      );
    }
    if (s.isFull) {
      return Text(
        s.waitlist.isEmpty
            ? 'Full'
            : 'Full, ${Fmt.count(s.waitlist.length, 'person', 'people')} in line',
        style: style.tint(k.ink),
      );
    }
    return Row(
      children: [
        RollingNumber(
          s.spotsLeft,
          rollIn: false,
          mass: Mass.kg5,
          style: style.tint(k.ink),
        ),
        Flexible(
          child: Text(
            s.spotsLeft == 1 ? ' spot left' : ' spots left',
            style: style.tint(k.ink),
          ),
        ),
      ],
    );
  }
}
