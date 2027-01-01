import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/product_sheet.dart';
import 'product_art.dart';

/// Puts more of what runs [low] on the shelf. With more than one such product it
/// asks which one came in.
Future<void> restockShelf(BuildContext context, List<Product> low) async {
  final product = low.length > 1 ? await _which(context, low) : low.firstOrNull;
  if (product == null || !context.mounted) return;
  await restockProduct(context, product);
}

Future<Product?> _which(BuildContext context, List<Product> low) =>
    showKSheet<Product>(
      context,
      title: 'What came in?',
      builder: (context) => KGroup(
        indent: 74,
        children: [
          for (final p in low)
            KRow(
              title: p.name,
              subtitle: p.stock == 0 ? 'Sold out' : 'Only ${p.stock} left',
              subtitleTone: p.stock == 0 ? Tone.bad : Tone.warn,
              leading: SizedBox(
                width: 46,
                child: Center(child: ProductArt(product: p, height: 46)),
              ),
              onTap: () => Navigator.pop(context, p),
            ),
        ],
      ),
    );
