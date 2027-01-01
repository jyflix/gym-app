import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'dinner_plate.dart';
import 'food_drop.dart';
import 'food_tray.dart';
import 'food_words.dart';
import 'words.dart';

/// Puts food on today's plate, or on an earlier day's. What you tap drops onto
/// the plate at the bottom and is logged right away.
class FoodScreen extends ConsumerStatefulWidget {
  const FoodScreen({super.key, this.slot, this.day});

  /// Defaults to the meal people eat at this hour.
  final MealSlot? slot;

  /// Defaults to today.
  final DateTime? day;

  @override
  ConsumerState<FoodScreen> createState() => _FoodScreenState();
}

class _FoodScreenState extends ConsumerState<FoodScreen> with NewDay {
  final _drop = GlobalKey<FoodDropState>();
  final _plate = GlobalKey();
  final _search = TextEditingController();
  late MealSlot _slot = widget.slot ?? slotAt(now());
  late List<Food> _usual = _usualNow();
  String _query = '';
  bool _all = false;

  /// What the tray shows while food is still in the air.
  List<MealEntry>? _landed;
  int _falling = 0;
  int _hits = 0;

  /// Stays the same when midnight comes, so dinner is not spread over two days.
  late final DateTime _day = widget.day ?? now();
  String get _me => ref.read(sessionProvider).personId ?? '';

  List<Food> _usualNow() => ref.read(gymProvider).usualFoods(_me, _slot);

  List<MealEntry> _logged() => ref.read(gymProvider).mealsOn(_me, _day);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Puts [to] servings of [food] on the plate. [row] is where it comes from.
  void _serve(Food food, double to, BuildContext row) {
    final before = _landed ?? _logged();
    final have = [
      for (final m in _logged())
        if (m.slot == _slot && m.foodId == food.id) m,
    ];
    final was = have.fold(0.0, (s, m) => s + m.qty);
    final at =
        have.firstOrNull?.at ??
        (sameDay(_day, now()) ? now() : _slot.usualTime(_day));
    final store = ref.read(gymProvider.notifier);
    final had = _awards();
    final done = attempt(context, () {
      for (final m in have) {
        store.removeMeal(m.id);
      }
      if (to > 0) store.logMeal(food.id, _slot, qty: to, at: at);
    });
    if (!done) return;
    final target = _plate.currentContext;
    if (to <= was || target == null) {
      setState(() => _landed = _falling == 0 ? null : _logged());
      return;
    }
    final after = _logged();
    final won = _awards().difference(had);
    setState(() {
      _landed = before;
      _falling++;
    });
    _drop.currentState?.drop(
      foodIcon(food),
      from: row,
      to: target,
      onLand: () {
        if (!mounted) return;
        setState(() {
          _falling--;
          _hits++;
          _landed = _falling == 0 ? null : after;
        });
        _applaud(won);
      },
    );
  }

  Set<Award> _awards() =>
      (ref.read(gymProvider).awards[_me] ?? const <Award, DateTime>{}).keys
          .toSet();

  /// Logging food can complete an award, such as a full week of meals.
  void _applaud(Set<Award> won) {
    final plate = _plate.currentContext;
    if (won.isEmpty || plate == null) return;
    ChalkLayer.clapFrom(plate, power: 1.4);
    // The message may outlive this screen, so its button needs its own way.
    final router = GoRouter.of(context);
    KToast.show(
      context,
      won.length == 1
          ? 'New award: ${won.first.label}'
          : '${won.length} new awards',
      icon: Ph.medalFill,
      action: 'See',
      onAction: () => router.push(
        '/member/awards?new=${[for (final a in won) a.name].join(',')}',
      ),
    );
  }

  void _done() => context.canPop() ? context.pop() : context.go('/member/fuel');

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.meals));
    final eating = ref.watch(
      gymProvider.select((g) => g.profileOf(_me).eating),
    );
    final gym = ref.read(gymProvider);
    final today = _logged();
    final shown = _landed ?? today;
    final amounts = <String, double>{};
    for (final m in today) {
      if (m.slot == _slot) {
        amounts.update(m.foodId, (q) => q + m.qty, ifAbsent: () => m.qty);
      }
    }
    final q = _query.trim().toLowerCase();
    bool fits(Food f) =>
        (_all || eating.allows(f)) && f.name.toLowerCase().contains(q);
    final usual = q.isEmpty ? _usual : const <Food>[];
    final rest = [
      for (final f in foodLibrary)
        if (fits(f) && !usual.contains(f)) f,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return Material(
      type: MaterialType.transparency,
      child: FoodDrop(
        key: _drop,
        child: Stack(
          fit: StackFit.expand,
          children: [
            KScreen(
              title: 'Add to ${_slot.word}',
              subtitle: sameDay(_day, now()) ? null : Fmt.day(_day),
              gap: Gap.lg,
              // Keeps the list clear of the tray, which floats above it.
              bottom: const SizedBox(height: FoodTray.room),
              slivers: [
                if (usual.isNotEmpty) ...[
                  _title(context, 'You often have'),
                  _list(context, usual, amounts),
                  _title(context, 'Everything else'),
                ] else
                  const SliverToBoxAdapter(child: V(Gap.lg)),
                if (rest.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyState(
                      title: 'No food by that name',
                      body: eating == Eating.everything || _all
                          ? 'Try a shorter word, like rice or egg.'
                          : 'Try a shorter word, or look through everything.',
                      picture: const IconWell(Ph.forkKnifeFill, size: 72),
                      action: 'Clear search',
                      onAction: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
                  )
                else
                  _list(context, rest, amounts),
              ],
              children: [
                Bleed(
                  child: ChipBar<MealSlot>(
                    padding: KScreen.pagePadding(context),
                    options: MealSlot.values,
                    value: _slot,
                    labelOf: (s) => s.label,
                    onChanged: (s) => setState(() {
                      _slot = s;
                      _usual = _usualNow();
                    }),
                  ),
                ),
                KSearchField(
                  controller: _search,
                  hint: 'Search food',
                  onChanged: (v) => setState(() => _query = v),
                ),
                if (eating != Eating.everything)
                  KGroup(
                    children: [
                      SettingRow(
                        title: eating.onlyText,
                        control: KSwitch(
                          label: eating.onlyText,
                          value: !_all,
                          onChanged: (only) => setState(() => _all = !only),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: keyboard,
              child: FoodTray(
                plateKey: _plate,
                meal: [
                  for (final m in shown)
                    if (m.slot == _slot) m,
                ],
                shares: rimShares(
                  shown.fold(
                    const Macros(),
                    (s, m) => s + foodById(m.foodId).macros * m.qty,
                  ),
                  gym.dietOf(_me).target,
                ),
                hits: _hits,
                onDone: _done,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _title(BuildContext context, String text) => SliverToBoxAdapter(
    child: Padding(
      padding: KScreen.pagePadding(context).copyWith(top: Gap.xl, bottom: 4),
      child: SectionTitle(text),
    ),
  );

  Widget _list(
    BuildContext context,
    List<Food> foods,
    Map<String, double> amounts,
  ) => SliverPadding(
    padding: KScreen.pagePadding(context),
    sliver: DecoratedSliver(
      decoration: BoxDecoration(
        color: context.k.surface,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      sliver: SliverList.builder(
        itemCount: foods.length,
        itemBuilder: (context, i) => FoodRow(
          key: ValueKey(foods[i].id),
          food: foods[i],
          amount: amounts[foods[i].id] ?? 0,
          divided: i > 0,
          onServe: (to, row) => _serve(foods[i], to, row),
        ),
      ),
    ),
  );
}

/// A food in the library. Plus puts a serving on the plate, then half servings;
/// minus takes them back.
class FoodRow extends StatefulWidget {
  const FoodRow({
    super.key,
    required this.food,
    required this.amount,
    required this.divided,
    required this.onServe,
  });

  final Food food;

  /// Servings on the plate.
  final double amount;
  final bool divided;

  /// Called with the new amount, and where the food is on screen.
  final void Function(double amount, BuildContext from) onServe;

  @override
  State<FoodRow> createState() => _FoodRowState();
}

class _FoodRowState extends State<FoodRow> {
  /// The round picture, where falling food starts.
  final _picture = GlobalKey();

  void _more() => widget.onServe(
    widget.amount > 0 ? widget.amount + .5 : 1,
    _picture.currentContext ?? context,
  );

  void _less() => widget.onServe(widget.amount - .5, context);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final food = widget.food;
    final amount = widget.amount;
    final on = amount > 0;
    final sum = food.macros * (on ? amount : 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.divided)
          Padding(
            padding: const EdgeInsets.only(left: 70),
            child: ColoredBox(color: k.line, child: const SizedBox(height: 1)),
          ),
        Pressable(
          onTap: _more,
          scale: .985,
          hint: 'Adds it to the meal',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.lg, 9, 10, 9),
            child: Row(
              children: [
                SpringBuilder(
                  key: _picture,
                  to: on ? 1 : 0,
                  mass: Mass.kg1,
                  builder: (context, v, _) => Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color.lerp(k.accentSoft, k.accent, v.clamp(0, 1)),
                    ),
                    child: Icon(
                      foodIcon(food),
                      size: 20,
                      color: Color.lerp(k.accentInk, k.onAccent, v.clamp(0, 1)),
                    ),
                  ),
                ),
                const H(Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(food.name, style: KType.strong.tint(k.ink)),
                      const V(2),
                      Text(
                        facts([
                          on ? amountText(food, amount) : food.serving,
                          '${Fmt.number(sum.kcal.round())} kcal',
                          // Leaves its room to the minus button.
                          if (!on && sum.protein >= 1)
                            '${sum.protein.round()} g protein',
                        ]),
                        style: KType.caption.tint(on ? k.accentInk : k.muted),
                      ),
                    ],
                  ),
                ),
                const H(Gap.sm),
                // Minus slides out from under plus when there is something to
                // take back.
                SpringBuilder(
                  to: on ? 1 : 0,
                  mass: Mass.kg1,
                  builder: (context, v, minus) => ClipRect(
                    child: Align(
                      alignment: Alignment.centerRight,
                      widthFactor: v.clamp(0, 1),
                      child: Opacity(opacity: v.clamp(0, 1), child: minus),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: KIconButton(
                      Ph.minus,
                      label: 'Less ${food.name}',
                      size: 44,
                      iconSize: 17,
                      onPressed: on ? _less : null,
                    ),
                  ),
                ),
                KIconButton(
                  Ph.plus,
                  label: 'Add ${food.name}',
                  size: 44,
                  iconSize: 17,
                  onPressed: _more,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
