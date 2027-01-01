import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// One person's working day.
typedef Shift = ({Person who, int start, int end});

/// Everyone who works on the day of [t], the first to start on top.
List<Shift> shiftsOn(GymState g, DateTime t) =>
    [
      for (final p in g.team)
        if (g.staff[p.id] case final work?
            when !work.daysOff.contains(t.weekday) &&
                work.endMinute > work.startMinute)
          (who: p, start: work.startMinute, end: work.endMinute),
    ]..sort((a, b) {
      final start = a.start.compareTo(b.start);
      return start != 0 ? start : a.end.compareTo(b.end);
    });

int minuteOf(DateTime t) => t.hour * 60 + t.minute;

/// Who works when. A line runs through the day until it is now, and lights up
/// everyone it finds at work. Drag it to see who is there at another hour.
class ShiftBoard extends StatefulWidget {
  const ShiftBoard({super.key, required this.shifts});

  final List<Shift> shifts;

  @override
  State<ShiftBoard> createState() => _ShiftBoardState();
}

class _ShiftBoardState extends State<ShiftBoard>
    with SingleTickerProviderStateMixin {
  /// The line, in minutes after midnight.
  late final AnimationController _line = AnimationController.unbounded(
    vsync: this,
    value: _opens.toDouble(),
  );
  late final Timer _clock = Timer.periodic(
    const Duration(seconds: 20),
    (_) => _toNow(),
  );
  bool _started = false;

  /// The minute someone dragged the line to. Null while it shows now.
  int? _looking;

  /// The stretch of the day that is drawn.
  int get _opens =>
      math.max(0, widget.shifts.fold(540, (m, s) => math.min(m, s.start)) - 60);
  int get _closes => math.min(
    1440,
    widget.shifts.fold(1080, (m, s) => math.max(m, s.end)) + 60,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _clock;
    if (Motion.reduced(context)) return _toNow();
    // The day so far, in a second. Time doesn't bounce.
    _line.animateTo(
      minuteOf(now()).toDouble(),
      duration: const Duration(milliseconds: 1250),
      curve: const Cubic(.3, .2, .1, 1),
    );
  }

  @override
  void dispose() {
    _clock.cancel();
    _line.dispose();
    super.dispose();
  }

  void _toNow() {
    if (!mounted || _looking != null) return;
    final to = minuteOf(now()).toDouble();
    Motion.reduced(context)
        ? _line.value = to
        : _line.springTo(to, mass: Mass.kg15);
  }

  void _look(double dx, double width) {
    final at = (_opens + dx / width * (_closes - _opens)).clamp(
      _opens.toDouble(),
      _closes.toDouble(),
    );
    _line.stop();
    _line.value = at;
    // Ten minutes is as fine as a finger gets.
    final minute = (at / 10).round() * 10;
    if (minute == _looking) return;
    if (minute ~/ 60 != (_looking ?? -60) ~/ 60) Haptics.fire(Haptic.select);
    setState(() => _looking = minute);
  }

  void _letGo() {
    setState(() => _looking = null);
    _toNow();
  }

  /// What is written on the line: the time, and who is there at another one.
  String _label(double at) {
    final looking = _looking;
    if (looking == null) return Fmt.minuteOfDay(at.round().clamp(0, 1439));
    final on = widget.shifts
        .where((s) => looking >= s.start && looking < s.end)
        .length;
    return '${Fmt.minuteOfDay(looking.clamp(0, 1439))}, ${on == 0 ? 'nobody' : on} at work';
  }

  String get _words => [
    for (final s in widget.shifts)
      '${s.who.name}, ${s.who.role.label.toLowerCase()}, ${Fmt.minuteOfDay(s.start)} to ${Fmt.minuteOfDay(s.end)}',
  ].join('. ');

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final row = scaler.scale(13) * 1.25 + 9;
    final pill = scaler.scale(11.5) * 1.2 + 8;
    return LayoutBuilder(
      builder: (context, box) => Semantics(
        container: true,
        label: 'Shifts today',
        value: _words,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => _look(d.localPosition.dx, box.maxWidth),
          onHorizontalDragUpdate: (d) =>
              _look(d.localPosition.dx, box.maxWidth),
          onHorizontalDragEnd: (_) => _letGo(),
          onHorizontalDragCancel: () {
            if (_looking != null) _letGo();
          },
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(
                box.maxWidth,
                pill +
                    8 +
                    widget.shifts.length * (row + _BoardPainter.gap) +
                    22,
              ),
              painter: _BoardPainter(
                line: _line,
                shifts: widget.shifts,
                opens: _opens,
                closes: _closes,
                row: row,
                pill: pill,
                labelOf: _label,
                scaler: scaler,
                k: k,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.line,
    required this.shifts,
    required this.opens,
    required this.closes,
    required this.row,
    required this.pill,
    required this.labelOf,
    required this.scaler,
    required this.k,
  }) : super(repaint: line);

  final Animation<double> line;
  final List<Shift> shifts;
  final int opens;
  final int closes;

  /// Height of a bar, and of the time on top of the line.
  final double row;
  final double pill;

  /// What to write on the line when it is at a minute.
  final String Function(double minute) labelOf;
  final TextScaler scaler;
  final KPalette k;

  static const gap = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    double x(num minute) => (minute - opens) / (closes - opens) * size.width;
    final at = line.value;
    final top = pill + 8;
    final bottom = top + shifts.length * (row + gap);

    _hours(canvas, size, x, top: top - 4, bottom: bottom);
    for (final (i, s) in shifts.indexed) {
      _bar(
        canvas,
        s,
        Rect.fromLTRB(
          x(s.start),
          top + i * (row + gap),
          x(s.end),
          top + i * (row + gap) + row,
        ),
        x(at),
        at,
      );
    }
    // Before the first and after the last shift there is no line to draw.
    if (at < opens || at > closes) return;
    canvas.drawLine(
      Offset(x(at), pill - 1),
      Offset(x(at), bottom),
      Paint()
        ..color = k.onFloor
        ..strokeWidth = 2,
    );
    final time = _text(
      labelOf(at),
      KType.micro.weight(700).tabular.tint(k.floor),
    );
    final wide = time.width + 14;
    final left = (x(at) - wide / 2).clamp(0.0, size.width - wide);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, 0, wide, pill),
        Radius.circular(pill / 2),
      ),
      Paint()..color = k.onFloor,
    );
    time.paint(canvas, Offset(left + 7, (pill - time.height) / 2));
    time.dispose();
  }

  TextPainter _text(String text, TextStyle style, {double? width}) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: width ?? double.infinity);

  /// Every third hour, with a hairline behind the bars.
  void _hours(
    Canvas canvas,
    Size size,
    double Function(num minute) x, {
    required double top,
    required double bottom,
  }) {
    final hair = Paint()
      ..color = k.onFloor.withValues(alpha: .1)
      ..strokeWidth = 1;
    for (var h = (opens / 180).ceil() * 3; h * 60 <= closes; h += 3) {
      final at = x(h * 60);
      canvas.drawLine(Offset(at, top), Offset(at, bottom), hair);
      final name = _text(
        Fmt.minuteOfDay(h * 60 % 1440),
        KType.micro.weight(540).tint(k.onFloorMuted),
      );
      name.paint(
        canvas,
        Offset(
          (at - name.width / 2).clamp(0, size.width - name.width),
          bottom + 3,
        ),
      );
      name.dispose();
    }
  }

  void _bar(Canvas canvas, Shift s, Rect box, double cut, double at) {
    final plate = s.who.role.plate;
    // Lights up when the line comes in, and goes out when it leaves.
    final on =
        ((at - s.start) / 12).clamp(0.0, 1.0) *
        ((s.end - at) / 12).clamp(0.0, 1.0);
    final round = RRect.fromRectAndRadius(box, const Radius.circular(8));
    Color over(double alpha) => Color.lerp(k.floor, plate.fill, alpha)!;
    canvas.drawRRect(round, Paint()..color = over(.26 + .2 * on));
    final split = cut.clamp(box.left, box.right);
    if (on == 0) {
      _name(canvas, s, box, k.onFloor.withValues(alpha: .62));
      return;
    }
    // What is done shines. What is still to come stays dim.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(box.left, box.top, split, box.bottom));
    canvas.drawRRect(round, Paint()..color = over(.26 + .74 * on));
    _name(canvas, s, box, plate.onFill);
    canvas.restore();
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(split, box.top, box.right, box.bottom));
    _name(canvas, s, box, k.onFloor);
    canvas.restore();
  }

  void _name(Canvas canvas, Shift s, Rect box, Color color) {
    final name = TextPainter(
      text: TextSpan(
        text: s.who.firstName,
        children: [
          TextSpan(
            text: '  ${s.who.role.label}',
            style: KType.caption.size(12.5),
          ),
        ],
        style: KType.label.size(13).tint(color),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(0, box.width - 18));
    name.paint(canvas, Offset(box.left + 9, box.center.dy - name.height / 2));
    name.dispose();
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
