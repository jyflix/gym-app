import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'dinner_plate.dart';
import 'food_words.dart';
import 'fuel_sheets.dart';

/// Opens the food library for one meal of one day.
String foodRoute(MealSlot slot, DateTime day) => sameDay(day, now())
    ? '/member/food?slot=${slot.name}'
    : '/member/food?slot=${slot.name}'
          '&day=${dayOf(day).toIso8601String().substring(0, 10)}';

/// The day as a dinner plate, and what belongs on it next. Earlier days are
/// plates too: swipe and they roll in from the left.
class FuelHero extends ConsumerStatefulWidget {
  const FuelHero({
    super.key,
    required this.memberId,
    required this.daysBack,
    required this.onDaysBack,
  });

  final String memberId;

  /// 0 is today.
  final int daysBack;
  final ValueChanged<int> onDaysBack;

  /// How far back the plates go.
  static const reach = 60;

  @override
  ConsumerState<FuelHero> createState() => _FuelHeroState();
}

class _FuelHeroState extends ConsumerState<FuelHero> {
  late final _pages = PageController(initialPage: widget.daysBack);

  /// Only the first plate fills up in front of you. The others arrive full.
  bool _opening = true;

  /// The plate that is on its way, when someone tapped an arrow.
  int? _next;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _step(int by) async {
    final page = ((_next ?? widget.daysBack) + by).clamp(0, FuelHero.reach);
    if (Motion.reduced(context)) return _pages.jumpToPage(page);
    _next = page;
    await _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 680),
      curve: const Cubic(.3, 1, .4, 1),
    );
    if (_next == page) _next = null;
  }

  @override
  Widget build(BuildContext context) {
    final today = dayOf(now());
    final width = MediaQuery.sizeOf(context).width;
    final plate = math.min(252.0, width - 136);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const V(10),
        _DaySwitch(daysBack: widget.daysBack, onStep: _step),
        const V(14),
        SizedBox(
          height: plate,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Cutlery.fork(height: plate * .78),
                    SizedBox(width: plate + plate * .1),
                    Cutlery.knife(height: plate * .78),
                  ],
                ),
              ),
              PageView.builder(
                controller: _pages,
                reverse: true,
                itemCount: FuelHero.reach + 1,
                onPageChanged: (i) {
                  _opening = false;
                  Haptics.fire(Haptic.medium);
                  widget.onDaysBack(i);
                },
                itemBuilder: (context, i) => _DayPlate(
                  memberId: widget.memberId,
                  day: DateTime(today.year, today.month, today.day - i),
                  page: i,
                  pages: _pages,
                  size: plate,
                  fills: _opening && i == 0,
                  current: i == widget.daysBack,
                ),
              ),
            ],
          ),
        ),
        const V(20),
        Padding(
          padding: KScreen.pagePadding(context),
          child: _Answer(
            memberId: widget.memberId,
            day: DateTime(today.year, today.month, today.day - widget.daysBack),
          ),
        ),
      ],
    );
  }
}

class _DaySwitch extends StatelessWidget {
  const _DaySwitch({required this.daysBack, required this.onStep});

  final int daysBack;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final today = now();
    final day = DateTime(today.year, today.month, today.day - daysBack);
    Widget step(IconData icon, String label, int by, {required bool on}) =>
        KIconButton(
          icon,
          label: label,
          iconSize: 17,
          size: 44,
          color: k.onFloor,
          background: on ? k.floorRaised : Colors.transparent,
          onPressed: on ? () => onStep(by) : null,
        );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        step(Ph.caretLeft, 'Day before', 1, on: daysBack < FuelHero.reach),
        SizedBox(
          width: 148,
          child: AnimatedSwitcher(
            duration: Motion.base,
            reverseDuration: const Duration(milliseconds: 90),
            child: Text(
              Fmt.day(day),
              key: ValueKey(daysBack),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KType.heading.size(17).tint(k.onFloor),
            ),
          ),
        ),
        AnimatedOpacity(
          opacity: daysBack > 0 ? 1 : .5,
          duration: Motion.base,
          child: step(Ph.caretRight, 'Day after', -1, on: daysBack > 0),
        ),
      ],
    );
  }
}

/// One day's plate. It rolls as far as it travels.
class _DayPlate extends ConsumerStatefulWidget {
  const _DayPlate({
    required this.memberId,
    required this.day,
    required this.page,
    required this.pages,
    required this.size,
    required this.fills,
    required this.current,
  });

  final String memberId;
  final DateTime day;
  final int page;
  final PageController pages;
  final double size;
  final bool fills;

  /// The plate in the middle. It is the one that food screens carry on.
  final bool current;

  @override
  ConsumerState<_DayPlate> createState() => _DayPlateState();
}

class _DayPlateState extends ConsumerState<_DayPlate> {
  /// The number this plate showed last. Kept here because the plate loses its
  /// middle while it flies to the food screen and back.
  int? _told;

  static String _amount(double left, String name) => left >= .5
      ? '${left.round()} g $name'
      : left > -2
      ? '${name[0].toUpperCase()}${name.substring(1)} full'
      : '${-left.round()} g $name over';

  @override
  Widget build(BuildContext context) {
    final _DayPlate(:memberId, :day, :page, :pages, :size, :fills) = widget;
    ref.watch(gymProvider.select((g) => g.meals));
    final target = watchDiet(ref, memberId).target;
    final eaten = ref.read(gymProvider).eatenOn(memberId, day);
    final today = sameDay(day, now());
    final left = target + eaten * -1;
    final shown = (today ? left.kcal.abs() : eaten.kcal).round();
    final unit = !today
        ? 'kcal eaten'
        : left.kcal >= 0
        ? 'kcal left'
        : 'kcal over';
    final parts = [
      (left.protein, 'protein'),
      (left.carbs, 'carbs'),
      (left.fat, 'fat'),
    ];
    final words = today
        ? [for (final (n, name) in parts) _amount(n, name)]
        : [
            '${eaten.protein.round()} g protein',
            '${eaten.carbs.round()} g carbs',
            '${eaten.fat.round()} g fat',
          ];
    final spoken = [
      for (final (i, word) in words.indexed)
        today && parts[i].$1 >= .5 ? '$word to go' : word,
    ];
    final middle = ExcludeSemantics(
      child: SizedBox(
        width: size * .58,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: _Count(
                shown,
                from: _told,
                rollIn: fills && _told == null,
                onShown: (v) => _told = v,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                unit,
                style: KType.label.tint(Plate.steel.inkOnLight),
              ),
            ),
          ],
        ),
      ),
    );
    return AnimatedBuilder(
      animation: pages,
      builder: (context, child) {
        final at = pages.hasClients && pages.position.haveDimensions
            ? pages.page!
            : pages.initialPage.toDouble();
        final travel = (at - page) * MediaQuery.sizeOf(context).width;
        return Center(
          child: Pressable(
            onTap: () => showTargets(context, memberId: memberId, day: day),
            scale: .97,
            radius: size / 2,
            label: '$shown $unit. ${spoken.join(', ')}.',
            hint: 'Shows the targets',
            child: DinnerPlate(
              shares: rimShares(eaten, target),
              size: size,
              words: words,
              turn: travel / (math.pi * size),
              growIn: fills,
              carried: widget.current,
              delay: const Duration(milliseconds: 260),
              child: child,
            ),
          ),
        );
      },
      child: middle,
    );
  }
}

/// A count that picks up where it left off: it starts at [from] and rolls to
/// [value].
class _Count extends StatefulWidget {
  const _Count(
    this.value, {
    required this.from,
    required this.rollIn,
    required this.onShown,
  });

  final int value;
  final int? from;
  final bool rollIn;
  final ValueChanged<int> onShown;

  @override
  State<_Count> createState() => _CountState();
}

class _CountState extends State<_Count> {
  late int _shown = widget.from ?? widget.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _catchUp());
  }

  @override
  void didUpdateWidget(_Count old) {
    super.didUpdateWidget(old);
    _shown = widget.value;
    widget.onShown(_shown);
  }

  void _catchUp() {
    if (!mounted) return;
    if (_shown != widget.value) setState(() => _shown = widget.value);
    widget.onShown(_shown);
  }

  @override
  Widget build(BuildContext context) => RollingNumber(
    _shown,
    format: Fmt.number,
    mass: Mass.kg25,
    rollIn: widget.rollIn,
    style: KType.hero.size(52).tint(Plate.white.onFill),
  );
}

/// What the hero says under the plate, and what its button does.
typedef _Say = ({
  String title,
  String detail,
  String action,
  MealSlot slot,

  /// The button is what most people came for.
  bool main,
});

/// What to eat next, or how the day went.
class _Answer extends ConsumerWidget {
  const _Answer({required this.memberId, required this.day});

  final String memberId;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.meals));
    final diet = watchDiet(ref, memberId);
    final gym = ref.read(gymProvider);
    final eaten = gym.eatenOn(memberId, day);
    final say = sameDay(day, now())
        ? _today(gym, diet, eaten)
        : _before(diet.target, eaten);
    return SmoothSize(
      duration: Motion.base,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: Motion.base,
            reverseDuration: const Duration(milliseconds: 90),
            layoutBuilder: (child, old) =>
                Stack(alignment: Alignment.topLeft, children: [...old, ?child]),
            child: Column(
              key: ValueKey('$day${say.title}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(say.title, style: KType.title.size(25).tint(k.onFloor)),
                const V(4),
                Text(say.detail, style: KType.body.tint(k.onFloorMuted)),
              ],
            ),
          ),
          const V(Gap.lg),
          KButton(
            say.action,
            kind: say.main ? KButtonKind.floor : KButtonKind.floorQuiet,
            expand: true,
            onPressed: () => context.push(foodRoute(say.slot, day)),
          ),
        ],
      ),
    );
  }

  _Say _today(GymState gym, DietPlan diet, Macros eaten) {
    final t = now();
    final idea = gym.gapIdea(memberId, eaten, diet.target);
    final over = eaten.kcal - diet.target.kcal;
    if (gym.nextMeal(memberId, t) case final slot?) {
      final plan = diet.meals.where((m) => m.slot == slot).firstOrNull;
      return (
        title: slot.isNext,
        detail: over >= 0
            ? 'You reached your target already, so keep it light.'
            : plan != null
            ? '${plan.title}. ${plan.detail}'
            : idea ?? 'Keep it light, today is nearly full.',
        action: slot.addText,
        slot: slot,
        main: true,
      );
    }
    final (title, detail) = switch (over / diet.target.kcal) {
      > .08 => (
        'A little over today',
        'One day changes nothing. It evens out over the week.',
      ),
      > -.1 => (
        'Today\'s plate is full',
        'You hit your target. Water and sleep do the rest.',
      ),
      _ => (
        'Room for a little more',
        idea ?? 'A snack would round off the day.',
      ),
    };
    return (
      title: title,
      detail: detail,
      action: 'Add something else',
      slot: gym.mealsOn(memberId, t).lastOrNull?.slot ?? slotAt(t),
      main: false,
    );
  }

  _Say _before(Macros target, Macros eaten) {
    if (eaten.kcal == 0) {
      return (
        title: 'Nothing logged',
        detail: 'Still remember what you had? It counts for your average.',
        action: 'Add what you ate',
        slot: MealSlot.breakfast,
        main: false,
      );
    }
    final off = (eaten.kcal - target.kcal).round();
    return (
      title: off.abs() / target.kcal <= .08
          ? 'Right on target'
          : '${Fmt.number(off.abs())} kcal '
                '${off < 0 ? 'under' : 'over'} target',
      detail: '${eaten.protein.round()} of ${target.protein.round()} g protein',
      action: 'Add what you forgot',
      slot: MealSlot.snack,
      main: false,
    );
  }
}
