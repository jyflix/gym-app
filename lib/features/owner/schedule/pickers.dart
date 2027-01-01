import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'schedule_words.dart';

/// One day of the week. The plate rolls over to the day you pick.
class DayPicker extends StatelessWidget {
  const DayPicker({super.key, required this.value, required this.onChanged});

  /// 1 for Monday.
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final cell = box.maxWidth / 7;
        final size = (cell - 4).clamp(28.0, 46.0);
        return SpringBuilder(
          to: value - 1,
          mass: Mass.kg15,
          builder: (context, at, _) => SizedBox(
            height: 50,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Center(
                    child: Container(
                      height: size,
                      decoration: BoxDecoration(
                        color: k.sunken,
                        borderRadius: BorderRadius.circular(size / 2),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: at * cell + (cell - size) / 2,
                  top: 0,
                  bottom: 0,
                  width: size,
                  child: Center(
                    child: PlateDisc(
                      plate: k.plate,
                      size: size,
                      detail: PlateDetail.simple,
                      // As far round as it rolled.
                      turn: at * cell / (size * 3.1416),
                      child: const SizedBox.shrink(),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var d = 1; d <= 7; d++)
                      Expanded(
                        child: Pressable(
                          onTap: () => onChanged(d),
                          selected: d == value,
                          haptic: Haptic.medium,
                          scale: .9,
                          radius: 25,
                          label: dayName(d),
                          child: SizedBox(
                            height: 50,
                            child: Center(
                              child: Text(
                                dayName(d)[0],
                                textScaler: TextScaler.noScaling,
                                style: KType.label
                                    .size(15)
                                    .tint(
                                      Color.lerp(
                                            k.onAccent,
                                            k.muted,
                                            (at - d + 1).abs().clamp(0, 1),
                                          ) ??
                                          k.muted,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// The coaches side by side, each with whether they can teach then.
class CoachPicker extends StatelessWidget {
  const CoachPicker({
    super.key,
    required this.people,
    required this.value,
    required this.troubleOf,
    required this.onChanged,
  });

  final List<Person> people;
  final String value;
  final Trouble? Function(String id) troubleOf;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final least = MediaQuery.textScalerOf(context).scale(62);
        final columns = (box.maxWidth ~/ least).clamp(3, 7);
        return Wrap(
          runSpacing: Gap.md,
          children: [
            for (final p in people)
              if (troubleOf(p.id) case final trouble)
                SizedBox(
                  width: (box.maxWidth / columns).floorToDouble(),
                  child: Pressable(
                    onTap: () => onChanged(p.id),
                    selected: p.id == value,
                    haptic: Haptic.select,
                    scale: .93,
                    radius: 16,
                    label: '${p.firstName}, ${trouble?.short ?? 'free'}',
                    child: Column(
                      children: [
                        SpringBuilder(
                          to: p.id == value ? 1 : 0,
                          mass: Mass.kg5,
                          builder: (context, v, child) => Opacity(
                            opacity: (.72 + .28 * v).clamp(0, 1),
                            child: Transform.scale(
                              scale: .88 + .12 * v,
                              child: child,
                            ),
                          ),
                          child: PersonAvatar(
                            look: p.look,
                            size: 52,
                            ring: p.id == value ? k.accent : null,
                          ),
                        ),
                        const V(4),
                        Text(
                          p.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.label.tint(
                            p.id == value ? k.ink : k.muted,
                          ),
                        ),
                        Text(
                          trouble?.short ?? 'Free',
                          maxLines: 1,
                          style: KType.caption.tint(
                            trouble == null ? k.muted : k.warn,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
