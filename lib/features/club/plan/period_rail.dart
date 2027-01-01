import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The paid time as a rail. A plate rolls along it from the first day to the
/// last: what lies behind it is used, what shines ahead is left. Renew, and it
/// rolls back.
class PeriodRail extends StatelessWidget {
  const PeriodRail({
    super.key,
    required this.start,
    required this.end,
    required this.at,
    this.paused = false,
    this.endsOn,
  });

  final DateTime start;
  final DateTime end;

  /// Where the plate stands.
  final DateTime at;

  /// Parks the plate.
  final bool paused;

  /// The last day to print, when it will differ from [end].
  final DateTime? endsOn;

  static const _plate = 76.0;
  static const _rail = 7.0;

  double _share(DateTime t) {
    final all = end.difference(start).inMinutes;
    return all <= 0 ? 1 : (t.difference(start).inMinutes / all).clamp(0.0, 1.0);
  }

  /// The first of every month on the way, as shares of the rail.
  List<double> get _months => [
    for (
      var m = DateTime(start.year, start.month + 1);
      m.isBefore(end);
      m = DateTime(m.year, m.month + 1)
    )
      _share(m),
  ];

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final used = _share(at);
    return Semantics(
      label: 'Used so far',
      value: '${(used * 100).round()} percent',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _plate + _rail,
            child: LayoutBuilder(
              builder: (context, box) {
                final way = box.maxWidth - _plate;
                return SpringBuilder(
                  from: 0,
                  to: used,
                  mass: Mass.kg25,
                  delay: const Duration(milliseconds: 260),
                  builder: (context, v, _) {
                    final x = way * v.clamp(0, 1);
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RailPainter(
                              // Once all of it is used, nothing shines.
                              from: v > .999 ? box.maxWidth : x + _plate / 2,
                              months: [
                                for (final m in _months) _plate / 2 + way * m,
                              ],
                              height: _rail,
                              ahead: k.floorAccent,
                              behind: k.onFloor.withValues(alpha: .24),
                              notch: k.floor,
                            ),
                          ),
                        ),
                        Positioned(
                          left: x,
                          top: 0,
                          child: PlateDisc(
                            plate: k.plate,
                            size: _plate,
                            turn: x / (math.pi * _plate),
                            child: paused
                                ? Icon(
                                    Ph.pauseFill,
                                    size: 26,
                                    color: k.plate.onFill,
                                  )
                                : null,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          const V(10),
          Row(
            children: [
              Text(
                Fmt.fullDate(start),
                style: KType.caption.tint(k.onFloorMuted),
              ),
              const Spacer(),
              Text(
                Fmt.fullDate(endsOn ?? end),
                style: KType.caption.weight(620).tint(k.onFloor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  _RailPainter({
    required this.from,
    required this.months,
    required this.height,
    required this.ahead,
    required this.behind,
    required this.notch,
  });

  /// Where the plate touches the rail.
  final double from;
  final List<double> months;
  final double height;
  final Color ahead;
  final Color behind;
  final Color notch;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height - height;
    final round = Radius.circular(height / 2);
    canvas.drawRRect(
      RRect.fromLTRBR(0, top + 1.5, size.width, size.height - 1.5, round),
      Paint()..color = behind,
    );
    if (from < size.width - height) {
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          from,
          top,
          size.width,
          size.height,
          topRight: round,
          bottomRight: round,
        ),
        Paint()..color = ahead,
      );
    }
    final cut = Paint()
      ..color = notch
      ..strokeWidth = 2;
    for (final x in months) {
      canvas.drawLine(Offset(x, top), Offset(x, size.height), cut);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.from != from ||
      old.ahead != ahead ||
      old.behind != behind ||
      old.notch != notch ||
      old.months.length != months.length;
}
