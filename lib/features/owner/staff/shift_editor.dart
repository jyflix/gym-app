import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'staff_math.dart';

/// When someone works: a bar on the day, a start, an end, and the days of the
/// week. Changes [value] step by step.
class ShiftEditor extends StatelessWidget {
  const ShiftEditor({
    super.key,
    required this.value,
    required this.plate,
    required this.onChanged,
  });

  final StaffProfile value;

  /// Plate of the role, for the bar.
  final Plate plate;
  final ValueChanged<StaffProfile> onChanged;

  /// Half an hour at a time, and at least an hour of work.
  static const _step = 30;
  static const _shortest = 60;

  void _toggle(int day) {
    final off = value.daysOff.contains(day)
        ? [
            for (final d in value.daysOff)
              if (d != day) d,
          ]
        : [...value.daysOff, day];
    onChanged(value.copyWith(daysOff: off..sort()));
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    // Spaces keep the time off the buttons.
    String time(num minute) =>
        '\u00A0\u00A0${Fmt.minuteOfDay(minute.round() % 1440)}\u00A0\u00A0';
    final hours = (value.endMinute - value.startMinute) / 60;
    final days = 7 - value.daysOff.toSet().length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShiftBar(
          start: value.startMinute,
          end: value.endMinute,
          plate: plate,
          idle: days == 0,
        ),
        const V(Gap.lg),
        KGroup(
          children: [
            SettingRow(
              title: 'Starts',
              control: KStepper(
                label: 'start time',
                value: value.startMinute.toDouble(),
                min: 0,
                max: (value.endMinute - _shortest).toDouble(),
                step: _step.toDouble(),
                compact: true,
                format: time,
                onChanged: (v) =>
                    onChanged(value.copyWith(startMinute: v.round())),
              ),
            ),
            SettingRow(
              title: 'Ends',
              control: KStepper(
                label: 'end time',
                value: value.endMinute.toDouble(),
                min: (value.startMinute + _shortest).toDouble(),
                max: 1440,
                step: _step.toDouble(),
                compact: true,
                format: time,
                onChanged: (v) =>
                    onChanged(value.copyWith(endMinute: v.round())),
              ),
            ),
          ],
        ),
        const V(Gap.lg),
        _Week(off: value.daysOff, plate: plate, onToggle: _toggle),
        const V(Gap.md),
        Text(
          days == 0
              ? 'Pick at least one working day.'
              : '${Fmt.plain(hours)} hours a day, ${days == 1 ? 'one day' : '$days days'} a week.',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.muted),
        ),
      ],
    );
  }
}

/// Working hours as a bar on a day from 5 am to midnight. Its ends move with a
/// little weight.
class ShiftBar extends StatelessWidget {
  const ShiftBar({
    super.key,
    required this.start,
    required this.end,
    required this.plate,
    this.idle = false,
  });

  final int start;
  final int end;
  final Plate plate;

  /// No working days: the bar is there, but nobody is on it.
  final bool idle;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final opens = math.min(300, start).toDouble();
    return Semantics(
      label: 'Works from ${Fmt.minuteOfDay(start)} to ${Fmt.minuteOfDay(end)}',
      child: SpringBuilder(
        to: start.toDouble(),
        builder: (context, from, _) => SpringBuilder(
          to: end.toDouble(),
          builder: (context, to, _) => CustomPaint(
            size: Size(
              double.infinity,
              34 + MediaQuery.textScalerOf(context).scale(20),
            ),
            painter: _BarPainter(
              from: from,
              to: to,
              opens: opens,
              color: idle ? k.line : plate.fill,
              track: k.sunken,
              style: KType.micro.weight(540).tint(k.muted),
              scaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.from,
    required this.to,
    required this.opens,
    required this.color,
    required this.track,
    required this.style,
    required this.scaler,
  });

  final double from;
  final double to;
  final double opens;
  final Color color;
  final Color track;
  final TextStyle style;
  final TextScaler scaler;

  static const _tall = 30.0;

  @override
  void paint(Canvas canvas, Size size) {
    double x(num minute) => (minute - opens) / (1440 - opens) * size.width;
    const round = Radius.circular(9);
    canvas.drawRRect(
      RRect.fromLTRBR(0, 0, size.width, _tall, round),
      Paint()..color = track,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        x(from).clamp(0, size.width),
        0,
        x(to).clamp(0, size.width),
        _tall,
        round,
      ),
      Paint()..color = color,
    );
    for (final hour in const [6, 12, 18, 24]) {
      final p = TextPainter(
        text: TextSpan(text: Fmt.minuteOfDay(hour * 60 % 1440), style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final left = (x(hour * 60) - p.width / 2).clamp(
        0.0,
        math.max(0.0, size.width - p.width),
      );
      p.paint(canvas, Offset(left.toDouble(), _tall + 7));
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.from != from ||
      old.to != to ||
      old.color != color ||
      old.track != track ||
      old.style != style ||
      old.scaler != scaler;
}

/// Seven plates, Monday to Sunday. The coloured ones are working days.
class _Week extends StatelessWidget {
  const _Week({required this.off, required this.plate, required this.onToggle});

  final List<int> off;
  final Plate plate;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        for (var d = 1; d <= 7; d++)
          Expanded(
            child: Pressable(
              onTap: () => onToggle(d),
              selected: !off.contains(d),
              haptic: Haptic.medium,
              scale: .88,
              radius: 24,
              label: Fmt.weekday(DateTime(2024, 1, d)),
              child: SizedBox(
                height: 50,
                child: Center(
                  child: SpringBuilder(
                    to: off.contains(d) ? 0 : 1,
                    builder: (context, v, _) {
                      final on = v.clamp(0.0, 1.0);
                      return SizedBox.square(
                        dimension: 38,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: k.sunken,
                                shape: BoxShape.circle,
                              ),
                              child: const SizedBox.expand(),
                            ),
                            Transform.scale(
                              scale: v.clamp(0, 1.15),
                              child: PlateDisc(
                                plate: plate,
                                size: 38,
                                detail: PlateDetail.simple,
                                turn: v * .5,
                                child: const SizedBox.shrink(),
                              ),
                            ),
                            Text(
                              'MTWTFSS'[d - 1],
                              textScaler: TextScaler.noScaling,
                              style: KType.label.tint(
                                Color.lerp(k.muted, plate.onFill, on) ??
                                    k.muted,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Lets the owner change when someone works. Returns the new details, or null
/// when it was closed.
Future<StaffProfile?> editHours(
  BuildContext context, {
  required StaffProfile work,
  required String name,
  required Plate plate,
}) {
  var draft = work;
  return showKSheet<StaffProfile>(
    context,
    title: 'When does $name work?',
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShiftEditor(
            value: draft,
            plate: plate,
            onChanged: (v) => setState(() => draft = v),
          ),
          const V(Gap.xl),
          KButton(
            'Save hours',
            expand: true,
            onPressed: daysOffWords(draft.daysOff) == 'no working days'
                ? null
                : () => Navigator.pop(context, draft),
          ),
        ],
      ),
    ),
  );
}
