import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// From quiet to packed on one bar. A plate stands where the club is right now,
/// and rolls when the number of people who fit changes.
class CrowdScale extends ConsumerWidget {
  const CrowdScale({super.key, required this.capacity});

  final int capacity;

  /// The first head count that is called [word].
  static int startOf(Busyness word, int capacity) {
    for (var n = 0; n <= capacity; n++) {
      if (Busyness.of(n / math.max(1, capacity)).index >= word.index) return n;
    }
    return capacity;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final inside = ref.watch(gymProvider.select((g) => g.insideCount));
    final share = inside / math.max(1, capacity);
    final now = Busyness.of(share);
    final busy = startOf(Busyness.busy, capacity);
    final packed = startOf(Busyness.packed, capacity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, box) => _Bar(
              width: box.maxWidth,
              share: share,
              now: now,
              capacity: capacity,
            ),
          ),
        ),
        const V(Gap.md),
        Text(
          'Busy starts at $busy people, packed at $packed. Right now it is '
          '${now.label.toLowerCase()}, with $inside inside.',
          style: KType.caption.size(14).tint(k.muted),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.width,
    required this.share,
    required this.now,
    required this.capacity,
  });

  final double width;
  final double share;
  final Busyness now;
  final int capacity;

  static const _plate = 30.0;
  static const _tall = 12.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final starts = [
      for (final b in Busyness.values)
        CrowdScale.startOf(b, capacity) / math.max(1, capacity),
      1.0,
    ];
    final run = width - _plate;
    return Column(
      children: [
        SizedBox(
          height: _plate + _tall,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _tall,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_tall / 2),
                  child: Row(
                    spacing: 2,
                    children: [
                      for (final b in Busyness.values)
                        Expanded(
                          flex: math.max(
                            1,
                            ((starts[b.index + 1] - starts[b.index]) * 1000)
                                .round(),
                          ),
                          child: SizedBox.expand(
                            child: ColoredBox(
                              color: Color.lerp(
                                k.sunken,
                                k.accent,
                                .12 + .29 * b.index,
                              )!,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SpringBuilder(
                from: 0,
                to: share.clamp(0, 1),
                mass: Mass.kg25,
                delay: const Duration(milliseconds: 250),
                builder: (context, v, _) => Positioned(
                  left: run * v,
                  bottom: _tall - 1,
                  child: PlateDisc(
                    plate: k.plate,
                    size: _plate,
                    detail: PlateDetail.simple,
                    turn: run * v / (math.pi * _plate),
                  ),
                ),
              ),
            ],
          ),
        ),
        const V(7),
        Row(
          spacing: 2,
          children: [
            for (final b in Busyness.values)
              Expanded(
                flex: math.max(
                  1,
                  ((starts[b.index + 1] - starts[b.index]) * 1000).round(),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.base,
                    style: KType.micro
                        .size(12.5)
                        .weight(b == now ? 720 : 560)
                        .tint(b == now ? k.ink : k.muted),
                    child: Text(b.label, maxLines: 1),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
