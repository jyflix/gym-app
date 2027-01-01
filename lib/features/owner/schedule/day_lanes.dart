import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'class_block.dart';
import 'week_plan.dart';
import 'week_stack.dart';

/// Seven days next to each other, one on screen at a time. Classes lie on one
/// long sheet, so a block that changes its day really crosses over.
class DayLanes extends StatelessWidget {
  const DayLanes({
    super.key,
    required this.plan,
    required this.keyOf,
    required this.pages,
    required this.coachOf,
    required this.onClass,
    required this.onGap,
    required this.onDay,
  });

  final WeekPlan plan;
  final String Function(String id) keyOf;
  final PageController pages;
  final Person Function(String id) coachOf;
  final ValueChanged<PlannedClass> onClass;

  /// A tap on free time. Null when nothing may be added.
  final void Function(int weekday, int minute)? onGap;
  final ValueChanged<int> onDay;

  /// Height of a minute. Grows with the text, so a block always holds its name.
  static double minuteOf(BuildContext context) =>
      1.24 * (MediaQuery.textScalerOf(context).scale(100) / 100).clamp(1, 1.6);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final minute = minuteOf(context);
    final height = (dayTo - dayFrom) * minute;
    final labels = MediaQuery.textScalerOf(context).scale(42).ceilToDouble();
    return Padding(
      padding: gutter,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labels,
            height: height + 16,
            child: ExcludeSemantics(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var h = dayFrom ~/ 60; h <= dayTo ~/ 60; h++)
                    Positioned(
                      top: (h * 60 - dayFrom) * minute,
                      left: 0,
                      child: Text(
                        Fmt.minuteOfDay(h * 60),
                        style: KType.micro.tint(k.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                return NotificationListener<ScrollEndNotification>(
                  onNotification: (_) {
                    if (pages.hasClients) {
                      onDay((pages.page ?? 0).round() + 1);
                    }
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: pages,
                    scrollDirection: Axis.horizontal,
                    physics: const PageScrollPhysics(
                      parent: ClampingScrollPhysics(),
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTapUp: onGap == null
                          ? null
                          : (d) => onGap?.call(
                              (d.localPosition.dx ~/ w).clamp(0, 6) + 1,
                              _slotAt((d.localPosition.dy - 8) / minute),
                            ),
                      child: CustomPaint(
                        painter: _Hours(minute: minute, line: k.line, day: w),
                        child: SizedBox(
                          width: w * 7,
                          height: height + 16,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: RepaintBoundary(
                              child: WeekStack(
                                classes: plan.classes,
                                keyOf: keyOf,
                                day: w,
                                minute: minute,
                                builder: (context, c) => ClassBlock(
                                  planned: c,
                                  coach: coachOf(c.slot.trainerId),
                                  onTap: () => onClass(c),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The half hour under a finger.
  static int _slotAt(double minutes) =>
      (dayFrom + minutes ~/ 30 * 30).clamp(dayFrom, dayTo - 30);
}

class _Hours extends CustomPainter {
  const _Hours({required this.minute, required this.line, required this.day});

  final double minute;
  final Color line;
  final double day;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var h = 0; h <= (dayTo - dayFrom) ~/ 60; h++) {
      final y = 8 + h * 60 * minute;
      for (var d = 0; d < 7; d++) {
        canvas.drawLine(
          Offset(d * day + 3, y),
          Offset((d + 1) * day - 3, y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Hours old) =>
      old.minute != minute || old.line != line || old.day != day;
}
