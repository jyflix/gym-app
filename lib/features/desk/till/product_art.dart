import 'package:material_ui/material_ui.dart';

import '../../../data/data.dart';
import 'product_shapes.dart';

/// A drawn product from the shop, standing on the lower edge of its box. New
/// products get the picture of their kind.
class ProductArt extends StatelessWidget {
  const ProductArt({super.key, required this.product, this.height = 76});

  final Product product;
  final double height;

  /// Width of the picture for a height of 1.
  static const aspect = 64 / 76;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(height * aspect, height),
    painter: _ProductPainter(product.id, product.kind),
  );
}

class _ProductPainter extends CustomPainter {
  const _ProductPainter(this.id, this.kind);

  final String id;
  final ProductKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.height / 76);
    final draw =
        productShapes[id] ??
        switch (kind) {
          ProductKind.drinks => drawAnyDrink,
          ProductKind.snacks => drawAnySnack,
          ProductKind.supplements => drawAnyTub,
          ProductKind.gear => drawAnyBox,
          ProductKind.wear => drawAnyShirt,
        };
    draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ProductPainter old) => old.id != id || old.kind != kind;
}
