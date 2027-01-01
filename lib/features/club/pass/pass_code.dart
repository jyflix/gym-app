import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../../../core/core.dart';

/// How long a code lives before the next one takes its place.
const passCodeLife = Duration(seconds: 30);

/// Goes up by one every [passCodeLife].
int passCounter(DateTime at) =>
    at.millisecondsSinceEpoch ~/ passCodeLife.inMilliseconds;

/// What the scanner at the gate reads: who it is, and a counter that moves on,
/// so a photo of someone else's code goes stale.
String passCode(String personId, int counter) => 'KNURL:$personId:$counter';

/// Keeps time for the pass: hands out the counter of this moment, and how much
/// of its life is left.
class PassClock extends StatefulWidget {
  const PassClock({super.key, required this.builder});

  /// [passed] is how many codes have gone by since this opened. [left] runs
  /// from 1 to 0 and only repaints, so [builder] runs once per code.
  final Widget Function(
    BuildContext context,
    int counter,
    int passed,
    Animation<double> left,
  )
  builder;

  @override
  State<PassClock> createState() => _PassClockState();
}

class _PassClockState extends State<PassClock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _left = AnimationController(
    vsync: this,
    value: 1,
    // A clock keeps its pace, also for people who asked for less motion.
    animationBehavior: AnimationBehavior.preserve,
  );
  final int _first = passCounter(now());
  late int _counter;

  @override
  void initState() {
    super.initState();
    _sync();
    _left.addStatusListener((s) {
      if (s == AnimationStatus.dismissed) setState(_sync);
    });
  }

  void _sync() {
    final t = now();
    final life = passCodeLife.inMilliseconds;
    final left = life - t.millisecondsSinceEpoch % life;
    _counter = passCounter(t);
    _left
      ..value = left / life
      ..animateBack(0, duration: Duration(milliseconds: left));
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _counter, _counter - _first, _left);
}

/// A QR code written in chalk: the marks pop in from the middle. At rest it is
/// plain black on white, so every scanner reads it. Put it on a white ground
/// with a margin of four marks around it.
class CodeMarks extends StatefulWidget {
  const CodeMarks(
    this.data, {
    super.key,
    required this.size,
    this.delay = Duration.zero,
  });

  final String data;
  final double size;
  final Duration delay;

  /// Marks along one side.
  static const side = 29;

  @override
  State<CodeMarks> createState() => _CodeMarksState();
}

class _CodeMarksState extends State<CodeMarks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late _Marks _marks = _Marks.of(widget.data);
  _Marks? _before;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _play(after: widget.delay);
  }

  @override
  void didUpdateWidget(CodeMarks old) {
    super.didUpdateWidget(old);
    if (old.data == widget.data) return;
    _before = _marks;
    _marks = _Marks.of(widget.data);
    _play();
  }

  void _play({Duration after = Duration.zero}) {
    if (Motion.reduced(context)) {
      _pop.value = 1;
      return;
    }
    final run = _pop.duration! + after;
    _pop
      ..value = 0
      ..animateTo(
        1,
        duration: run,
        curve: Interval(after.inMicroseconds / run.inMicroseconds, 1),
      );
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _MarksPainter(_pop, _marks, _before),
    ),
  );
}

/// Which squares of a code are dark.
class _Marks {
  _Marks._(this.side, this._dark);

  factory _Marks.of(String data) {
    final image = QrImage(
      QrCode(
        payload: QrPayload.fromString(data),
        // Everyone's code is the same size, whatever their id looks like.
        minTypeNumber: (CodeMarks.side - 17) ~/ 4,
      ),
    );
    final n = image.moduleCount;
    return _Marks._(n, [
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++) image.isDark(y, x),
    ]);
  }

  final int side;
  final List<bool> _dark;

  bool at(int x, int y) =>
      x >= 0 && y >= 0 && x < side && y < side && _dark[y * side + x];
}

class _MarksPainter extends CustomPainter {
  _MarksPainter(this.pop, this.marks, this.before) : super(repaint: pop);

  final Animation<double> pop;
  final _Marks marks;
  final _Marks? before;

  /// How rough a mark lands, from a fixed shuffle so it never flickers.
  static final _rough = [
    for (var i = 0; i < 97; i++) math.Random(i * 13 + 5).nextDouble(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = Colors.black;
    final cell = size.width / marks.side;
    final t = pop.value;
    if (t >= 1) return canvas.drawPath(_rest(cell), ink);

    final path = Path();
    final mid = (marks.side - 1) / 2;
    final far = mid * math.sqrt2;
    final old = before?.side == marks.side ? before : null;
    for (var y = 0; y < marks.side; y++) {
      for (var x = 0; x < marks.side; x++) {
        final dark = marks.at(x, y);
        final was = old?.at(x, y) ?? false;
        if (!dark && !was) continue;
        final c = Offset((x + .5) * cell, (y + .5) * cell);
        if (dark && was) {
          path.addRect(Rect.fromCenter(center: c, width: cell, height: cell));
          continue;
        }
        final rough = _rough[(x * 31 + y * 17) % _rough.length];
        final wait = Offset(x - mid, y - mid).distance / far * .62 + rough * .1;
        final own = ((t - wait) / .28).clamp(0.0, 1.0);
        final grown = dark
            ? Curves.easeOutBack.transform(own)
            : 1 - Curves.easeIn.transform(own);
        if (grown <= 0) continue;
        _mark(path, c, cell * grown, (1 - own) * (rough - .5) * 1.6);
      }
    }
    canvas.drawPath(path, ink);
  }

  void _mark(Path path, Offset c, double size, double turn) {
    final r = size / math.sqrt2;
    path.addPolygon([
      for (var i = 0; i < 4; i++)
        c + Offset.fromDirection(turn + math.pi / 4 + i * math.pi / 2, r),
    ], true);
  }

  /// The finished code. Neighbours melt together and only outer corners are
  /// rounded, which scanners don't mind.
  Path _rest(double cell) {
    final path = Path();
    final round = Radius.circular(cell * .42);
    for (var y = 0; y < marks.side; y++) {
      for (var x = 0; x < marks.side; x++) {
        if (!marks.at(x, y)) continue;
        final up = marks.at(x, y - 1);
        final down = marks.at(x, y + 1);
        final left = marks.at(x - 1, y);
        final right = marks.at(x + 1, y);
        // More than a pixel of overlap, so no seam shows between neighbours while
        // the card is tilted.
        const lap = 1.2;
        final r = Rect.fromLTRB(
          x * cell - (left ? lap : 0),
          y * cell - (up ? lap : 0),
          (x + 1) * cell + (right ? lap : 0),
          (y + 1) * cell + (down ? lap : 0),
        );
        path.addRRect(
          RRect.fromRectAndCorners(
            r,
            topLeft: up || left ? Radius.zero : round,
            topRight: up || right ? Radius.zero : round,
            bottomLeft: down || left ? Radius.zero : round,
            bottomRight: down || right ? Radius.zero : round,
          ),
        );
      }
    }
    return path;
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.marks != marks || old.before != before;
}

/// A thin ring that runs down around its [child] until the code changes.
class RunDownRing extends StatelessWidget {
  const RunDownRing({
    super.key,
    required this.left,
    required this.size,
    required this.color,
    required this.track,
    required this.child,
  });

  final Animation<double> left;
  final double size;
  final Color color;
  final Color track;
  final Widget child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _RunDownPainter(left, color, track),
      child: SizedBox.square(
        dimension: size,
        child: Center(child: child),
      ),
    ),
  );
}

class _RunDownPainter extends CustomPainter {
  _RunDownPainter(this.left, this.color, this.track) : super(repaint: left);

  final Animation<double> left;
  final Color color;
  final Color track;

  static const _width = 3.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_width / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..color = track;
    canvas.drawOval(rect, p);
    p
      ..color = color
      ..strokeCap = StrokeCap.round;
    final sweep = 2 * math.pi * left.value;
    canvas.drawArc(rect, -math.pi / 2 - sweep, sweep, false, p);
  }

  @override
  bool shouldRepaint(_RunDownPainter old) =>
      old.left != left || old.color != color || old.track != track;
}
