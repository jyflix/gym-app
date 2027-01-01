import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A paper ticket with a stub. A row of holes keeps the two parts together.
///
/// Every booking in the app is one of these: booking stamps the stub and pulls
/// it out a little, cancelling tears it off.
class PaperTicket extends StatelessWidget {
  const PaperTicket({
    super.key,
    required this.child,
    required this.stub,
    this.stubWidth = stubSize,
    this.stubColor,
    this.ink,
    this.spread = 0,
    this.loose = 0,
    this.tear = 0,
    this.fall = 0,
  });

  static const stubSize = 88.0;

  final Widget child;
  final Widget stub;
  final double stubWidth;

  /// Colour of the stub. The rest is the colour of a card.
  final Color? stubColor;

  /// Ink that soaks into the stub from where the stamp hit it, and how far it
  /// has got, 0 to 1.
  final Color? ink;
  final double spread;

  /// How far the stub is pulled out: 0 hangs on, 1 is ready to hand in.
  final double loose;

  /// How far it is torn from the top down, 0 to 1.
  final double tear;

  /// How far both halves have dropped after they came apart, 0 to 1.
  final double fall;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final drop = fall * fall;
    final fade = (1 - fall * 1.35).clamp(0.0, 1.0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(right: stubWidth),
          child: _Half(
            pivot: Alignment.bottomRight,
            turn: -.022 * tear - .1 * fall,
            move: Offset(-3 * tear - 26 * fall, 190 * drop),
            fade: fade,
            painter: PaperPainter(k.surface),
            child: child,
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          bottom: 0,
          width: stubWidth,
          child: _Half(
            pivot: Alignment.bottomLeft,
            turn: .012 * loose + .15 * tear + .75 * fall,
            move: Offset(5 * loose + 4 * tear + 64 * fall, 250 * drop),
            fade: fade,
            painter: PaperPainter(
              stubColor ?? k.surface,
              stub: true,
              ink: ink,
              spread: spread,
            ),
            child: stub,
          ),
        ),
      ],
    );
  }
}

class _Half extends StatelessWidget {
  const _Half({
    required this.pivot,
    required this.turn,
    required this.move,
    required this.fade,
    required this.painter,
    required this.child,
  });

  final Alignment pivot;
  final double turn;
  final Offset move;
  final double fade;
  final PaperPainter painter;
  final Widget child;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: move,
    child: Transform.rotate(
      angle: turn,
      alignment: pivot,
      child: Opacity(
        opacity: fade,
        child: CustomPaint(painter: painter, child: child),
      ),
    ),
  );
}

/// The shape of one part: round corners outside, half-holes where it hung on to
/// the other part.
class PaperPainter extends CustomPainter {
  const PaperPainter(
    this.color, {
    this.stub = false,
    this.ink,
    this.spread = 0,
  });

  final Color color;

  /// The stub has its holes on the left, the main part on the right.
  final bool stub;
  final Color? ink;
  final double spread;

  /// Where a stamp hits the stub, from its middle, and how big it is.
  static const stampAt = Offset(0, -11);
  static const stampSize = 42.0;

  static const _notch = 7.0;
  static const _hole = 1.9;
  static const _pitch = 8.6;

  static Path _outline(Size size) {
    final w = size.width;
    final h = size.height;
    const corner = Radius.circular(Corner.card);
    const notch = Radius.circular(_notch);
    final path = Path()
      ..moveTo(Corner.card, 0)
      ..lineTo(w - _notch, 0)
      ..arcToPoint(Offset(w, _notch), radius: notch, clockwise: false);
    final run = h - _notch * 2;
    final holes = math.max(1, (run / _pitch).floor());
    for (var i = 0; i < holes; i++) {
      final y = _notch + run / holes * (i + .5);
      path
        ..lineTo(w, y - _hole)
        ..arcToPoint(
          Offset(w, y + _hole),
          radius: const Radius.circular(_hole),
          clockwise: false,
        );
    }
    return path
      ..lineTo(w, h - _notch)
      ..arcToPoint(Offset(w - _notch, h), radius: notch, clockwise: false)
      ..lineTo(Corner.card, h)
      ..arcToPoint(Offset(0, h - Corner.card), radius: corner)
      ..lineTo(0, Corner.card)
      ..arcToPoint(const Offset(Corner.card, 0), radius: corner)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (stub) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final paper = _outline(size);
    final soaked = ink != null && spread >= 1;
    canvas.drawPath(paper, Paint()..color = soaked ? ink! : color);
    if (ink == null || soaked || spread <= 0) return;
    canvas.clipPath(paper);
    canvas.drawCircle(
      size.center(stampAt),
      stampSize / 2 + (size.longestSide * .8 - stampSize / 2) * spread,
      Paint()..color = ink!,
    );
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.color != color ||
      old.stub != stub ||
      old.ink != ink ||
      old.spread != spread;
}
