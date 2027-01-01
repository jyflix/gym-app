import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import 'client_table.dart';

/// A chair at the table and who is on it.
class Seat {
  Seat(
    this.guest,
    TickerProvider vsync, {
    required double angle,
    required double away,
  }) : angle = AnimationController.unbounded(vsync: vsync, value: angle),
       away = AnimationController.unbounded(vsync: vsync, value: away);

  /// Angle of the place closest to the person who looks at the table.
  static const front = math.pi / 2;

  Guest guest;

  /// Where it stands on the table, in radians. The table itself turns too.
  final AnimationController angle;

  /// 0 is on the chair, 1 has left the table.
  final AnimationController away;
  bool leaving = false;

  void leave() => leaving = true;

  void comeBack({required bool still}) {
    leaving = false;
    still ? away.value = 0 : away.springTo(0, mass: Mass.kg15);
  }

  /// Walks around the rim to [to], the short way.
  void moveTo(double to, {required bool still}) {
    final now = angle.value;
    final by = (to - now + math.pi) % (2 * math.pi) - math.pi;
    still ? angle.value = now + by : angle.springTo(now + by, mass: Mass.kg25);
  }

  void dispose() {
    angle.dispose();
    away.dispose();
  }
}

/// Where a seat is on screen, its scale, and how close it is to the front.
typedef Spot = ({Offset at, double scale, double near});

/// Puts the guests around the plate. Only moves them while painting, so a turn
/// of the table costs no layout.
class TableLayout extends FlowDelegate {
  factory TableLayout({
    required List<Seat> seats,
    required Animation<double> turn,
    required double plate,
    required double big,
    required double small,
  }) => TableLayout._(
    seats,
    turn,
    plate,
    big,
    small,
    Listenable.merge([
      turn,
      for (final s in seats) ...[s.angle, s.away],
    ]),
  );

  TableLayout._(
    this.seats,
    this.turn,
    this.plate,
    this.big,
    this.small,
    this.moves,
  ) : super(repaint: moves);

  final List<Seat> seats;
  final Animation<double> turn;

  /// Radius of the plate.
  final double plate;

  /// Width of a portrait at the front, and of all others.
  final double big;
  final double small;

  /// Ticks when anyone moves.
  final Listenable moves;

  Spot spotOf(Seat seat, Size size) {
    final angle = seat.angle.value + turn.value;
    // 1 at the front, next to nothing for the neighbours.
    final near = math.pow((math.cos(angle - Seat.front) + 1) / 2, 7).toDouble();
    final away = seat.away.value;
    final width = small + (big - small) * near;
    return (
      at:
          size.center(Offset.zero) +
          Offset.fromDirection(angle, plate + big * (.12 + .75 * away)),
      scale: width / big * (1 - .3 * away.clamp(-.2, 1)),
      near: near,
    );
  }

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(Size.square(big));

  @override
  void paintChildren(FlowPaintingContext context) {
    for (final (i, seat) in seats.indexed) {
      final (:at, :scale, near: _) = spotOf(seat, context.size);
      context.paintChild(
        i,
        opacity: (1 - seat.away.value * 1.15).clamp(0, 1),
        transform: Matrix4.identity()
          ..translateByDouble(at.dx, at.dy, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-big / 2, -big / 2, 0, 1),
      );
    }
  }

  @override
  bool shouldRepaint(TableLayout old) =>
      old.plate != plate || old.small != small || !listEquals(old.seats, seats);

  @override
  bool shouldRelayout(TableLayout oldDelegate) => oldDelegate.big != big;
}
