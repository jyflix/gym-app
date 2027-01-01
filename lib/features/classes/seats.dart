import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';

/// Every spot of a class as a seat. Taken ones show who sits there, and when you
/// book you drop into the next free one.
class Seats extends StatelessWidget {
  const Seats({
    super.key,
    required this.count,
    required this.people,
    required this.me,
    required this.label,
  });

  /// How many there are.
  final int count;

  /// Who has one, in the order they booked.
  final List<Person> people;
  final String me;

  /// The picture in words.
  final String label;

  static const _gap = 9.0;
  static const _biggest = 56.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final seats = math.max(count, people.length);
    final columns = (seats / (seats <= 16 ? 2 : 3)).ceil().clamp(5, 10);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = math.min(
            _biggest,
            ((box.maxWidth - _gap * (columns - 1)) / columns).floorToDouble(),
          );
          return Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: size * columns + _gap * (columns - 1),
              child: Wrap(
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  for (var i = 0; i < seats; i++)
                    _Seat(
                      size: size,
                      person: i < people.length ? people[i] : null,
                      mine: i < people.length && people[i].id == me,
                      delay: Duration(milliseconds: 240 + 26 * i),
                      empty: k.isDark ? k.raised : k.sunken,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Seat extends StatefulWidget {
  const _Seat({
    required this.size,
    required this.person,
    required this.mine,
    required this.delay,
    required this.empty,
  });

  final double size;
  final Person? person;
  final bool mine;
  final Duration delay;
  final Color empty;

  @override
  State<_Seat> createState() => _SeatState();
}

class _SeatState extends State<_Seat> {
  /// Who sat here last, to show them leaving.
  late Person? _last = widget.person;
  late bool _mine = widget.mine;

  /// The first to arrive come in one after another. Later ones just come.
  late final Duration _delay;

  @override
  void initState() {
    super.initState();
    _delay = widget.person == null
        ? const Duration(milliseconds: 120)
        : widget.delay;
  }

  @override
  void didUpdateWidget(_Seat old) {
    super.didUpdateWidget(old);
    if (widget.person == null) return;
    _last = widget.person;
    _mine = widget.mine;
  }

  @override
  Widget build(BuildContext context) {
    final person = _last;
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.empty,
              ),
            ),
          ),
          if (person != null)
            SpringBuilder(
              from: 0,
              to: widget.person == null ? 0 : 1,
              delay: _delay,
              mass: _mine ? Mass.kg15 : Mass.kg5,
              builder: (context, v, child) => v <= .01
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: (v * 2).clamp(0, 1),
                      child: Transform.translate(
                        offset: Offset(0, _mine ? -46 * (1 - v) : 0),
                        child: Transform.scale(
                          scale: _mine ? 1.5 - .5 * v : .4 + .6 * v,
                          child: child,
                        ),
                      ),
                    ),
              child: PersonAvatar(
                look: person.look,
                size: widget.size,
                ring: _mine ? context.k.accentInk : null,
              ),
            ),
        ],
      ),
    );
  }
}
