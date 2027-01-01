import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../shared/award_look.dart';
import 'award_art.dart';

/// Takes an award off the wall at [from] (global) and spins it like a coin in
/// front of you. It lands on its back, where the rule is written. Drag it to
/// spin it again.
///
/// Completes when it hangs on the wall again.
Future<void> showAward(
  BuildContext context, {
  required Award award,
  required Rect from,
  required DateTime? earned,
  required AwardProgress progress,
}) {
  Haptics.fire(Haptic.medium);
  final route = PageRouteBuilder<void>(
    opaque: false,
    fullscreenDialog: true,
    transitionDuration: Motion.reduced(context)
        ? Motion.base
        : const Duration(milliseconds: 1150),
    reverseTransitionDuration: const Duration(milliseconds: 360),
    pageBuilder: (context, animation, _) => CoinStage(
      award: award,
      from: from,
      earned: earned,
      progress: progress,
      flight: animation,
    ),
    transitionsBuilder: (_, _, _, child) => child,
  );
  Navigator.of(context, rootNavigator: true).push(route);
  return route.completed;
}

/// The plate in front of you, over a darkened wall.
class CoinStage extends ConsumerStatefulWidget {
  const CoinStage({
    super.key,
    required this.award,
    required this.from,
    required this.earned,
    required this.progress,
    required this.flight,
  });

  final Award award;
  final Rect from;
  final DateTime? earned;
  final AwardProgress progress;
  final Animation<double> flight;

  @override
  ConsumerState<CoinStage> createState() => _CoinStageState();
}

class _CoinStageState extends ConsumerState<CoinStage>
    with SingleTickerProviderStateMixin {
  /// Turned by hand, in radians, on top of the flight.
  late final _hand = AnimationController.unbounded(vsync: this, value: 0);

  /// Two and a half turns, so it lands on its back.
  static const _spin = 5 * math.pi;

  bool get _still => Motion.reduced(context);

  @override
  void dispose() {
    _hand.dispose();
    super.dispose();
  }

  /// One and a half turns, so a tap shows the other side.
  void _flip() {
    if (_still) return;
    Haptics.fire(Haptic.light);
    final face = (_hand.value / math.pi).round();
    _hand.animateWith(
      SpringSimulation(
        Mass.kg25.spring,
        _hand.value,
        (face + 3) * math.pi,
        0,
        snapToEnd: true,
      ),
    );
  }

  /// The side that faces you follows the finger.
  void _drag(DragUpdateDetails d, double size) =>
      _hand.value -= d.delta.dx / (size / 2);

  void _release(DragEndDetails d, double size) {
    final speed = -d.velocity.pixelsPerSecond.dx / (size / 2);
    final coast = FrictionSimulation(.12, _hand.value, speed).finalX;
    // It always comes to rest on one of its faces.
    final to = (coast / math.pi).round() * math.pi;
    _hand.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: Duration(
            milliseconds: (620 + speed.abs() * 24).clamp(620, 1500).round(),
          ),
          bounce: .12,
        ),
        _hand.value,
        to,
        speed,
        snapToEnd: true,
      ),
    );
  }

  double get _angle {
    final v = widget.flight.value;
    if (_still) return math.pi;
    final rest = _spin + _hand.value;
    if (widget.flight.status == AnimationStatus.reverse) {
      // Back on the wall it faces forward again, the short way round.
      final front = (rest / (2 * math.pi)).round() * 2 * math.pi;
      return front + (rest - front) * Curves.easeInOut.transform(v);
    }
    return _spin * (1 - math.pow(1 - v, 3)) + _hand.value;
  }

  double get _out {
    final v = widget.flight.value;
    if (_still) return 1;
    return widget.flight.status == AnimationStatus.reverse
        ? Curves.easeInOutCubic.transform(v)
        : Mass.kg25.at(v * 1.15);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final screen = MediaQuery.sizeOf(context);
    final size = math.min(screen.width * .68, screen.height * .36);
    final rest = Rect.fromCircle(
      center: Offset(screen.width / 2, screen.height * .36),
      radius: size / 2,
    );
    final earned = widget.earned;
    final missing = earned == null;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pop(context),
          child: AnimatedBuilder(
            animation: Listenable.merge([widget.flight, _hand]),
            builder: (context, words) {
              final out = _out;
              final shade = out.clamp(0.0, 1.0);
              final at = Rect.lerp(widget.from, rest, out)!;
              return Stack(
                children: [
                  Positioned.fill(
                    child: ColoredBox(
                      color: k.floor.withValues(alpha: .95 * shade),
                    ),
                  ),
                  if (missing)
                    Positioned.fromRect(
                      rect: rest.inflate(size * .1),
                      child: Opacity(
                        opacity: ((widget.flight.value - .6) / .4).clamp(0, 1),
                        child: PlateRing(
                          value: widget.flight.value > .6
                              ? widget.progress.share
                              : 0,
                          size: size * 1.2,
                          thickness: 9,
                          color: k.floorAccent,
                          track: k.onFloor.withValues(alpha: .14),
                        ),
                      ),
                    ),
                  Positioned.fromRect(
                    rect: at,
                    child: Opacity(
                      opacity: _still ? widget.flight.value : 1,
                      child: GestureDetector(
                        onTap: _flip,
                        onHorizontalDragStart: (_) => _hand.stop(),
                        onHorizontalDragUpdate: (d) => _drag(d, size),
                        onHorizontalDragEnd: (d) => _release(d, size),
                        child: Semantics(
                          label: '${widget.award.label}. ${widget.award.rule}.',
                          image: true,
                          child: CustomPaint(
                            painter: CoinPainter(
                              plate: missing ? Plate.steel : widget.award.plate,
                              icon: widget.award.icon,
                              name: widget.award.label,
                              club: ref.watch(
                                gymProvider.select((g) => g.info.name),
                              ),
                              kilos: widget.award.plate.kg,
                              rule: widget.award.rule,
                              angle: _angle,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: rest.bottom + size * .1 + 34,
                    child: Opacity(
                      opacity: widget.flight.status == AnimationStatus.reverse
                          ? Curves.easeIn.transform(widget.flight.value)
                          : 1,
                      child: words,
                    ),
                  ),
                ],
              );
            },
            child: Padding(
              padding: KScreen.pagePadding(context),
              child: Column(
                children: [
                  FlexText(
                    widget.award.label,
                    textAlign: TextAlign.center,
                    delay: const Duration(milliseconds: 420),
                    style: KType.display.tint(k.onFloor),
                  ),
                  const V(Gap.sm),
                  Reveal(
                    delay: const Duration(milliseconds: 620),
                    child: Text(
                      earned == null
                          ? widget.progress.text
                          : 'Yours since ${Fmt.fullDate(earned)}',
                      textAlign: TextAlign.center,
                      style: KType.body.size(17).tint(k.onFloorMuted),
                    ),
                  ),
                  const V(28),
                  Reveal(
                    delay: const Duration(milliseconds: 720),
                    child: KButton(
                      missing ? 'Close' : 'Hang it back',
                      kind: KButtonKind.floor,
                      size: KButtonSize.medium,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A plate that turns around its upright axis, with a real edge. The front has
/// the picture, the back has the rule.
class CoinPainter extends CustomPainter {
  CoinPainter({
    required this.plate,
    required this.icon,
    required this.name,
    required this.club,
    required this.kilos,
    required this.rule,
    required this.angle,
  });

  final Plate plate;
  final IconData icon;
  final String name;
  final String club;
  final int kilos;
  final String rule;

  /// In radians. 0 shows the front, pi the back.
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    if (r <= 0) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    final front = math.cos(angle) >= 0;
    final near = r * .085 * (front ? -1 : 1);

    void slice(double z, VoidCallback draw) {
      canvas.save();
      canvas.transform(
        (Matrix4.identity()
              ..setEntry(3, 2, .11 / r)
              ..rotateY(angle)
              ..translateByDouble(0, 0, z, 1))
            .storage,
      );
      draw();
      canvas.restore();
    }

    // The edge, from the far side to the near side.
    final side = Paint()..color = Color.lerp(plate.fill, Colors.black, .36)!;
    final groove = Paint()..color = Color.lerp(plate.fill, Colors.black, .55)!;
    const slices = 14;
    if (math.sin(angle).abs() > .01) {
      for (var i = 0; i < slices; i++) {
        final z = -near + 2 * near * i / slices;
        final middle = (i - slices / 2).abs() < 1.2;
        slice(z, () {
          canvas.drawCircle(
            Offset.zero,
            middle ? r * .985 : r,
            middle ? groove : side,
          );
        });
      }
    }
    slice(near, () {
      // The back is seen from behind, so its words are written mirrored.
      if (!front) canvas.scale(-1, 1);
      canvas.translate(-r, -r);
      PlatePainter(
        plate: plate,
        top: (front ? name : club).toUpperCase(),
        bottom: '$kilos KG',
        hub: false,
      ).paint(canvas, Size.square(r * 2));
      front ? _picture(canvas, r) : _rule(canvas, r);
      // Turning away from the light makes it darker, turning to it shinier.
      final lean = math.sin(angle) * (front ? 1 : -1);
      canvas.drawCircle(
        Offset(r, r),
        r,
        Paint()
          ..color = (lean > 0 ? Colors.white : Colors.black).withValues(
            alpha: lean.abs() * (lean > 0 ? .3 : .34),
          ),
      );
    });
    canvas.restore();
  }

  void _picture(Canvas canvas, double r) {
    final p = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: r * .66,
          height: 1,
          color: plate.onFill,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(canvas, Offset(r - p.width / 2, r - p.height / 2));
    p.dispose();
  }

  void _rule(Canvas canvas, double r) {
    final p = TextPainter(
      text: TextSpan(
        text: rule,
        style: KType.make(
          r * .128,
          weight: 700,
          width: 104,
          height: 1.24,
        ).tint(plate.onFill),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: r * .92);
    p.paint(canvas, Offset(r - p.width / 2, r - p.height / 2));
    p.dispose();
  }

  @override
  bool shouldRepaint(CoinPainter old) =>
      old.angle != angle || old.plate != plate || old.rule != rule;
}
