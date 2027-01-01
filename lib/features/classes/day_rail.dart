import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The coming days on a steel rail. The chosen day is a plate that rolls along
/// it, and turns exactly as far as it travels.
class DayRail extends StatefulWidget {
  const DayRail({
    super.key,
    required this.days,
    required this.selected,
    required this.at,
    required this.onTap,
    this.marks = const {},
    this.closed = const {},
    this.onFloor = true,
  });

  final List<DateTime> days;

  /// Index of the chosen day.
  final int selected;

  /// Where the plate is. Between two days while it rolls.
  final ValueListenable<double> at;
  final ValueChanged<int> onTap;

  /// Days that get a small plate of their own, such as days with a booking.
  final Set<int> marks;

  /// Days with nothing on. They can still be picked.
  final Set<int> closed;

  /// Colours for the dark floor, or for the page.
  final bool onFloor;

  static const _plate = 46.0;
  static const _rail = 7.0;

  static TextScaler _scalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  /// Height of the names of the weekdays, with the space below them.
  static double _names(TextScaler scaler) => scaler.scale(17) + 7;

  /// How tall it is with the current text size.
  static double heightOf(BuildContext context) =>
      _names(_scalerOf(context)) + _plate + _rail;

  @override
  State<DayRail> createState() => _DayRailState();
}

class _DayRailState extends State<DayRail> {
  static const _plate = DayRail._plate;
  static const _narrowest = 53.0;
  static const _edge = Gap.sm;

  final _scroll = ScrollController();
  double _slot = _narrowest;
  double _width = 0;

  /// The day the plate is rolling to on its own. Null when it follows a finger.
  int? _goal;

  @override
  void initState() {
    super.initState();
    widget.at.addListener(_follow);
  }

  @override
  void didUpdateWidget(DayRail old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      final far = (widget.selected - widget.at.value).abs() > .6;
      _goal = far ? widget.selected : null;
    }
    if (old.at == widget.at) return;
    old.at.removeListener(_follow);
    widget.at.addListener(_follow);
  }

  @override
  void dispose() {
    widget.at.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  /// Keeps the chosen day in view, like a camera that is a little slower than
  /// what it films.
  void _follow() {
    if (!_scroll.hasClients) return;
    final day = _goal ?? widget.at.value;
    if ((widget.at.value - day).abs() < .01) _goal = null;
    final far = _scroll.position.maxScrollExtent;
    final want = (_edge + (day + .5) * _slot - _width / 2).clamp(0.0, far);
    final gap = want - _scroll.offset;
    if (gap.abs() >= .5) _scroll.jumpTo(_scroll.offset + gap * .2);
  }

  @override
  Widget build(BuildContext context) {
    final names = DayRail._names(DayRail._scalerOf(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            _slot = math.max(
              _narrowest,
              (box.maxWidth - _edge * 2) / widget.days.length,
            );
            return SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: _edge),
              child: SizedBox(
                width: _slot * widget.days.length,
                height: names + _plate,
                child: _strip(context, names),
              ),
            );
          },
        ),
        CustomPaint(
          size: const Size(double.infinity, DayRail._rail),
          painter: _SteelPainter(bright: widget.onFloor),
        ),
      ],
    );
  }

  /// Only the plate and the lens move. The names and numbers are laid out once.
  Widget _strip(BuildContext context, double names) {
    final k = context.k;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ExcludeSemantics(child: _days(context, names, lit: false)),
        for (final i in widget.marks)
          Positioned(
            left: (i + .5) * _slot - 4,
            bottom: 0,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.onFloor ? k.floorAccent : k.accentInk,
              ),
            ),
          ),
        Positioned.fill(
          child: RepaintBoundary(
            child: ValueListenableBuilder(
              valueListenable: widget.at,
              builder: (context, at, lit) {
                final x = (at + .5) * _slot;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: x - _plate / 2,
                      top: names,
                      child: PlateDisc(
                        plate: k.plate,
                        size: _plate,
                        detail: PlateDetail.simple,
                        turn: x / (math.pi * _plate),
                        child: const SizedBox.shrink(),
                      ),
                    ),
                    ClipPath(
                      clipper: _Lens(x: x, slot: _slot, names: names),
                      child: lit,
                    ),
                  ],
                );
              },
              child: ExcludeSemantics(child: _days(context, names, lit: true)),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, d) in widget.days.indexed)
              SizedBox(
                width: _slot,
                child: Pressable(
                  onTap: () => widget.onTap(i),
                  selected: i == widget.selected,
                  haptic: Haptic.select,
                  radius: 14,
                  label: [
                    Fmt.day(d),
                    if (daysBetween(now(), d).abs() < 7) Fmt.fullDate(d),
                    if (widget.marks.contains(i)) 'you have a booking',
                    if (widget.closed.contains(i)) 'nothing on',
                  ].join(', '),
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Names and numbers of all days, the way they look under the plate ([lit]) or
  /// next to it.
  Widget _days(BuildContext context, double names, {required bool lit}) {
    final k = context.k;
    final ink = widget.onFloor ? k.onFloor : k.ink;
    final quiet = widget.onFloor ? k.onFloorMuted : k.muted;
    return Row(
      children: [
        for (final (i, d) in widget.days.indexed)
          SizedBox(
            width: _slot,
            child: Column(
              children: [
                SizedBox(
                  height: names,
                  child: Text(
                    Fmt.shortWeekday(d),
                    textScaler: DayRail._scalerOf(context),
                    style: KType.micro.size(12).tint(lit ? ink : quiet),
                  ),
                ),
                SizedBox(
                  height: _plate,
                  child: Center(
                    child: Text(
                      '${d.day}',
                      textScaler: TextScaler.noScaling,
                      style: KType.heading
                          .size(lit ? 18 : 17)
                          .tint(
                            lit
                                ? k.plate.onFill
                                : widget.closed.contains(i)
                                ? quiet.withValues(alpha: .5)
                                : ink,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A steel rail, lit from above.
class _SteelPainter extends CustomPainter {
  const _SteelPainter({required this.bright});

  /// Shines on the dark floor. On a light page that edge would get lost.
  final bool bright;

  @override
  void paint(Canvas canvas, Size size) {
    const steel = Plate.steel;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel.fill, Colors.white, bright ? .75 : .2)!,
            steel.fill,
            steel.inkOnLight,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_SteelPainter old) => old.bright != bright;
}

/// What lights up as the plate rolls past: the number under it and the name
/// above it.
class _Lens extends CustomClipper<Path> {
  const _Lens({required this.x, required this.slot, required this.names});

  final double x;
  final double slot;
  final double names;

  @override
  Path getClip(Size size) => Path()
    ..addRect(Rect.fromLTRB(x - slot / 2, 0, x + slot / 2, names))
    ..addOval(
      Rect.fromCircle(
        center: Offset(x, names + DayRail._plate / 2),
        radius: DayRail._plate / 2,
      ),
    );

  @override
  bool shouldReclip(_Lens old) =>
      old.x != x || old.slot != slot || old.names != names;
}
