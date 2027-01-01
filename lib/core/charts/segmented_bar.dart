import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/springs.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'chart_axes.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_legend.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_words.dart';

/// One whole, split into parts.
///
/// The parts slide on from the right and stop against each other, like plates
/// on a bar. Each shows its share if it has the room. Tap one to read it.
class SegmentedBar extends StatefulWidget {
  const SegmentedBar({
    super.key,
    required this.parts,
    this.format,
    this.caption,
    this.onFloor = false,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Parts of a whole',
  });

  /// In the order of the chart colours. There are five colours, so from six
  /// parts on the last ones are added up as "Other".
  final List<(String label, double value)> parts;
  final ChartFormat? format;

  /// The line above the bar. Defaults to the sum, as in "412 in total".
  final String? caption;

  /// Colours for the dark floor.
  final bool onFloor;
  final String emptyText;

  /// What the bar is about, for screen readers.
  final String semanticLabel;

  @override
  State<SegmentedBar> createState() => _SegmentedBarState();
}

class _SegmentedBarState extends State<SegmentedBar>
    with TickerProviderStateMixin, ChartEntrance {
  /// Share of the whole, per part.
  late final _shares = SpringSet(this);

  /// How far each part has slid on: 0 is off the end, 1 is in place.
  late final _slides = SpringSet(this);
  late final _readout = Readout(this);

  late ChartInk _ink;
  late List<String> _names;
  late List<double> _values;
  List<TextPainter> _labels = const [];
  int? _reading;
  int _said = 0;

  double get _total => _values.fold(0, (s, v) => s + v);
  double _share(int i) => _total == 0 ? 0 : _values[i] / _total;
  ChartFormat get _format => widget.format ?? chartNumber;

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(SegmentedBar old) {
    super.didUpdateWidget(old);
    _prepare();
    if (!entered) return;
    final still = Motion.reduced(context);
    final targets = [for (var i = 0; i < _values.length; i++) _share(i)];
    if (_shares.isEmpty) return enter(still: still);
    if (_shares.length != targets.length) {
      _shares.place([
        for (var i = 0; i < targets.length; i++)
          i < _shares.length ? _shares[i] : 0,
      ]);
      _slides.place(List.filled(targets.length, 1));
      _said = 0;
      if (_reading != null) _read(null);
    }
    still ? _shares.place(targets) : _shares.aim(targets);
  }

  void _prepare() {
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    final most = _ink.series.length;
    _names = foldNames([for (final (name, _) in widget.parts) name], most);
    _values = foldTail([
      for (final (_, v) in widget.parts) v.isFinite ? math.max(0, v) : 0,
    ], most);
    for (final l in _labels) {
      l.dispose();
    }
    final scaler = MediaQuery.textScalerOf(context);
    _labels = [
      for (var i = 0; i < _values.length; i++)
        TextPainter(
          text: TextSpan(
            text: Fmt.percent(_share(i)),
            style: KType.micro
                .size(12)
                .weight(700)
                .tint(ChartInk.on(_ink.series[i])),
          ),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout(),
    ];
  }

  @override
  void enter({required bool still}) {
    if (_values.isEmpty) return;
    _shares.place([for (var i = 0; i < _values.length; i++) _share(i)]);
    _slides.place(List.filled(_values.length, still ? 1 : 0));
    if (!still) {
      _slides.aim(List.filled(_values.length, 1), delay: (i) => .1 + .085 * i);
    }
  }

  void _read(int? mark) {
    final still = Motion.reduced(context);
    mark == null
        ? _readout.close(still: still)
        : _readout.open(mark.toDouble(), still: still);
    setState(() {
      _reading = mark;
      _said = mark ?? _said;
    });
  }

  @override
  void dispose() {
    _shares.dispose();
    _slides.dispose();
    _readout.dispose();
    for (final l in _labels) {
      l.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_values.isEmpty) {
      return EmptyChart(
        height: 72,
        semanticLabel: widget.semanticLabel,
        text: widget.emptyText,
        onFloor: widget.onFloor,
      );
    }
    final lane = ChartBubble.heightOf(MediaQuery.textScalerOf(context)) + 7;
    String say(int i) =>
        '${_names[i]} ${_format(_values[i])}, ${Fmt.percent(_share(i))}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ChartTouch(
          count: _values.length,
          reading: _reading,
          markAt: (at) => _SegmentPainter.partAt(at.dx, context.size!, _shares),
          onRead: _read,
          label: widget.semanticLabel,
          summary: [for (var i = 0; i < _values.length; i++) say(i)].join('. '),
          describe: say,
          child: SizedBox(
            height: lane + _SegmentPainter.tall,
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                _Caption(
                  widget.caption ?? '${_format(_total)} in total',
                  readout: _readout,
                  style: KType.caption.tint(_ink.text),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _SegmentPainter(
                      ink: _ink,
                      shares: _shares,
                      slides: _slides,
                      labels: _labels,
                      readout: _readout,
                      lane: lane,
                    ),
                  ),
                ),
                ChartBubble(
                  readout: _readout,
                  ink: _ink,
                  value: _values[_said],
                  format: _format,
                  name: '${_names[_said]}, ${Fmt.percent(_share(_said))}',
                  anchor: (size) => Offset(
                    _SegmentPainter.middleOf(_readout.x.value, size, _shares),
                    lane - 7,
                  ),
                ),
              ],
            ),
          ),
        ),
        const V(Gap.md),
        ExcludeSemantics(
          child: ChartLegend(
            onFloor: widget.onFloor,
            items: [
              for (var i = 0; i < _values.length; i++)
                LegendItem(_names[i], figure: Text(_format(_values[i]))),
            ],
          ),
        ),
      ],
    );
  }
}

/// A line of text that makes way for the value bubble.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {required this.readout, required this.style});

  final String text;
  final Readout readout;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: FadeTransition(
      opacity: ReverseAnimation(readout.opacity),
      child: Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Text(
          text,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}

class _SegmentPainter extends CustomPainter {
  _SegmentPainter({
    required this.ink,
    required this.shares,
    required this.slides,
    required this.labels,
    required this.readout,
    required this.lane,
  }) : super(repaint: Listenable.merge([shares, slides, readout.motion]));

  final ChartInk ink;
  final SpringSet shares;
  final SpringSet slides;
  final List<TextPainter> labels;
  final Readout readout;
  final double lane;

  static const tall = 28.0;
  static const _gap = 2.0;

  /// A part this small still shows.
  static const _least = 3.0;

  /// Left edge and width of every part. Parts at zero have no width.
  static List<(double, double)> _spans(Size size, SpringSet shares) {
    final seen = [
      for (var i = 0; i < shares.length; i++)
        shares[i] > .0001 ? shares[i] : 0.0,
    ];
    final sum = seen.fold(0.0, (a, b) => a + b);
    if (sum <= 0) return const [];
    final count = seen.where((v) => v > 0).length;
    final room = size.width - _gap * (count - 1);
    // Slivers get their minimum, and the others share what is left.
    bool sliver(double v) => room * v / sum < _least;
    final slivers = seen.where((v) => v > 0 && sliver(v)).length;
    final large = seen.fold(0.0, (a, v) => sliver(v) ? a : a + v);
    var x = 0.0;
    final spans = <(double, double)>[];
    for (final v in seen) {
      final width = v == 0
          ? 0.0
          : sliver(v)
          ? _least
          : (room - _least * slivers) * v / large;
      spans.add((x, width));
      if (v > 0) x += width + _gap;
    }
    return spans;
  }

  static int? partAt(double dx, Size size, SpringSet shares) {
    int? best;
    var least = double.infinity;
    for (final (i, (left, width)) in _spans(size, shares).indexed) {
      if (width == 0) continue;
      final off = math.max(left - dx, dx - left - width);
      if (off < least) {
        least = off;
        best = i;
      }
    }
    return best;
  }

  /// Middle of a part, or a place between two middles.
  static double middleOf(double index, Size size, SpringSet shares) {
    final spans = _spans(size, shares);
    if (spans.isEmpty) return 0;
    final low = index.floor().clamp(0, spans.length - 1);
    final high = math.min(low + 1, spans.length - 1);
    double middle(int i) => spans[i].$1 + spans[i].$2 / 2;
    return middle(low) +
        (middle(high) - middle(low)) * (index - low).clamp(0, 1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Rect.fromLTWH(0, lane, size.width, tall);
    final paint = Paint()..color = ink.well;
    const round = Radius.circular(4);
    final spans = _spans(size, shares);
    if (spans.isEmpty) {
      canvas.drawRRect(RRect.fromRectAndRadius(bar, round), paint);
      return;
    }
    final read = readout.shown;
    canvas.save();
    canvas.clipRect(
      bar
          .inflate(4)
          .intersect(Rect.fromLTRB(0, 0, size.width, double.infinity)),
    );
    var taken = 0.0;
    for (final (i, (left, width)) in spans.indexed) {
      if (width <= 0) continue;
      // A part stops when it hits the one before it.
      final off = 1 - slides[i].clamp(0.0, 1.0);
      final x = math.max(taken, left + off * (size.width - left + 8));
      taken = x + width + _gap;
      final near = math.max(0.0, 1 - (readout.x.value - i).abs()) * read;
      final box = Rect.fromLTWH(x, bar.top - 3 * near, width, tall + 6 * near);
      paint.color = ink.series[i];
      canvas.drawRRect(RRect.fromRectAndRadius(box, round), paint);
      final label = labels[i];
      if (width >= label.width + 13) {
        label.paint(
          canvas,
          Offset(box.left + 8, bar.center.dy - label.height / 2),
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SegmentPainter old) => true;
}
