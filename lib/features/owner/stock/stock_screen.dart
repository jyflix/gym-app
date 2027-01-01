import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/product_sheet.dart';
import '../control/parts.dart';
import 'shelves.dart';

/// The shop, as the owner sees it: what runs out, and what sells.
class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  StockOrder _order = StockOrder.low;

  static String _state(List<Product> products) {
    final low = products.where((p) => p.isLow).length;
    return switch (low) {
      _ when products.isEmpty => 'Nothing on the shelves yet.',
      0 => 'Everything is well stocked.',
      1 => '1 of ${products.length} products is running low.',
      _ => '$low of ${products.length} products are running low.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(gymProvider.select((g) => g.products));
    final may = ref.watch(canProvider(Permission.manageStock));
    return KScreen(
      title: 'Shop stock',
      subtitle: may ? _state(products) : null,
      actions: [
        if (may)
          BarAction(Ph.plus, 'Add a product', () => editProduct(context)),
      ],
      children: [
        OwnerMay(
          Permission.manageStock,
          child: products.isEmpty
              ? EmptyState(
                  title: 'The shelves are empty',
                  body: 'Add the first thing you sell at the front desk.',
                  action: 'Add a product',
                  onAction: () => editProduct(context),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KSegmented<StockOrder>(
                      options: StockOrder.values,
                      value: _order,
                      labelOf: (o) => o.label,
                      onChanged: (o) => setState(() => _order = o),
                    ),
                    const V(Gap.sm),
                    StockShelves(
                      products: products,
                      order: _order,
                      onTap: (p) => restockProduct(context, p),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
