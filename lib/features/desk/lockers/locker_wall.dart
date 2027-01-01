import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'locker_door.dart';
import 'locker_kind.dart';

/// Every locker of the club, in as many columns as fit. It only builds again
/// when a locker changes, not for every visit.
class LockerWall extends ConsumerWidget {
  const LockerWall({
    super.key,
    required this.open,
    required this.only,
    required this.keyOf,
    required this.onTap,
  });

  /// The locker that is being looked into.
  final int? open;

  /// The kind that stays in the light, or null for all.
  final LockerKind? only;
  final Key Function(int number) keyOf;
  final ValueChanged<int> onTap;

  static const _gap = 5.0;
  static const _narrowest = 55.0;

  /// As many as fit, and full rows when that is possible.
  static int columnsFor(double width, int count) {
    final most = ((width + _gap) / (_narrowest + _gap)).floor().clamp(3, 14);
    for (var c = most; c >= most - 2 && c > 2; c--) {
      if (count % c == 0) return c;
    }
    return most;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lockers = ref.watch(gymProvider.select((g) => g.lockers));
    final gym = ref.read(gymProvider);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.k.floor,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: LayoutBuilder(
          builder: (context, box) {
            final columns = columnsFor(box.maxWidth, lockers.length);
            final width = (box.maxWidth - _gap * (columns - 1)) / columns;
            return Column(
              children: [
                for (var i = 0; i < lockers.length; i += columns)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : _gap),
                    child: Row(
                      children: [
                        for (final (c, l)
                            in lockers.skip(i).take(columns).indexed)
                          Padding(
                            padding: EdgeInsets.only(left: c == 0 ? 0 : _gap),
                            child: SizedBox(
                              // A hair less, so rounding never overflows.
                              width: width - .01,
                              height: width * 1.34,
                              child: LockerDoor(
                                key: keyOf(l.number),
                                locker: l,
                                who: gym.personOrNull(l.memberId),
                                open: l.number == open,
                                lit: only == null || LockerKind.of(l) == only,
                                onTap: () => onTap(l.number),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
