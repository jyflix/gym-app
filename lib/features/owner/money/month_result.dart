import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'month_book.dart';

/// The month in one number, and the two bars it comes from. What came in slides
/// on from one side, what went out from the other. They settle against each
/// other, and the piece that sticks out is what is left.
class MonthResult extends StatelessWidget {
  const MonthResult({
    super.key,
    required this.book,
    this.onEarlier,
    this.onLater,
  });

  final MonthBook book;

  /// Goes one month back or on. Null at the ends.
  final VoidCallback? onEarlier;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final b = book;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(62),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: RollingNumber(
                      b.left.abs(),
                      format: Fmt.money,
                      mass: Mass.kg25,
                      style: KType.hero.size(62).tint(k.onFloor),
                    ),
                  ),
                ),
              ),
              const H(Gap.md),
              _Step(Ph.caretLeft, 'Earlier month', onEarlier),
              const H(Gap.sm),
              _Step(Ph.caretRight, 'Later month', onLater),
            ],
          ),
          const V(18),
          _Side('Came in', b.came),
          const V(7),
          TwoBars(came: b.came, went: b.went),
          const V(7),
          _Side('Went out', b.went),
        ],
      ),
    );
  }
}

/// One month back or on.
class _Step extends StatelessWidget {
  const _Step(this.icon, this.label, this.onPressed);

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KIconButton(
      icon,
      label: label,
      onPressed: onPressed,
      haptic: Haptic.select,
      color: onPressed == null
          ? k.onFloorMuted.withValues(alpha: .35)
          : k.onFloor,
      background: k.floorRaised,
    );
  }
}

/// What a bar stands for, and how much it is.
class _Side extends StatelessWidget {
  const _Side(this.name, this.amount);

  final String name;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        Expanded(child: Text(name, style: KType.body.tint(k.onFloorMuted))),
        RollingNumber(
          amount,
          format: Fmt.money,
          rollIn: false,
          style: KType.heading.size(17).tint(k.onFloor),
        ),
      ],
    );
  }
}

/// Two bars of steel on top of each other, as long as what came in and what went
/// out.
class TwoBars extends StatelessWidget {
  const TwoBars({super.key, required this.came, required this.went});

  final int came;
  final int went;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final most = came > went ? came : went;
    final left = came >= went;
    return Semantics(
      label: most == 0
          ? 'Nothing came in and nothing went out'
          : '${Fmt.money((came - went).abs())} ${left ? 'left' : 'missing'}',
      excludeSemantics: true,
      child: SpringBuilder(
        from: 0,
        to: 1,
        mass: Mass.kg25,
        delay: const Duration(milliseconds: 120),
        builder: (context, slide, _) => SpringBuilder(
          to: most == 0 ? 0 : came / most,
          mass: Mass.kg15,
          builder: (context, a, _) => SpringBuilder(
            to: most == 0 ? 0 : went / most,
            mass: Mass.kg15,
            builder: (context, b, _) => SpringBuilder(
              from: 0,
              to: 1,
              mass: Mass.kg15,
              delay: const Duration(milliseconds: 620),
              builder: (context, rest, _) => CustomPaint(
                size: const Size(double.infinity, _BarsPainter.height),
                painter: _BarsPainter(
                  slide: slide,
                  came: a,
                  went: b,
                  rest: rest.clamp(0, 1),
                  top: k.onFloor,
                  bottom: Plate.steel.fill,
                  track: k.onFloor.withValues(alpha: .07),
                  good: Plate.green.inkOnDark,
                  bad: Plate.red.inkOnDark,
                  scaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.3),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.slide,
    required this.came,
    required this.went,
    required this.rest,
    required this.top,
    required this.bottom,
    required this.track,
    required this.good,
    required this.bad,
    required this.scaler,
  });

  /// 0 is off the screen, 1 is in place.
  final double slide;

  /// Length of the bars as shares of the width.
  final double came;
  final double went;

  /// How much of the difference shows.
  final double rest;
  final Color top;
  final Color bottom;
  final Color track;
  final Color good;
  final Color bad;
  final TextScaler scaler;

  static const _tall = 30.0;
  static const _gap = 3.0;
  static const height = _tall * 2 + _gap;
  static const _round = Radius.circular(8);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final off = (1 - slide) * (w + 40);
    Rect row(int i, double from, double to) =>
        Rect.fromLTRB(from, i * (_tall + _gap), to, i * (_tall + _gap) + _tall);
    void bar(Rect r, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(r, _round),
      Paint()..color = color,
    );

    for (final i in const [0, 1]) {
      bar(row(i, 0, w), track);
    }
    final a = w * came.clamp(0.0, 1.05);
    final b = w * went.clamp(0.0, 1.05);
    if (a > 0) bar(row(0, -off, a - off), top);
    if (b > 0) bar(row(1, off, b + off), bottom);

    // The piece that sticks out.
    final gap = (a - b).abs();
    if (rest == 0 || gap < 3) return;
    final left = a > b;
    final color = left ? good : bad;
    final from = (left ? b : a) + 3;
    final to = from + (gap - 3) * rest;
    final piece = row(left ? 1 : 0, from, to);
    bar(piece, color.withValues(alpha: .24));
    final text = TextPainter(
      text: TextSpan(
        text: left ? 'Left' : 'Missing',
        style: KType.label.size(12.5).weight(700).tint(color),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    if (text.width + 16 <= piece.width) {
      text.paint(
        canvas,
        piece.center - Offset(text.width / 2, text.height / 2),
      );
    }
    text.dispose();
  }

  @override
  bool shouldRepaint(_BarsPainter old) => true;
}
