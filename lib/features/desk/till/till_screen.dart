import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'basket.dart';
import 'basket_bar.dart';
import 'basket_sheet.dart';
import 'day_pass.dart';
import 'product_art.dart';
import 'restock.dart';
import 'sale.dart';
import 'shelf.dart';
import 'takings.dart';
import 'toss.dart';
import 'wire_basket.dart';

enum _View {
  sell('Sell'),
  today('Today');

  const _View(this.label);

  final String label;
}

/// The till: take things off the shelf, take the money, print the receipt. The
/// other side shows what came in today.
class TillScreen extends ConsumerWidget {
  const TillScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(canProvider(Permission.takePayments))) return const _Till();
    return KScreen(
      title: 'Till',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      children: const [
        Needs(Permission.takePayments, child: SizedBox.shrink()),
      ],
    );
  }
}

class _Till extends ConsumerStatefulWidget {
  const _Till();

  @override
  ConsumerState<_Till> createState() => _TillState();
}

class _TillState extends ConsumerState<_Till> {
  final _toss = GlobalKey<TossState>();
  final _target = GlobalKey();
  final _scroll = ScrollController();
  final _basket = Basket();

  /// Thrown, but not in the basket yet.
  final Map<String, int> _inAir = {};
  int _hits = 0;
  _View _view = _View.sell;

  @override
  void initState() {
    super.initState();
    _basket.addListener(_changed);
  }

  @override
  void dispose() {
    _basket
      ..removeListener(_changed)
      ..dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  void _take(Product p, BuildContext from) {
    final into = _target.currentContext;
    if (into == null) return;
    setState(() => _inAir[p.id] = (_inAir[p.id] ?? 0) + 1);
    _basket.put(p.id, _basket.of(p.id) + 1);
    _toss.currentState?.toss(
      ProductArt(product: p, height: Shelf.thing),
      from: from,
      into: into,
      endScale: WireBasket.thing / Shelf.thing,
      onLand: () {
        if (!mounted) return;
        setState(() {
          final left = (_inAir[p.id] ?? 1) - 1;
          left <= 0 ? _inAir.remove(p.id) : _inAir[p.id] = left;
          _hits++;
        });
      },
    );
  }

  Future<void> _open() async {
    final pay = await openBasket(context, _basket);
    if (pay && mounted) await checkOut(context, ref, _basket);
  }

  void _show(_View view) {
    if (view == _view) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _view = view);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.products));
    ref.watch(gymProvider.select((g) => g.payments));
    // A new day starts at nothing.
    ref.watch(gymProvider.select((_) => dayOf(now())));
    final stocks = ref.watch(canProvider(Permission.manageStock));
    final gym = ref.read(gymProvider);
    final taken = takenToday(gym).fold(0, (s, p) => s + p.net);
    final selling = _view == _View.sell;

    /// What has landed: the bar shows nothing that is still in the air.
    int landed(String id) => _basket.of(id) - (_inAir[id] ?? 0);
    final things = [
      for (final id in _basket.items.keys)
        if (landed(id) > 0) ?gym.product(id),
    ];
    return Material(
      type: MaterialType.transparency,
      child: Toss(
        key: _toss,
        child: Stack(
          fit: StackFit.expand,
          children: [
            KScreen(
              title: 'Till',
              subtitle: selling
                  ? '${Fmt.money(taken)} taken today'
                  : 'What came in at the desk',
              controller: _scroll,
              leading: const MeButton(),
              actions: [bell(context, ref)],
              hero: Padding(
                padding: KScreen.pagePadding(context).copyWith(top: Gap.lg),
                child: KSegmented<_View>(
                  options: _View.values,
                  value: _view,
                  labelOf: (v) => v.label,
                  onChanged: _show,
                  onFloor: true,
                ),
              ),
              // Keeps the shelves clear of the basket, which floats above them.
              bottom: selling ? const SizedBox(height: BasketBar.room) : null,
              children: selling
                  ? [
                      const DayPassTile(),
                      for (final kind in ProductKind.values)
                        if ([
                              for (final p in gym.products)
                                if (p.kind == kind) p,
                            ]
                            case final products when products.isNotEmpty)
                          Section(
                            title: kind.label,
                            action: stocks && products.any((p) => p.isLow)
                                ? 'Restock'
                                : null,
                            onAction: () => restockShelf(context, [
                              for (final p in products)
                                if (p.isLow) p,
                            ]),
                            child: Shelf(
                              products: products,
                              inBasket: _basket.of,
                              onTake: _take,
                            ),
                          ),
                    ]
                  : [Takings(onSell: () => _show(_View.sell))],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SpringBuilder(
                to: selling ? 0 : 1,
                mass: Mass.kg15,
                builder: (context, v, child) => Transform.translate(
                  offset: Offset(0, 260 * v),
                  child: child,
                ),
                child: IgnorePointer(
                  ignoring: !selling,
                  child: BasketBar(
                    basketKey: _target,
                    things: things,
                    count: things.fold(0, (s, p) => s + landed(p.id)),
                    total: _basket.totalIn(gym, without: _inAir),
                    hits: _hits,
                    buyer: gym.personOrNull(_basket.buyer)?.firstName,
                    onOpen: _open,
                    onPay: () => checkOut(context, ref, _basket),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
