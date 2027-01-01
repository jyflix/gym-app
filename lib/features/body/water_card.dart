import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'food_words.dart';

/// Water for one day. The bottle is the day's target: tap it to drink a glass,
/// hold it to take one back. The water sloshes and comes to rest.
class WaterCard extends ConsumerStatefulWidget {
  const WaterCard({super.key, required this.memberId, required this.day});

  final String memberId;
  final DateTime day;

  static const glass = 250;

  @override
  ConsumerState<WaterCard> createState() => _WaterCardState();
}

class _WaterCardState extends ConsumerState<WaterCard> {
  /// Someone just drank, so it is worth saying how to take it back.
  bool _drank = false;

  @override
  void didUpdateWidget(WaterCard old) {
    super.didUpdateWidget(old);
    if (!sameDay(old.day, widget.day)) _drank = false;
  }

  void _move(int by) {
    final done = attempt(
      context,
      () => ref.read(gymProvider.notifier).addWater(by),
    );
    if (done) setState(() => _drank = by > 0);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final WaterCard(:memberId, :day) = widget;
    const glass = WaterCard.glass;
    final ml = ref.watch(gymProvider.select((g) => g.waterOn(memberId, day)));
    final goal = watchDiet(ref, memberId).waterMl;
    final today = sameDay(day, now());

    final togo = ((goal - ml) / glass).ceil();
    final bottle = WaterBottle(
      share: ml / math.max(1, goal),
      litres: goal / 1000,
      poured: _drank,
    );
    return KCard(
      child: Row(
        children: [
          if (today)
            Pressable(
              onTap: () => _move(glass),
              onLongPress: ml > 0 ? () => _move(-glass) : null,
              scale: .95,
              haptic: Haptic.medium,
              label: 'Water bottle, ${_litres(ml)} litres',
              hint: 'Tap to add a glass, hold to take one back',
              child: bottle,
            )
          else
            bottle,
          const H(Gap.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Water', style: KType.label.tint(k.muted)),
                const V(4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      RollingNumber(
                        ml / 1000,
                        format: (v) => v.toStringAsFixed(2),
                        style: KType.figure.size(34).tint(k.ink),
                        rollIn: false,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 6, bottom: 4),
                        child: Text(
                          'of ${_litres(goal)} litres',
                          style: KType.body.tint(k.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                const V(4),
                AnimatedSwitcher(
                  duration: Motion.base,
                  layoutBuilder: (child, old) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...old, ?child],
                  ),
                  child: Text(
                    _drank && today
                        ? 'Hold the bottle to take it back'
                        : togo <= 0
                        ? 'That is plenty for one day'
                        : '${Fmt.count(togo, 'glass', 'glasses')} '
                              '${today ? 'to go' : 'short'}',
                    key: ValueKey((_drank, togo)),
                    style: KType.caption.size(13.5).tint(k.muted),
                  ),
                ),
                if (today) ...[
                  const V(Gap.md),
                  KButton(
                    '$glass ml',
                    icon: Ph.plus,
                    size: KButtonSize.small,
                    kind: KButtonKind.tonal,
                    onPressed: () => _move(glass),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _litres(int ml) => Fmt.plain(ml / 1000, 2);
}

/// A clear gym bottle with a mark for every half litre. Its water has mass.
class WaterBottle extends StatefulWidget {
  const WaterBottle({
    super.key,
    required this.share,
    required this.litres,
    this.poured = false,
    this.height = 136,
  });

  /// How full it is, 0 to 1.
  final double share;

  /// What a full bottle holds, for the marks.
  final double litres;

  /// More water comes in through the neck. Otherwise the level just moves, as
  /// it does when another day is shown.
  final bool poured;
  final double height;

  @override
  State<WaterBottle> createState() => _WaterBottleState();
}

class _WaterBottleState extends State<WaterBottle>
    with TickerProviderStateMixin {
  late final _level = AnimationController.unbounded(
    vsync: this,
    value: widget.share.clamp(0, 1),
  );

  /// Time since the water was last disturbed. It only runs until it is calm.
  late final _slosh = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
    value: 1,
  );
  bool _pouring = false;

  @override
  void didUpdateWidget(WaterBottle old) {
    super.didUpdateWidget(old);
    if (old.share == widget.share) return;
    final to = widget.share.clamp(0.0, 1.0);
    if (Motion.reduced(context)) {
      _level.value = to;
      return;
    }
    _pouring = widget.poured && widget.share > old.share;
    _level.springTo(to, mass: Mass.kg15);
    _slosh.forward(from: 0);
  }

  @override
  void dispose() {
    _level.dispose();
    _slosh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.height * .58, widget.height),
        painter: _BottlePainter(
          level: _level,
          slosh: _slosh,
          pouring: () => _pouring,
          litres: widget.litres,
          water: k.accent,
          glass: k.sunken,
          edge: k.isDark ? k.faint : Color.lerp(k.line, k.faint, .6)!,
          cap: k.isDark ? k.onFloorMuted : k.floorRaised,
          ink: k.muted,
          shine: k.isDark ? k.ink.withValues(alpha: .34) : k.raised,
          onWater: k.onAccent,
        ),
      ),
    );
  }
}

class _BottlePainter extends CustomPainter {
  _BottlePainter({
    required this.level,
    required this.slosh,
    required this.pouring,
    required this.litres,
    required this.water,
    required this.glass,
    required this.edge,
    required this.cap,
    required this.ink,
    required this.shine,
    required this.onWater,
  }) : super(repaint: Listenable.merge([level, slosh]));

  final Animation<double> level;
  final Animation<double> slosh;
  final bool Function() pouring;
  final double litres;
  final Color water;
  final Color glass;
  final Color edge;
  final Color cap;
  final Color ink;
  final Color shine;
  final Color onWater;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromLTRBR(
      2,
      h * .2,
      w - 2,
      h - 2,
      Radius.circular(w * .24),
    );
    final neck = Rect.fromLTRB(w * .3, h * .13, w * .7, h * .26);
    final shell = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      Path()..addRect(neck),
    );
    canvas.drawPath(shell, Paint()..color = glass);

    final bottom = body.bottom - 5;
    final top = body.top + h * .05;
    final surface = bottom - (bottom - top) * level.value.clamp(0.0, 1.03);
    final t = slosh.value;
    final calm = math.pow(1 - t, 2).toDouble();

    canvas.save();
    canvas.clipRRect(body.deflate(4.5));
    if (t < .17 && pouring()) {
      // The glass that is being added falls in from the neck.
      final p = t / .17;
      final wide = 9.0 * math.sin(math.pi * math.min(1, p * 1.15)).abs();
      canvas.drawRRect(
        RRect.fromLTRBR(
          w / 2 - wide / 2,
          body.top,
          w / 2 + wide / 2,
          surface + 8,
          const Radius.circular(5),
        ),
        Paint()..color = water,
      );
    }
    void wave(double phase, double waves, double rise, Color color) {
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += 3) {
        final u = x / w;
        final tilt = (u - .5) * 13 * calm * math.cos(t * 20 + phase);
        final ripple = math.sin(u * waves * 2 * math.pi + t * 34 + phase);
        path.lineTo(
          x,
          surface - rise + tilt + ripple * (.9 + 3.2 * calm) * calm,
        );
      }
      canvas.drawPath(
        path
          ..lineTo(w, h)
          ..close(),
        Paint()..color = color,
      );
    }

    if (level.value > .004) {
      wave(1.9, .8, 3 * calm + 1.5, water.withValues(alpha: .42));
      wave(0, 1.2, 0, water);
    }
    canvas.restore();

    // Half-litre marks, dark on the glass and light on the water.
    final marks = (litres * 2).round();
    for (var i = 1; i < marks; i++) {
      final y = bottom - (bottom - top) * i / marks;
      final whole = i.isEven;
      final under = y > surface + 2;
      canvas.drawLine(
        Offset(w - 9, y),
        Offset(w - 9 - (whole ? 13 : 8), y),
        Paint()
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = (under ? onWater : ink).withValues(alpha: under ? .7 : .5),
      );
    }

    canvas.drawRRect(
      body.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = edge,
    );
    canvas.drawLine(
      Offset(w * .2, body.top + h * .16),
      Offset(w * .2, body.bottom - h * .2),
      Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          Offset(0, body.top),
          Offset(0, body.bottom),
          [
            shine.withValues(alpha: shine.a * .75),
            shine.withValues(alpha: shine.a * .12),
          ],
        ),
    );
    final lid = Paint()..color = cap;
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * .2,
        h * .07,
        w * .8,
        h * .2,
        const Radius.circular(5),
      ),
      lid,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(w * .38, 0, w * .62, h * .1, const Radius.circular(4)),
      lid,
    );
  }

  @override
  bool shouldRepaint(_BottlePainter old) =>
      old.litres != litres ||
      old.water != water ||
      old.glass != glass ||
      old.edge != edge ||
      old.ink != ink;
}
