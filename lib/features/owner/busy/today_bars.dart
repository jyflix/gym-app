import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/chart_motion.dart';
import '../../../core/charts/chart_reading.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/words.dart';
import '../pulse/usual.dart';
import 'busy_words.dart';

/// The first hour that counts. Before it, nobody trains.
const firstHour = 5;

/// Today, hour by hour, against what is usual on this weekday. The bars fill up
/// from the morning to now and stop there, while the line of a usual day goes on
/// to midnight.
class TodayAgainstUsual extends ConsumerStatefulWidget {
  const TodayAgainstUsual({super.key});

  @override
  ConsumerState<TodayAgainstUsual> createState() => _TodayAgainstUsualState();
}

class _TodayAgainstUsualState extends ConsumerState<TodayAgainstUsual> {
  /// The hour under the finger.
  int? _hour;

  static String _verdict(int inside, int usual, DateTime t) {
    final day = Fmt.weekday(t);
    final gap = (inside - usual).abs();
    if (gap <= math.max(2, usual * .15)) return 'Like any other $day';
    return inside > usual ? 'Busier than usual' : 'Quieter than usual';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref
      ..watch(gymProvider.select((g) => g.visits))
      ..watch(gymProvider.select((g) => g.traffic));
    final gym = ref.read(gymProvider);
    final t = now();
    final today = crowdToday(gym, t);
    final usual = gym.typicalWeek[t.weekday - 1];
    final usualNow = usualCrowd(gym, t);
    final read = _hour;
    final at = read == null || read == t.hour ? null : atMinute(read * 60);
    final was = at == null
        ? today.last
        : read! < today.length
        ? today[read]
        : null;
    return Section(
      title: _verdict(today.last, usualNow, t),
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Figure(
                    value: was,
                    label: at == null ? 'inside now' : 'today at $at',
                    mark: _Mark(k.accent, bar: true),
                  ),
                ),
                const H(Gap.md),
                Expanded(
                  child: _Figure(
                    value: at == null ? usualNow : usual[read!].round(),
                    label: at == null
                        ? 'on a usual ${Fmt.weekday(t)}'
                        : 'usually at $at',
                    mark: _Mark(k.ink, bar: false),
                  ),
                ),
              ],
            ),
            const V(Gap.lg),
            _Bars(
              today: [
                for (var h = firstHour; h < 24; h++)
                  h < today.length ? today[h].toDouble() : 0,
              ],
              usual: usual.sublist(firstHour),
              nowAt: t.hour - firstHour,
              reading: read == null ? null : read - firstHour,
              onRead: (i) =>
                  setState(() => _hour = i == null ? null : i + firstHour),
            ),
          ],
        ),
      ),
    );
  }
}

/// A number, and which mark of the chart it belongs to.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.label, required this.mark});

  /// Null for an hour that is still to come.
  final int? value;
  final String label;
  final Widget mark;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final v = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (v == null)
          Text('–', style: KType.figure.tint(k.faint))
        else
          RollingNumber(v, format: Fmt.number, style: KType.figure.tint(k.ink)),
        const V(3),
        Row(
          children: [
            mark,
            const H(7),
            Expanded(child: Text(label, style: KType.caption.tint(k.muted))),
          ],
        ),
      ],
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark(this.color, {required this.bar});

  final Color color;
  final bool bar;

  @override
  Widget build(BuildContext context) => Container(
    width: bar ? 9 : 13,
    height: bar ? 13 : 2.5,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

class _Bars extends StatefulWidget {
  const _Bars({
    required this.today,
    required this.usual,
    required this.nowAt,
    required this.reading,
    required this.onRead,
  });

  /// One value per hour from [firstHour] on. Zero for hours to come.
  final List<double> today;
  final List<double> usual;

  /// The running hour. Negative at night.
  final int nowAt;
  final int? reading;
  final ValueChanged<int?> onRead;

  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars>
    with TickerProviderStateMixin, ChartEntrance {
  late final _fills = SpringSet(this)
    ..place(List.filled(widget.today.length, 0));

  @override
  void enter({required bool still}) {
    if (still) return _fills.place(widget.today);
    final stagger = staggerFor(widget.nowAt + 1, total: .7);
    _fills.aim(widget.today, delay: (i) => .15 + i * stagger);
  }

  @override
  void didUpdateWidget(_Bars old) {
    super.didUpdateWidget(old);
    if (!entered) return;
    for (final (i, v) in widget.today.indexed) {
      if (v == _fills.target(i)) continue;
      Motion.reduced(context)
          ? _fills.place(widget.today)
          : _fills.aim(widget.today);
      return;
    }
  }

  @override
  void dispose() {
    _fills.dispose();
    super.dispose();
  }

  static String _name(int i) => Fmt.minuteOfDay((i + firstHour) * 60);

  String _describe(int i) => i > widget.nowAt
      ? '${_name(i)}, usually ${widget.usual[i].round()}'
      : '${_name(i)}, ${widget.today[i].round()} today, usually ${widget.usual[i].round()}';

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final count = widget.today.length;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) => ChartTouch(
        count: count,
        markAt: (at) =>
            (at.dx / box.maxWidth * count).floor().clamp(0, count - 1),
        reading: widget.reading,
        onRead: widget.onRead,
        label: 'People inside today, hour by hour',
        summary: widget.nowAt < 0
            ? 'The day has not started'
            : _describe(widget.nowAt),
        describe: _describe,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(box.maxWidth, 112 + scaler.scale(20)),
            painter: _BarsPainter(
              fills: _fills,
              usual: widget.usual,
              most: [...widget.usual, ...widget.today, 4.0].reduce(math.max),
              nowAt: widget.nowAt,
              reading: widget.reading,
              scaler: scaler,
              past: Color.lerp(k.surface, k.accent, .42)!,
              present: k.accent,
              well: k.sunken,
              line: k.ink,
              text: k.muted,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.fills,
    required this.usual,
    required this.most,
    required this.nowAt,
    required this.reading,
    required this.scaler,
    required this.past,
    required this.present,
    required this.well,
    required this.line,
    required this.text,
  }) : super(repaint: fills);

  final SpringSet fills;
  final List<double> usual;
  final double most;
  final int nowAt;
  final int? reading;
  final TextScaler scaler;
  final Color past;
  final Color present;
  final Color well;
  final Color line;
  final Color text;

  static const _gap = 2.5;
  static const _tall = 112.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / usual.length;
    final paint = Paint();
    final steps = Path();
    final strong = reading ?? nowAt;
    double top(double v) => _tall - (v / most) * (_tall - 8);
    void bar(int i, double v, Color color) {
      final height = _tall - top(v);
      if (height < .5) return;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            i * cell + _gap / 2,
            _tall - height,
            (i + 1) * cell - _gap / 2,
            _tall,
          ),
          const Radius.circular(3),
        ),
        paint..color = color,
      );
    }

    for (final (i, v) in usual.indexed) {
      bar(i, v, well);
      bar(i, math.max(0, fills[i]), i == strong ? present : past);
      final y = top(v);
      i == 0 ? steps.moveTo(0, y) : steps.lineTo(i * cell, y);
      steps.lineTo((i + 1) * cell, y);
    }
    canvas.drawPath(
      steps,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = line,
    );

    // Noon and every six hours around it.
    for (final hour in const [6, 12, 18, 23]) {
      final words = TextPainter(
        text: TextSpan(
          text: Fmt.minuteOfDay(hour * 60),
          style: KType.micro.tint(text),
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final x = (hour - firstHour + .5) * cell - words.width / 2;
      words
        ..paint(canvas, Offset(x.clamp(0, size.width - words.width), _tall + 6))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.reading != reading ||
      old.nowAt != nowAt ||
      old.most != most ||
      old.line != line ||
      old.scaler != scaler ||
      old.usual != usual;
}
