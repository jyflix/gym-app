import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/rolling_number.dart';
import '../motion/springs.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import 'chart_data.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_legend.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_scale.dart';
import 'rolling_text.dart';

/// One whole, split into parts.
///
/// The parts slide on from the right and stop against each other, like plates
/// on a bar. Each shows its share if it has the room. Tap one to read it.
class SegmentedBar extends StatelessWidget {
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
  Widget build(BuildContext context) => parts.isEmpty
      ? EmptyChart(
          height: 72,
          semanticLabel: semanticLabel,
          text: emptyText,
          onFloor: onFloor,
        )
      : _Segments(this);
}

/// A [SegmentedBar] with at least one part.
class _Segments extends StatefulWidget {
  const _Segments(this.chart);

  final SegmentedBar chart;

  @override
  State<_Segments> createState() => _SegmentsState();
}

class _SegmentsState extends State<_Segments>
    with TickerProviderStateMixin, ChartEntrance {
  /// Share of the whole, per part.
  late final _shares = SpringSet(this);

  /// How far each part has slid on: 0 is off the end, 1 is in place.
  late final _slides = SpringSet(this);
  late final _readout = Readout(this);

  late ChartInk _ink;
  late List<String> _names;
  late List<double> _values;
  late double _total;

  _ShareLabels? _labels;
  int? _reading;

  /// The part in the bubble. Stays while the bubble fades.
  int _said = 0;

  int get _count => _values.length;
  double _share(int i) => _total == 0 ? 0 : _values[i] / _total;
  List<double> get _targets => [for (var i = 0; i < _count; i++) _share(i)];
  String _format(double v) => (widget.chart.format ?? chartNumber)(v);

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(_Segments old) {
    super.didUpdateWidget(old);
    _prepare();
    if (!entered || listEquals(old.chart.parts, widget.chart.parts)) return;
    final still = Motion.reduced(context);
    if (_shares.length != _count) {
      // New parts grow from nothing at the end.
      _shares.place([
        for (var i = 0; i < _count; i++) i < _shares.length ? _shares[i] : 0,
      ]);
      _slides.place(List.filled(_count, 1));
    }
    if (_said >= _count) _said = _count - 1;
    if (_reading case final reading? when reading >= _count) {
      _reading = null;
      _readout.close(still: still);
    }
    still ? _shares.place(_targets) : _shares.aim(_targets);
  }

  void _prepare() {
    _ink = ChartInk.of(context, onFloor: widget.chart.onFloor);
    final parts = widget.chart.parts;
    final most = _ink.series.length;
    _names = foldNames([for (final (name, _) in parts) name], most);
    _values = foldTail([
      for (final (_, v) in parts) v.isFinite ? math.max(0, v) : 0,
    ], most);
    _total = _values.fold(0, (sum, v) => sum + v);

    _labels?.dispose();
    _labels = _ShareLabels(_ink, MediaQuery.textScalerOf(context));
  }

  @override
  void enter({required bool still}) {
    _shares.place(_targets);
    final on = List.filled(_count, 1.0);
    if (still) return _slides.place(on);
    _slides
      ..place(List.filled(_count, 0))
      ..aim(on, delay: (i) => .1 + .085 * i);
  }

  void _read(int? part) {
    final still = Motion.reduced(context);
    part == null
        ? _readout.close(still: still)
        : _readout.open(part.toDouble(), still: still);
    setState(() {
      _reading = part;
      _said = part ?? _said;
    });
  }

  String _say(int i) =>
      '${_names[i]} ${_format(_values[i])}, ${Fmt.percent(_share(i))}';

  @override
  void dispose() {
    _shares.dispose();
    _slides.dispose();
    _readout.dispose();
    _labels?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bubble = ChartBubble.heightOf(MediaQuery.textScalerOf(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ChartTouch(
          count: _count,
          reading: _reading,
          markAt: (at) => _SegmentPainter.partAt(at.dx, context.size!, _shares),
          onRead: _read,
          label: widget.chart.semanticLabel,
          summary: [for (var i = 0; i < _count; i++) _say(i)].join('. '),
          describe: _say,
          child: SizedBox(
            height: bubble + _SegmentPainter.lift + _SegmentPainter.tall,
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                _Caption(
                  widget.chart.caption ?? '${_format(_total)} in total',
                  readout: _readout,
                  style: KType.caption.tint(_ink.text),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _SegmentPainter(
                      ink: _ink,
                      shares: _shares,
                      slides: _slides,
                      labels: _labels!,
                      readout: _readout,
                    ),
                  ),
                ),
                ChartBubble(
                  readout: _readout,
                  ink: _ink,
                  value: _values[_said],
                  format: _format,
                  name: '${_names[_said]}, ${Fmt.percent(_share(_said))}',
                  anchor: (size) => (
                    at: Offset(
                      _SegmentPainter.middleOf(_readout.x.value, size, _shares),
                      bubble,
                    ),
                    side: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
        const V(Gap.md),
        ExcludeSemantics(
          child: ChartLegend(
            onFloor: widget.chart.onFloor,
            items: [
              for (var i = 0; i < _count; i++)
                LegendItem(
                  _names[i],
                  figure: RollingNumber(
                    _values[i],
                    format: (v) => _format(v.toDouble()),
                    style: const TextStyle(),
                    rollIn: false,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shares as text, to go inside the parts. A share passes many others on its way
/// to a new one, so each is laid out once, the first time it shows.
class _ShareLabels {
  _ShareLabels(this._ink, this._scaler);

  final ChartInk _ink;
  final TextScaler _scaler;
  final _laid = <(int part, String text), TextPainter>{};

  static final _style = KType.micro.size(12).weight(700);

  TextPainter of(int part, double share) {
    final text = Fmt.percent(share);
    return _laid[(part, text)] ??= TextPainter(
      text: TextSpan(
        text: text,
        style: _style.tint(ChartInk.on(_ink.series[part])),
      ),
      textDirection: TextDirection.ltr,
      textScaler: _scaler,
      maxLines: 1,
    )..layout();
  }

  void dispose() {
    for (final label in _laid.values) {
      label.dispose();
    }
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
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: RollingText(text, style: style),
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
  }) : super(repaint: Listenable.merge([shares, slides, readout.motion]));

  final ChartInk ink;
  final SpringSet shares;
  final SpringSet slides;
  final _ShareLabels labels;
  final Readout readout;

  /// Height of the bar. It stands on the bottom of its box.
  static const tall = 28.0;

  /// Space between the bar and the value bubble.
  static const lift = 7.0;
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
    final bar = Rect.fromLTWH(0, size.height - tall, size.width, tall);
    final paint = Paint()..color = ink.well;
    const round = Radius.circular(4);
    final spans = _spans(size, shares);
    // An empty bar, until the last part is on.
    if (spans.isEmpty || slides[slides.length - 1] < .999) {
      canvas.drawRRect(RRect.fromRectAndRadius(bar, round), paint);
    }
    if (spans.isEmpty) return;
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
      // Counts along while the part grows or shrinks.
      final label = labels.of(i, shares[i].clamp(0.0, 1.0));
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
