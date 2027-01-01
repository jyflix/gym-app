import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'duty.dart';
import 'every.dart';
import 'flight.dart';
import 'timeline_rows.dart';

/// A session that was just accepted and flies to its place in the day. With
/// [comeBack] the page returns to where it was once the session has landed.
typedef Arrival = ({String id, Takeoff from, bool comeBack});

/// One day as a steel bar: everything planned is a plate on it, free time is
/// bare knurling, and a line moves down with the clock.
class DayTimeline extends ConsumerStatefulWidget {
  const DayTimeline({
    super.key,
    required this.trainerId,
    required this.day,
    required this.onPlan,
    this.arrival,
    this.enterFrom = const Offset(0, 20),
  });

  final String trainerId;
  final DateTime day;

  /// Someone tapped a free stretch.
  final ValueChanged<DateTime> onPlan;
  final Arrival? arrival;

  /// Where the rows come in from.
  final Offset enterFrom;

  @override
  ConsumerState<DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends ConsumerState<DayTimeline>
    with SingleTickerProviderStateMixin {
  /// The jolt that goes through the bar when a plate lands, in pixels.
  late final AnimationController _jolt = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  final _landing = GlobalKey();

  /// Sessions that flew in before the latest one. They stay where they are.
  final _settled = <String>{};

  /// The day has been on screen, so rows that join it from now on are late.
  bool _open = false;

  @override
  void initState() {
    super.initState();
    if (widget.arrival != null) _follow();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open = true);
  }

  @override
  void didUpdateWidget(DayTimeline old) {
    super.didUpdateWidget(old);
    if (widget.arrival == old.arrival) return;
    if (old.arrival case final before?) _settled.add(before.id);
    if (widget.arrival != null) _follow();
  }

  void _follow() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _watchLanding();
  });

  /// Scrolls just far enough to see where the new session lands, and back again
  /// when someone else is waiting for an answer.
  Future<void> _watchLanding() async {
    final arrival = widget.arrival;
    final spot = _landing.currentContext;
    final box = spot?.findRenderObject();
    final page = spot == null ? null : Scrollable.maybeOf(spot)?.position;
    if (arrival == null || box == null || page == null) return;
    final view = RenderAbstractViewport.of(box);
    // Clear of the tab bar below and the top bar above.
    final low = view.getOffsetToReveal(box, 1).offset + 190;
    final high = view.getOffsetToReveal(box, 0).offset - 150;
    final before = page.pixels;
    final to = (before < low ? low : math.min(before, high)).clamp(
      page.minScrollExtent,
      page.maxScrollExtent,
    );
    if (to == before) return;
    final time = Motion.reduced(context)
        ? const Duration(milliseconds: 1)
        : Motion.slow * 1.4;
    await page.animateTo(to, duration: time, curve: Motion.move);
    if (!arrival.comeBack) return;
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    // Not when the finger went somewhere else in the meantime.
    if (!mounted || widget.arrival != arrival || page.pixels != to) return;
    await page.animateTo(before, duration: time, curve: Motion.move);
  }

  @override
  void dispose() {
    _jolt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.trainerId;
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.appointments));
    final work = ref.watch(gymProvider.select((g) => g.staff[id]));
    final gym = ref.read(gymProvider);
    final shift = shiftOn(work, widget.day);
    final duties = dutiesOn(gym, id, widget.day);
    if (duties.isEmpty && shift == null) return _DayOff(day: widget.day);

    final slots = slotsOf(duties, opens: shift?.opens, closes: shift?.closes);
    final open = shift == null
        ? const <DateTime>[]
        : gym.freeTimes(id, widget.day);
    final landsAt = slots.indexWhere(
      (s) => s.duty != null && s.duty!.id == widget.arrival?.id,
    );
    return Every(
      const Duration(seconds: 30),
      builder: (context, t) => _Bar(
        front: landsAt,
        children: [
          for (final (i, slot) in slots.indexed)
            AnimatedBuilder(
              // What is left of a gap keeps its end when something lands in it.
              key: ValueKey(slot.duty?.id ?? slot.to),
              animation: _jolt,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, _push(i, landsAt)),
                child: child,
              ),
              child: switch (slot.duty) {
                null => _Entrance(
                  index: i,
                  from: widget.enterFrom,
                  late: _open,
                  free: true,
                  child: FreeRow(
                    slot: slot,
                    t: t,
                    whole: slots.length == 1,
                    start: open.where((o) => slot.isOnAt(o)).firstOrNull,
                    onPlan: widget.onPlan,
                  ),
                ),
                final duty when i == landsAt => _Opening(
                  key: _landing,
                  child: DutyRow(
                    duty: duty,
                    slot: slot,
                    t: t,
                    from: widget.arrival!.from,
                    onLand: () =>
                        _jolt.springTo(0, mass: Mass.kg5, velocity: 190),
                  ),
                ),
                final duty when _settled.contains(duty.id) => DutyRow(
                  duty: duty,
                  slot: slot,
                  t: t,
                ),
                final duty => _Entrance(
                  index: i,
                  from: widget.enterFrom,
                  late: _open,
                  child: DutyRow(duty: duty, slot: slot, t: t),
                ),
              },
            ),
        ],
      ),
    );
  }

  /// Rows above the landing jump up, rows below jump down. Close ones more.
  double _push(int i, int landsAt) {
    final away = i - landsAt;
    if (landsAt < 0 || away == 0 || away.abs() > 4) return 0;
    return _jolt.value * away.sign / away.abs();
  }
}

/// How a row joins the day, decided once. Together with its day it slides in,
/// row by row. On a day that is already open it only fades in, and a free
/// stretch is simply there, so the bar never has a hole.
class _Entrance extends StatefulWidget {
  const _Entrance({
    required this.index,
    required this.from,
    required this.late,
    this.free = false,
    required this.child,
  });

  final int index;
  final Offset from;
  final bool late;
  final bool free;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance> {
  late final bool _late = widget.late;
  late final int _index = _late ? 0 : widget.index;
  late final Offset _from = _late ? Offset.zero : widget.from;

  @override
  Widget build(BuildContext context) => _late && widget.free
      ? widget.child
      : Reveal(index: _index, from: _from, scale: 1, child: widget.child);
}

/// A column that paints one row over all others: the one that is in the air.
class _Bar extends Column {
  const _Bar({required this.front, required super.children})
    : super(crossAxisAlignment: CrossAxisAlignment.stretch);

  final int front;

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderBar(front)
    ..direction = direction
    ..crossAxisAlignment = crossAxisAlignment
    ..textDirection = Directionality.maybeOf(context);

  @override
  void updateRenderObject(BuildContext context, _RenderBar renderObject) {
    super.updateRenderObject(context, renderObject);
    if (renderObject.front == front) return;
    renderObject
      ..front = front
      ..markNeedsPaint();
  }
}

class _RenderBar extends RenderFlex {
  _RenderBar(this.front);

  int front;

  @override
  void defaultPaint(PaintingContext context, Offset offset) {
    void paintRow(RenderBox row) => context.paintChild(
      row,
      offset + (row.parentData! as FlexParentData).offset,
    );
    RenderBox? last;
    for (final (i, row) in getChildrenAsList().indexed) {
      i == front ? last = row : paintRow(row);
    }
    if (last != null) paintRow(last);
  }
}

/// Makes room in the day for the row that is flying in.
class _Opening extends StatelessWidget {
  const _Opening({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: 0,
    to: 1,
    mass: Mass.kg15,
    builder: (context, v, child) => Align(
      alignment: Alignment.topCenter,
      heightFactor: v.clamp(0, 2),
      child: child,
    ),
    child: child,
  );
}

/// A weekday without work.
class _DayOff extends StatelessWidget {
  const _DayOff({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      onTap: () => context.push('/trainer/hours'),
      child: Row(
        children: [
          const IconWell(Ph.armchairFill, tone: Tone.accent),
          const H(Gap.md),
          Expanded(
            child: Text(
              'You are off on ${Fmt.weekday(day)}s. Nobody can book you.',
              style: KType.body.tint(k.ink),
            ),
          ),
          const H(Gap.md),
          Text('Change', style: KType.label.tint(k.accentInk)),
        ],
      ),
    );
  }
}
