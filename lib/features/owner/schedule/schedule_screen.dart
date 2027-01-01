import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'class_sheet.dart';
import 'day_lanes.dart';
import 'schedule_moves.dart';
import 'schedule_words.dart';
import 'slot_sheet.dart';
import 'week_plan.dart';
import 'week_wall.dart';

/// The weekly timetable: where it is full, where it is thin, and the tools to
/// change it.
class OwnerScheduleScreen extends ConsumerStatefulWidget {
  const OwnerScheduleScreen({super.key});

  @override
  ConsumerState<OwnerScheduleScreen> createState() =>
      _OwnerScheduleScreenState();
}

class _OwnerScheduleScreenState extends ConsumerState<OwnerScheduleScreen> {
  late int _day = now().weekday;
  late final _pages = PageController(initialPage: _day - 1);
  late final _page = ValueNotifier<double>(_day - 1);
  final _scroll = ScrollController();
  final _lanes = GlobalKey();

  /// Ids that replaced another one. Their block stays the same.
  final _keys = <String, String>{};

  String _keyOf(String id) => _keys[id] ?? id;

  @override
  void initState() {
    super.initState();
    _pages.addListener(() {
      if (_pages.hasClients) _page.value = _pages.page ?? _page.value;
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _page.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Opens a day. With the weight of a moving class the lanes travel exactly as
  /// fast as the block does, so it seems held while the week slides under it.
  void _goTo(int weekday, {Mass mass = Mass.kg15}) {
    setState(() => _day = weekday);
    if (!_pages.hasClients) return;
    if (Motion.reduced(context)) {
      _pages.jumpToPage(weekday - 1);
    } else {
      _pages.animateToPage(
        weekday - 1,
        duration: Duration(milliseconds: (mass.settle * 1000).round()),
        curve: _Weight(mass),
      );
    }
  }

  /// Brings a time of the day to the middle of the screen.
  void _showTime(int minute) {
    final box = _lanes.currentContext?.findRenderObject();
    if (box is! RenderBox || !_scroll.hasClients) return;
    final height = MediaQuery.sizeOf(context).height;
    final y =
        box.localToGlobal(Offset.zero).dy +
        (minute - dayFrom) * DayLanes.minuteOf(context);
    // Already in sight, clear of the bar above and the button below.
    if (y > height * .2 && y < height * .68) return;
    final to = (_scroll.offset + y - height * .42).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if (Motion.reduced(context)) {
      _scroll.jumpTo(to);
    } else {
      _scroll.animateTo(
        to,
        duration: const Duration(milliseconds: 620),
        curve: Motion.move,
      );
    }
  }

  Future<void> _add({int? weekday, int? minute}) async {
    final slot = await planClass(
      context,
      ref.read(gymProvider),
      weekday: weekday ?? _day,
      minute: minute,
    );
    if (slot == null) return;
    await _sheetGone();
    if (!mounted) return;
    final name = ref.read(gymProvider).classType(slot.typeId).name;
    final ok = attempt(
      context,
      () => saveClass(ref, slot),
      done: '$name is on. People can book it now',
      icon: Ph.calendarPlusFill,
    );
    if (ok) _follow(slot);
  }

  void _follow(ClassSlot slot) {
    _goTo(slot.weekday, mass: Mass.kg25);
    _showTime(slot.minute);
  }

  /// Lets a sheet get out of the way first, so the change can be seen.
  Future<void> _sheetGone() =>
      Future<void>.delayed(const Duration(milliseconds: 170));

  Future<void> _open(String id) async {
    final act = await showClass(context, id);
    if (act == null || !mounted) return;
    final g = ref.read(gymProvider);
    final slot = g.slots.where((s) => s.id == id).firstOrNull;
    if (slot == null) return;
    await switch (act) {
      ClassAct.change => _change(g, slot),
      ClassAct.remove => _remove(g, slot),
    };
  }

  Future<void> _change(GymState g, ClassSlot old) async {
    final next = await planClass(context, g, slot: old);
    if (next == null) return;
    await _sheetGone();
    if (!mounted) return;
    final name = g.classType(next.typeId).name;
    final lost = !keepsPeople(old, next) && peopleAhead(g, old.id) > 0;
    final moved = old.weekday != next.weekday || old.minute != next.minute;
    final ok = attempt(
      context,
      () => _save(next),
      done: moved
          ? '$name is now on ${slotTime(next)}'
          : old.typeId != next.typeId
          ? '$name takes the spot'
          : '${g.person(next.trainerId).firstName} teaches it now',
      icon: moved ? Ph.calendarCheckFill : Ph.checkCircleFill,
      // People who were told to book again can't be called back.
      action: lost ? null : 'Undo',
      onAction: lost
          ? null
          : () {
              if (!mounted) return;
              final back = old.withId(_idNow(next.id));
              if (attempt(context, () => _save(back))) _follow(back);
            },
    );
    if (ok) _follow(next);
  }

  void _save(ClassSlot slot) {
    final id = saveClass(ref, slot);
    if (id != slot.id) _keys[id] = _keyOf(slot.id);
  }

  /// The id a class goes by after changes.
  String _idNow(String id) {
    final key = _keyOf(id);
    for (final s in ref.read(gymProvider).slots) {
      if (_keyOf(s.id) == key) return s.id;
    }
    return id;
  }

  Future<void> _remove(GymState g, ClassSlot slot) async {
    final name = g.classType(slot.typeId).name;
    final n = peopleAhead(g, slot.id);
    final yes = await confirmSheet(
      context,
      title: 'Take out $name?',
      body: n == 0
          ? 'It leaves the timetable on ${dayName(slot.weekday)}s at ${Fmt.minuteOfDay(slot.minute)}. Nobody has booked it.'
          : '${n == 1 ? 'One person has' : '$n people have'} booked the next dates. They are cancelled and everyone gets a notice.',
      confirm: 'Take it out',
    );
    if (!yes) return;
    await _sheetGone();
    if (!mounted) return;
    attempt(
      context,
      () {
        final there = ref.read(gymProvider).slots.any((s) => s.id == slot.id);
        if (there) ref.read(gymProvider.notifier).removeSlot(slot.id);
      },
      done: '$name has left the timetable',
      icon: Ph.calendarXFill,
      action: n == 0 ? 'Undo' : null,
      onAction: n == 0
          ? () {
              if (mounted) attempt(context, () => saveClass(ref, slot));
            }
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.slots));
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.classTypes));
    final people = ref.watch(gymProvider.select((g) => g.people));
    final may = ref.watch(canProvider(Permission.manageSchedule));
    final g = ref.read(gymProvider);
    final plan = WeekPlan.of(g);
    final coach = {for (final p in people) p.id: p};
    final advice = weekAdvice(plan, g);
    final about = advice.about;
    return KScreen(
      title: 'Classes',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      controller: _scroll,
      gap: Gap.lg,
      hero: Padding(
        padding: KScreen.pagePadding(context).copyWith(top: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Advice(
              line: advice.line,
              detail: advice.detail,
              onTap: about == null
                  ? null
                  : () {
                      _follow(about.slot);
                      _open(about.id);
                    },
            ),
            const V(20),
            WeekWall(
              plan: plan,
              keyOf: _keyOf,
              page: _page,
              day: _day,
              today: now().weekday,
              onDay: _goTo,
            ),
          ],
        ),
      ),
      bottom: may
          ? KButton('Add a class', icon: Ph.plus, expand: true, onPressed: _add)
          : null,
      children: [
        _DayTitle(plan: plan, day: _day, may: may),
        Bleed(
          child: DayLanes(
            key: _lanes,
            plan: plan,
            keyOf: _keyOf,
            pages: _pages,
            coachOf: (id) => coach[id] ?? g.person(id),
            onClass: (c) => _open(c.id),
            onGap: may ? (d, m) => _add(weekday: d, minute: m) : null,
            onDay: (d) {
              if (d != _day) setState(() => _day = d);
            },
          ),
        ),
      ],
    );
  }
}

/// The way a [Mass] travels, for things that only take curves.
class _Weight extends Curve {
  const _Weight(this.mass);

  final Mass mass;

  @override
  double transformInternal(double t) => mass.at(t * mass.settle);
}

/// The one thing worth knowing about this week.
class _Advice extends StatelessWidget {
  const _Advice({required this.line, required this.detail, this.onTap});

  final String line;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final text = AnimatedSwitcher(
      duration: Motion.slow,
      // One line goes before the next one comes, so they never mix.
      switchInCurve: const Interval(.5, 1),
      switchOutCurve: const Interval(.5, 1),
      layoutBuilder: (child, old) => Stack(
        children: [
          for (final o in old) Positioned(left: 0, right: 0, child: o),
          ?child,
        ],
      ),
      child: Column(
        key: ValueKey('$line$detail'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(line, style: KType.title.size(22).tint(k.onFloor)),
          const V(4),
          Text(detail, style: KType.body.tint(k.onFloorMuted)),
        ],
      ),
    );
    return onTap == null
        ? text
        : Pressable(
            onTap: onTap,
            radius: 12,
            label: '$line. $detail',
            hint: 'Opens this class',
            child: Row(
              children: [
                Expanded(child: text),
                const H(Gap.sm),
                Icon(Ph.caretRight, size: 20, color: k.onFloorMuted),
              ],
            ),
          );
  }
}

/// The open day in words.
class _DayTitle extends StatelessWidget {
  const _DayTitle({required this.plan, required this.day, required this.may});

  final WeekPlan plan;
  final int day;
  final bool may;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final n = plan.on(day).length;
    final fill = plan.fillOn(day);
    final count = n == 0 ? 'No classes' : Fmt.count(n, 'class', 'classes');
    final full = fill == null ? '' : ', usually ${Fmt.percent(fill)} full';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: FlexText(
            dayName(day),
            key: ValueKey(day),
            style: KType.title.tint(k.ink),
          ),
        ),
        const V(2),
        Text(
          '$count$full${may ? '. Tap free time to add one.' : ''}',
          style: KType.caption.size(13.5).tint(k.muted),
        ),
      ],
    );
  }
}
