import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/glide.dart';
import 'food_facts.dart';
import 'food_row.dart';
import 'food_sheet.dart';

/// The food library. The more purple on a plate, the more protein in the food.
class NutritionFoodsScreen extends ConsumerStatefulWidget {
  const NutritionFoodsScreen({super.key});

  @override
  ConsumerState<NutritionFoodsScreen> createState() =>
      _NutritionFoodsScreenState();
}

class _NutritionFoodsScreenState extends ConsumerState<NutritionFoodsScreen> {
  final _search = TextEditingController();
  FoodKind _kind = FoodKind.all;
  bool _byProtein = true;

  /// The list has been on screen, so rows that join it from now on are late.
  bool _seen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _seen = true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Food> _found() {
    final q = _search.text.trim().toLowerCase();
    return [
      for (final f in foodLibrary)
        if (_kind.has(f) && f.name.toLowerCase().contains(q)) f,
    ]..sort((a, b) {
      final by = _byProtein ? proteinPer100(b).compareTo(proteinPer100(a)) : 0;
      return by != 0 ? by : a.name.compareTo(b.name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final foods = _found();
    final gutter = KScreen.pagePadding(context);
    return KScreen(
      title: 'Foods',
      subtitle: 'The more purple, the more protein.',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      gap: Gap.md,
      slivers: [
        if (foods.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              title: 'No food by that name',
              body: _kind == FoodKind.all
                  ? 'Try a shorter word, like rice or egg.'
                  : 'Try a shorter word, or look through all kinds.',
              picture: const IconWell(Ph.forkKnifeFill, size: 72),
              action: 'Show everything',
              onAction: () => setState(() {
                _search.clear();
                _kind = FoodKind.all;
              }),
            ),
          )
        else ...[
          SliverPadding(
            padding: gutter.copyWith(top: Gap.lg),
            sliver: SliverToBoxAdapter(
              child: _Order(
                byProtein: _byProtein,
                onFlip: () => setState(() => _byProtein = !_byProtein),
              ),
            ),
          ),
          SliverPadding(
            padding: gutter,
            sliver: SliverList.builder(
              itemCount: foods.length,
              // The glide paints rows away from their place.
              addRepaintBoundaries: false,
              findChildIndexCallback: (key) {
                final i = key is ValueKey<String>
                    ? foods.indexWhere((f) => f.id == key.value)
                    : -1;
                return i < 0 ? null : i;
              },
              itemBuilder: (context, i) => Glide(
                key: ValueKey(foods[i].id),
                late: _seen,
                child: FoodRow(
                  food: foods[i],
                  onTap: () => showFood(context, foods[i]),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: gutter.copyWith(top: Gap.lg),
            sliver: SliverToBoxAdapter(
              child: Text(
                'Typical values for one serving.',
                textAlign: TextAlign.center,
                style: KType.caption.tint(k.muted),
              ),
            ),
          ),
        ],
      ],
      children: [
        KSearchField(
          controller: _search,
          hint: 'Search food',
          onChanged: (_) => setState(() {}),
        ),
        Bleed(
          child: ChipBar<FoodKind>(
            padding: gutter,
            options: FoodKind.values,
            value: _kind,
            labelOf: (kind) => kind.label,
            onChanged: (kind) => setState(() => _kind = kind),
          ),
        ),
      ],
    );
  }
}

/// How the list is sorted, and the other way to do it.
class _Order extends StatelessWidget {
  const _Order({required this.byProtein, required this.onFlip});

  final bool byProtein;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(
        byProtein ? 'Most protein first' : 'From A to Z',
        action: byProtein ? 'A to Z' : 'By protein',
        onAction: onFlip,
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          'Protein in 100 kcal',
          textAlign: TextAlign.end,
          style: KType.caption.tint(context.k.muted),
        ),
      ),
    ],
  );
}
