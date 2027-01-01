import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../builder/rolling.dart';
import '../today/steel.dart';

/// Everyone who booked as a plate on a bar. They roll on one after another and
/// stop where they touch the last one. Bare steel is room for more.
class FaceBar extends StatelessWidget {
  const FaceBar({
    super.key,
    required this.people,
    required this.capacity,
    this.size = 44,
  });

  final List<Person> people;
  final int capacity;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: people.isEmpty
        ? 'Nobody has booked yet'
        : [for (final p in people) p.firstName].join(', '),
    excludeSemantics: true,
    child: LayoutBuilder(
      builder: (context, box) {
        // A little steel sticks out on both sides.
        const end = 12.0;
        final room = box.maxWidth - end * 2 - size;
        final seats = math.max(capacity, people.length);
        final step = math.min(size * .94, room / math.max(1, seats - 1));
        return SizedBox(
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned.fill(
                child: CustomPaint(
                  painter: SteelPainter(axis: Axis.horizontal, thickness: 9),
                ),
              ),
              // The last one to roll on is in front.
              for (final (i, p) in people.indexed)
                Rolling(
                  key: ValueKey(p.id),
                  to: end + i * step,
                  from: box.maxWidth + size * .6,
                  size: size,
                  delay: Duration(milliseconds: 180 + 46 * i),
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.k.floor,
                    ),
                    child: PersonAvatar(look: p.look, size: size - 4),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

/// How full a class is, seen from the side: a thin plate for everyone who
/// booked. People who were there are solid, people who missed it are not.
class PeopleLoad extends StatelessWidget {
  const PeopleLoad({
    super.key,
    required this.booked,
    required this.capacity,
    this.came,
    this.quiet = false,
    this.width = 80,
  });

  final int booked;
  final int capacity;

  /// How many of them came, once it is over.
  final int? came;

  /// Someone else's class, or one that is over.
  final bool quiet;

  /// The same for all classes, so they can be compared down a list.
  final double width;

  static const _height = 15.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final seats = math.max(capacity, booked);
    return SpringBuilder(
      from: 0,
      to: booked.toDouble(),
      mass: Mass.kg15,
      delay: const Duration(milliseconds: 160),
      builder: (context, on, _) => CustomPaint(
        size: Size(width, _height),
        painter: _LoadPainter(
          on: on,
          solid: came ?? booked,
          step: (width - 4) / math.max(1, seats),
          plate: quiet ? k.muted : k.accentInk,
          bar: k.line,
        ),
      ),
    );
  }
}

class _LoadPainter extends CustomPainter {
  const _LoadPainter({
    required this.on,
    required this.solid,
    required this.step,
    required this.plate,
    required this.bar,
  });

  final double on;
  final int solid;
  final double step;
  final Color plate;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        mid - 1.5,
        size.width,
        mid + 1.5,
        const Radius.circular(1.5),
      ),
      Paint()..color = bar,
    );
    final wide = step * .68;
    for (var i = 0; i < on; i++) {
      final v = (on - i).clamp(0.0, 1.0);
      final x = 2 + i * step + (1 - v) * step * 3;
      canvas.drawRRect(
        RRect.fromLTRBR(x, 0, x + wide, h, Radius.circular(wide * .42)),
        Paint()..color = plate.withValues(alpha: (i < solid ? 1 : .28) * v),
      );
    }
  }

  @override
  bool shouldRepaint(_LoadPainter old) =>
      old.on != on ||
      old.solid != solid ||
      old.plate != plate ||
      old.bar != bar;
}
