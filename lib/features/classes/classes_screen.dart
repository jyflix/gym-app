import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/minute_clock.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'class_kind.dart';
import 'day_rail.dart';
import 'free_class.dart';
import 'timetable_day.dart';

/// The timetable, for members and for new users: what you can join, and when.
///
/// Two weeks stand on a rail. Tap a day and the plate rolls there, or swipe the
/// list and the plate follows your finger.
class ClassesScreen extends ConsumerStatefulWidget {
  const ClassesScreen({super.key});

  @override
  ConsumerState<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends ConsumerState<ClassesScreen>
    with TickerProviderStateMixin, MinuteClock {
  static const _length = 14;
  static const _barHeight = 58.0;
  static const _chipsHeight = 66.0;

  final _pages = PageController();
  final _lists = List.generate(_length, (_) => ScrollController());

  /// Where the plate is, in days from today.
  late final AnimationController _plate = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// How far the list is scrolled. Between two lists while they change.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  ValueNotifier<int>? _ping;
  Drag? _drag;
  int _day = 0;
  bool _rolling = false;
  ClassFilter _filter = ClassFilter.all;

  @override
  void initState() {
    super.initState();
    _pages.addListener(_onPage);
    for (final l in _lists) {
      l.addListener(_measure);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ping = TabPing.maybeOf(context);
    if (ping == _ping) return;
    _ping?.removeListener(_backToNow);
    _ping = ping?..addListener(_backToNow);
  }

  @override
  void dispose() {
    _ping?.removeListener(_backToNow);
    _pages.dispose();
    for (final l in _lists) {
      l.dispose();
    }
    _plate.dispose();
    _offset.dispose();
    super.dispose();
  }

  DateTime _dateOf(int i) => DateTime(time.year, time.month, time.day + i);

  /// The plate follows a finger that swipes the list.
  void _onPage() {
    _measure();
    if (_rolling) return;
    _plate.value = _pages.page ?? _plate.value;
  }

  void _measure() {
    double at(int i) {
      final l = _lists[i.clamp(0, _length - 1)];
      return l.hasClients ? l.offset : 0;
    }

    final page = _pages.hasClients ? _pages.page ?? 0 : 0.0;
    final a = page.floor();
    final offset = at(a) + (at(a + 1) - at(a)) * (page - a);
    if (_rolling && !Motion.reduced(context)) {
      _offset.springTo(offset, mass: Mass.kg5);
    } else {
      _offset.value = offset;
    }
  }

  /// Rolls the plate to a day that was tapped. The list follows at once.
  void _show(int i) {
    final to = i.clamp(0, _length - 1);
    if (to == _day) return _scrollUp();
    _rolling = true;
    _pages.jumpToPage(to);
    _rolling = false;
    if (Motion.reduced(context)) {
      _plate.value = to.toDouble();
    } else {
      _plate.springTo(to.toDouble(), mass: Mass.kg15);
    }
  }

  void _scrollUp() {
    final list = _lists[_day];
    if (!list.hasClients || list.offset <= 0) return;
    list.animateTo(0, duration: Motion.slow, curve: Motion.move);
  }

  void _backToNow() {
    if (!TickerMode.valuesOf(context).enabled) return;
    _show(0);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.sessions));
    final gym = ref.read(gymProvider);

    final media = MediaQuery.of(context);
    final gutter = KScreen.pagePadding(context);
    final text = media.textScaler;
    final titleHeight =
        text.scale(KType.display.fontSize!) * 1.08 +
        text.scale(KType.body.fontSize!) * 1.45 +
        24;
    final railHeight = DayRail.heightOf(context);
    final headHeight =
        media.padding.top + _barHeight + titleHeight + railHeight;
    final title = Fmt.day(_dateOf(_day));
    final choices = _choices(gym, me);
    final filter = choices.contains(_filter) ? _filter : ClassFilter.all;

    final header = RepaintBoundary(
      child: RubberFloor(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: media.padding.top + _barHeight),
            SizedBox(
              height: titleHeight,
              child: Padding(
                padding: gutter.copyWith(top: 4),
                child: _Fade(
                  offset: _offset,
                  over: titleHeight * .8,
                  child: _Title(title, _subtitle(gym, me, filter)),
                ),
              ),
            ),
            DayRail(
              days: [for (var i = 0; i < _length; i++) _dateOf(i)],
              selected: _day,
              at: _plate,
              onTap: _show,
              marks: {
                for (final s in gym.bookingsOf(me.id))
                  daysBetween(time, s.start),
              },
              closed: {
                for (var i = 0; i < _length; i++)
                  if (gym.sessionsOn(_dateOf(i)).isEmpty) i,
              },
            ),
          ],
        ),
      ),
    );

    final page = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: k.bg,
        body: Stack(
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _pages,
                itemCount: _length,
                onPageChanged: (i) {
                  if (!_rolling) Haptics.fire(Haptic.select);
                  setState(() => _day = i);
                },
                itemBuilder: (context, i) => TimetableDay(
                  key: ValueKey(_dateOf(i)),
                  day: _dateOf(i),
                  filter: filter,
                  controller: _lists[i],
                  padding: EdgeInsets.only(top: headHeight + _chipsHeight),
                  onShowDay: (d) => _show(daysBetween(time, d)),
                  onShowAll: () => setState(() => _filter = ClassFilter.all),
                ),
              ),
            ),
            _Sticky(
              offset: _offset,
              // The choices scroll away under the rail.
              topOf: (o) => headHeight - o,
              height: _chipsHeight,
              child: _grip(
                ChipBar<ClassFilter>(
                  options: choices,
                  value: filter,
                  onChanged: (f) => setState(() => _filter = f),
                  labelOf: (f) => f.label,
                  padding: gutter.copyWith(top: 11),
                ),
              ),
            ),
            _Sticky(
              offset: _offset,
              // The title folds into the bar, then the floor stays put.
              topOf: (o) => -o.clamp(0, titleHeight).toDouble(),
              height: headHeight,
              child: _grip(header),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: _Bar(
                height: _barHeight,
                title: title,
                offset: _offset,
                foldAt: titleHeight - 14,
                actions: [
                  bell(context, ref),
                  if (me.role == Role.member)
                    BarAction(
                      Ph.ticket,
                      'Your bookings',
                      () => context.push('/member/bookings'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    // Behind another tab it stays out of page transitions.
    return HeroMode(enabled: TickerMode.valuesOf(context).enabled, child: page);
  }

  /// Lets the header pull the list along, as if it was part of it.
  Widget _grip(Widget child) => GestureDetector(
    onVerticalDragStart: (d) {
      final list = _lists[_day];
      if (list.hasClients) {
        _drag = list.position.drag(d, () => _drag = null);
      }
    },
    onVerticalDragUpdate: (d) => _drag?.update(d),
    onVerticalDragEnd: (d) => _drag?.end(d),
    onVerticalDragCancel: () => _drag?.cancel(),
    child: child,
  );

  String _subtitle(GymState gym, Person me, ClassFilter filter) {
    if (me.role == Role.guest) {
      if (freeClassLeft(gym, me.id)) return 'Your first class is free.';
      final mine = gym.bookingsOf(me.id).firstOrNull;
      return mine == null
          ? 'Liked it? A plan gets you all of them.'
          : mine.booked.contains(me.id)
          ? 'Your free class is booked.'
          : 'You are in line for your free class.';
    }
    final left = [
      for (final s in gym.sessionsOn(_dateOf(_day)))
        if (s.isOpenAt(time) && filter.keeps(gym, s, me.id)) s,
    ].length;
    if (filter == ClassFilter.mine) {
      return left == 0 ? 'Nothing booked' : '$left booked';
    }
    final classes = Fmt.count(
      left,
      '${filter.adjective}class',
      '${filter.adjective}classes',
    );
    return switch (left) {
      0 when filter != ClassFilter.all => 'No ${filter.adjective}classes',
      0 when _day == 0 => 'See you tomorrow.',
      0 => 'Nothing planned',
      _ when _day == 0 => '$classes still to come',
      _ => classes,
    };
  }

  /// A new user has one class at most, so there is nothing of theirs to filter
  /// before it is booked.
  List<ClassFilter> _choices(GymState gym, Person me) => [
    for (final f in ClassFilter.values)
      if (f != ClassFilter.mine ||
          me.role != Role.guest ||
          gym.bookingsOf(me.id).isNotEmpty)
        f,
  ];
}

class _Title extends StatelessWidget {
  const _Title(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: FlexText(title, style: KType.display.tint(k.onFloor)),
          ),
        ),
        const V(4),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KType.body.tint(k.onFloorMuted),
        ),
      ],
    );
  }
}

/// Places its child from the top, depending on how far the list is scrolled.
class _Sticky extends StatelessWidget {
  const _Sticky({
    required this.offset,
    required this.topOf,
    required this.height,
    required this.child,
  });

  final Animation<double> offset;
  final double Function(double offset) topOf;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: 0,
    height: height,
    child: AnimatedBuilder(
      animation: offset,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, topOf(offset.value)),
        child: child,
      ),
      child: child,
    ),
  );
}

class _Fade extends StatelessWidget {
  const _Fade({required this.offset, required this.over, required this.child});

  final Animation<double> offset;
  final double over;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: offset,
    builder: (context, child) =>
        Opacity(opacity: (1 - offset.value / over).clamp(0, 1), child: child),
    child: child,
  );
}

/// You on the left, what is new on the right. The title moves in here when the
/// list is scrolled.
class _Bar extends StatelessWidget {
  const _Bar({
    required this.height,
    required this.title,
    required this.offset,
    required this.foldAt,
    required this.actions,
  });

  final double height;
  final String title;
  final Animation<double> offset;
  final double foldAt;
  final List<BarAction> actions;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding:
          EdgeInsets.only(top: MediaQuery.paddingOf(context).top) +
          KScreen.pagePadding(context),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            const MeButton(),
            const H(Gap.md),
            Expanded(
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: offset,
                  builder: (context, _) {
                    final t = ((offset.value - foldAt) / 26).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, 10 * (1 - t)),
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.heading
                              .wide(62 + 48 * t)
                              .tint(k.onFloor),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            for (final a in actions) ...[
              const H(Gap.sm),
              KIconButton(
                a.icon,
                label: a.label,
                badge: a.badge,
                color: k.onFloor,
                background: k.floorRaised,
                onPressed: a.onTap,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
