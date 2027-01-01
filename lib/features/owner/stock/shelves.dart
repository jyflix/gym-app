import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/weight_stack.dart';
import '../control/parts.dart';

/// Three questions about the shop. Each sorts the shelves, and has its own fact
/// on the label of a product.
enum StockOrder {
  low('Low first'),
  sold('Best sellers'),
  price('Price list');

  const StockOrder(this.label);

  final String label;

  String factOf(Product p) => switch (this) {
    low => p.stock == 0 ? 'Sold out' : '${Fmt.number(p.stock)} left',
    sold => '${Fmt.number(p.sold)} sold',
    price => Fmt.money(p.price),
  };

  List<Product> sort(List<Product> products) => [...products]
    ..sort(
      (a, b) => switch (this) {
        low => _left(a).compareTo(_left(b)),
        sold => b.sold.compareTo(a.sold),
        price => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      },
    );

  /// What is left, measured in warning levels.
  static double _left(Product p) => p.stock / math.max(1, p.lowAt);
}

/// Every product on steel shelves, as the stack that is left of it. Sorted
/// another way, the stacks slide to their new places.
class StockShelves extends StatelessWidget {
  const StockShelves({
    super.key,
    required this.products,
    required this.order,
    required this.onTap,
  });

  final List<Product> products;
  final StockOrder order;
  final ValueChanged<Product> onTap;

  static const _stack = Size(60, 94);
  static const _shelf = 6.0;
  static const _above = 20.0;
  static const _below = 9.0;

  @override
  Widget build(BuildContext context) {
    final text = MediaQuery.textScalerOf(context);
    final tall =
        _above +
        _stack.height +
        _shelf +
        _below +
        text.scale(15) * 1.25 +
        text.scale(13) * 1.3 * 2 +
        4;
    final sorted = order.sort(products);
    final place = {for (final (i, p) in sorted.indexed) p.id: i};
    return LayoutBuilder(
      builder: (context, box) {
        final wide = math.max(92, text.scale(92));
        final columns = (box.maxWidth / wide).floor().clamp(2, 6);
        final cell = Size(box.maxWidth / columns, tall);
        final rows = (products.length / columns).ceil();
        return SizedBox(
          height: rows * tall,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var row = 0; row < rows; row++)
                Positioned(
                  key: ValueKey('shelf $row'),
                  left: 0,
                  right: 0,
                  top: row * tall + _above + _stack.height,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_shelf / 2),
                    child: const SteelRail(height: _shelf),
                  ),
                ),
              // In the order of the store, so none of them loses its state when
              // they are sorted another way.
              for (final p in products)
                _Spot(
                  key: ValueKey(p.id),
                  size: cell,
                  at: Offset(
                    (place[p.id] ?? 0) % columns * cell.width,
                    (place[p.id] ?? 0) ~/ columns * tall,
                  ),
                  child: _OnShelf(
                    product: p,
                    order: order,
                    rank: place[p.id] ?? 0,
                    onTap: () => onTap(p),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Slides its child to [at] whenever that changes.
class _Spot extends StatelessWidget {
  const _Spot({
    super.key,
    required this.size,
    required this.at,
    required this.child,
  });

  final Size size;
  final Offset at;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    width: size.width,
    height: size.height,
    child: SpringBuilder(
      to: at.dx,
      mass: Mass.kg15,
      builder: (context, x, child) => SpringBuilder(
        to: at.dy,
        mass: Mass.kg15,
        builder: (context, y, child) =>
            Transform.translate(offset: Offset(x, y), child: child),
        child: child,
      ),
      child: child,
    ),
  );
}

class _OnShelf extends StatelessWidget {
  const _OnShelf({
    required this.product,
    required this.order,
    required this.rank,
    required this.onTap,
  });

  final Product product;
  final StockOrder order;
  final int rank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = product;
    final alarm = p.isLow && order == StockOrder.low;
    return Semantics(
      sortKey: OrdinalSortKey(rank.toDouble()),
      child: Pressable(
        onTap: onTap,
        scale: .95,
        label:
            '${p.name}, ${StockOrder.low.factOf(p)}'
            '${p.isLow ? ', running low' : ''}, '
            '${StockOrder.price.factOf(p)}, ${StockOrder.sold.factOf(p)}',
        child: Column(
          children: [
            const V(StockShelves._above),
            WeightStack(
              stock: p.stock,
              lowAt: p.lowAt,
              size: StockShelves._stack,
            ),
            const V(StockShelves._shelf + StockShelves._below),
            Text(
              order.factOf(p),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KType.label.size(15).tint(alarm ? k.warn : k.ink),
            ),
            const V(2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Text(
                _tidy(p.name),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: KType.caption.copyWith(height: 1.3).tint(k.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Keeps an amount and its unit on one line: "1 kg".
  static String _tidy(String name) =>
      name.replaceAllMapped(RegExp(r'(\d) (?=\w)'), (m) => '${m[1]}\u00A0');
}
