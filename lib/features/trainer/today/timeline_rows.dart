import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'duty.dart';
import 'flight.dart';
import 'steel.dart';

/// One class or one-to-one on the bar. Opens its screen.
class DutyRow extends ConsumerWidget {
  const DutyRow({
    super.key,
    required this.duty,
    required this.slot,
    required this.t,
    this.from,
    this.onLand,
  });

  final Duty duty;
  final DaySlot slot;
  final DateTime t;

  /// Where it flies in from. Null when it was here all along.
  final Takeoff? from;
  final VoidCallback? onLand;

  static const plate = 46.0;
  static const _height = 62.0;
  static const _space = 12.0;

  /// Lengths of bar reach into each other, so a jolt never opens a gap.
  static const _overlap = 5.0;

  /// What is over steps back: smaller, and closer together.
  static const _pastPlate = 34.0;
  static const _pastHeight = 50.0;

  /// Room for "10:30 am" at the text size in use.
  static double timeWidth(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(56);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final live = slot.isOnAt(t);
    final over = duty.isOverAt(t);
    final (title, detail, node) = switch (duty) {
      ClassDuty(:final session) => _klass(context, ref, session, over),
      MeetingDuty(:final appointment) => _meeting(
        context,
        ref,
        appointment,
        over,
      ),
    };
    final until = live ? 'until ${Fmt.time(duty.end)}' : null;
    final line = ConstrainedBox(
      constraints: BoxConstraints(minHeight: over ? _pastHeight : _height),
      child: Row(
        children: [
          SizedBox(
            width: timeWidth(context),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: live
                  ? const _NowPill()
                  : Text(
                      Fmt.time(duty.start),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: KType.label
                          .size(12.5)
                          .tint(over ? k.muted : k.ink),
                    ),
            ),
          ),
          SizedBox(
            width: plate,
            child: Center(child: over ? _Faded(child: node) : node),
          ),
          const H(_space),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KType.strong
                      .size(over ? 14.5 : 16)
                      .tint(over ? k.muted : k.ink),
                ),
                Text(
                  [?until, detail].join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
          const H(Gap.sm),
          _DutyState(duty: duty, t: t),
        ],
      ),
    );
    return Pressable(
      onTap: () => context.push(duty.route),
      scale: .985,
      radius: 16,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: timeWidth(context),
            width: plate,
            top: -_overlap,
            bottom: -_overlap,
            child: CustomPaint(
              painter: SteelPainter(
                axis: Axis.vertical,
                faded: over ? k.bg : null,
              ),
            ),
          ),
          switch (from) {
            null => line,
            final from => Flight(
              from: from,
              anchor: Offset(timeWidth(context) + plate / 2, _height / 2),
              hold: const Duration(milliseconds: 160),
              onLand: onLand,
              child: line,
            ),
          },
        ],
      ),
    );
  }

  (String, String, Widget) _klass(
    BuildContext context,
    WidgetRef ref,
    ClassSession s,
    bool over,
  ) {
    final type = ref.watch(gymProvider.select((g) => g.classType(s.typeId)));
    final came = over && s.attended.isNotEmpty;
    return (
      type.name,
      came
          ? Fmt.count(s.attended.length, 'person came', 'people came')
          : '${s.booked.length} of ${s.capacity} booked',
      PlateMark(
        icon: Ph.usersThreeFill,
        size: over ? _pastPlate : plate,
        plate: over ? Plate.steel : null,
      ),
    );
  }

  (String, String, Widget) _meeting(
    BuildContext context,
    WidgetRef ref,
    Appointment a,
    bool over,
  ) {
    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    final here =
        !over &&
        sameDay(a.start, t) &&
        ref.watch(gymProvider.select((g) => g.isInside(a.memberId)));
    return (
      who.name,
      a.focus.isEmpty ? a.kind.label : a.focus,
      PersonAvatar(
        look: who.look,
        size: over ? _pastPlate : plate,
        present: here,
      ),
    );
  }
}

/// Lets a plate step back without the bar showing through it.
class _Faded extends StatelessWidget {
  const _Faded({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: context.k.bg, shape: BoxShape.circle),
    child: Opacity(opacity: .6, child: child),
  );
}

/// How a class or session went, or what is left to do for it.
class _DutyState extends ConsumerWidget {
  const _DutyState({required this.duty, required this.t});

  final Duty duty;
  final DateTime t;

  /// It took place, but nobody wrote it up.
  static const _finish = StatusTag('Finish it', tone: Tone.accent);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    Widget tick() => Icon(
      Ph.checkCircleFill,
      size: 20,
      color: k.faint,
      semanticLabel: 'Done',
    );
    return switch (duty) {
      MeetingDuty(:final appointment) => switch (appointment.status) {
        AppointmentStatus.done => tick(),
        AppointmentStatus.missed => const StatusTag('Missed', tone: Tone.warn),
        _ when duty.isOverAt(t) => _finish,
        _ => const SizedBox.shrink(),
      },
      ClassDuty() when !duty.isOverAt(t) => const SizedBox.shrink(),
      ClassDuty(:final session) => switch (session.status) {
        SessionStatus.scheduled || SessionStatus.live
            when ref.watch(canProvider(Permission.takeAttendance)) =>
          _finish,
        _ => tick(),
      },
    };
  }
}

/// Bare bar: time nobody has taken. Tap it to plan something.
class FreeRow extends StatelessWidget {
  const FreeRow({
    super.key,
    required this.slot,
    required this.t,
    required this.whole,
    required this.start,
    required this.onPlan,
  });

  final DaySlot slot;
  final DateTime t;

  /// The whole day is free.
  final bool whole;

  /// First time in this stretch that can be booked, or null.
  final DateTime? start;
  final ValueChanged<DateTime> onPlan;

  static const _session = Duration(hours: 1);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final past = !slot.to.isAfter(t);
    final live = slot.isOnAt(t);
    final left = live ? slot.to.difference(t) : slot.length;
    final time = DutyRow.timeWidth(context);
    // Less than an hour is a break, not a place for a session.
    final quiet = past || (!live && slot.length < _session);
    final words = whole && !live
        ? 'Free all day'
        : '${Fmt.minutes(left.inMinutes)} free';
    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: time,
          width: DutyRow.plate,
          top: past ? -DutyRow._overlap : 0,
          bottom: past ? -DutyRow._overlap : 0,
          child: CustomPaint(
            painter: SteelPainter(
              axis: Axis.vertical,
              knurled: !past,
              faded: past ? k.bg : null,
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: gapHeight(slot.length, quiet: quiet),
          ),
          child: quiet
              ? const SizedBox(width: double.infinity)
              : Align(
                  heightFactor: 1,
                  alignment: Alignment(0, live ? .7 : 0),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: time + DutyRow.plate + 12,
                      right: 2,
                      top: 6,
                      bottom: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            words,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KType.caption.size(13.5).tint(k.muted),
                          ),
                        ),
                        if (start != null)
                          Icon(Ph.plus, size: 16, color: k.accentInk),
                      ],
                    ),
                  ),
                ),
        ),
        if (live)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => SpringBuilder(
                from: 0,
                to: slot.passedAt(t),
                mass: Mass.kg25,
                builder: (context, v, _) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: v * box.maxHeight - _NowLine.height / 2,
                      child: const _NowLine(),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
    final from = start;
    if (from == null) return body;
    return Pressable(
      onTap: () => onPlan(from),
      scale: .985,
      radius: 14,
      label: 'Plan a session, $words from ${Fmt.time(live ? t : slot.from)}',
      child: body,
    );
  }
}

/// The time it is, across the whole day.
class _NowLine extends StatelessWidget {
  const _NowLine();

  static const height = 22.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox(
      height: height,
      child: Row(
        children: [
          SizedBox(
            width: DutyRow.timeWidth(context) + 2,
            child: const _NowPill(),
          ),
          Expanded(
            child: Container(
              height: 2.5,
              decoration: BoxDecoration(
                color: k.accentInk,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NowPill extends StatelessWidget {
  const _NowPill();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Container(
      height: _NowLine.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: k.accent,
        borderRadius: BorderRadius.circular(Corner.tag),
      ),
      child: Text(
        'Now',
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
        style: KType.micro.size(12).tint(k.onAccent),
      ),
    );
  }
}
