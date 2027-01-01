import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Gives someone a locker with one tap, or takes theirs back.
Future<void> pickLocker(BuildContext context, Person who) => showKSheet<void>(
  context,
  title: 'A locker for ${who.firstName}',
  builder: (_) => _Lockers(who: who),
);

class _Lockers extends ConsumerWidget {
  const _Lockers({required this.who});

  final Person who;

  void _give(BuildContext context, WidgetRef ref, int number) {
    final store = ref.read(gymProvider.notifier);
    final ok = attempt(
      context,
      () => store.assignLocker(number, who.id),
      done: 'Locker $number is for ${who.firstName}',
      icon: Ph.lockersFill,
    );
    if (ok) Navigator.pop(context);
  }

  void _takeBack(BuildContext context, WidgetRef ref, int number) {
    final store = ref.read(gymProvider.notifier);
    final ok = attempt(
      context,
      () => store.releaseLocker(number),
      done: 'Locker $number is free again',
      icon: Ph.lockersFill,
    );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.lockers));
    final gym = ref.read(gymProvider);
    final mine = gym.lockerOf(who.id);
    final free = [
      for (final l in gym.lockers)
        if (l.isFree) l.number,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mine != null) ...[
          KGroup(
            children: [
              KRow(
                title: 'Locker ${mine.number}',
                subtitle: mine.since == null
                    ? null
                    : 'Since ${Fmt.time(mine.since!)}',
                trailing: KButton(
                  'Take it back',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.small,
                  onPressed: () => _takeBack(context, ref, mine.number),
                ),
              ),
            ],
          ),
          const V(Gap.xl),
        ],
        Text(switch ((free.length, mine == null)) {
          (0, _) => 'Every locker is taken right now.',
          (1, true) => 'One is free. Tap it to hand it over.',
          (1, false) => 'One is free. Tap it to swap.',
          (final n, true) => '$n are free. Tap one to hand it over.',
          (final n, false) => '$n are free. Tap another one to swap.',
        }, style: KType.body.tint(k.muted)),
        const V(Gap.md),
        LayoutBuilder(
          builder: (context, box) {
            final columns = (box.maxWidth / 58).floor().clamp(4, 10);
            final width = ((box.maxWidth - 8 * (columns - 1)) / columns)
                .floorToDouble();
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in free)
                  Pressable(
                    onTap: () => _give(context, ref, n),
                    label: 'Give locker $n',
                    scale: .9,
                    radius: 12,
                    child: Container(
                      width: width,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: k.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$n',
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.3),
                        style: KType.figure.size(17).tint(k.ink),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
