import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'product_art.dart';

/// One kind of product on steel shelves, with price tags along the edge. Tap
/// something to take it.
class Shelf extends StatelessWidget {
  const Shelf({
    super.key,
    required this.products,
    required this.inBasket,
    required this.onTake,
  });

  final List<Product> products;
  final int Function(String productId) inBasket;

  /// Called with the picture that was tapped, to let it fly from there.
  final void Function(Product product, BuildContext from) onTake;

  /// Height of a product on the shelf.
  static const thing = 78.0;
  static const _narrowest = 102.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final text = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        final across = math.max(
          2,
          (box.maxWidth / (_narrowest * (.55 + .45 * text))).floor(),
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(Corner.card),
          child: ColoredBox(
            color: k.surface,
            child: Column(
              children: [
                for (var i = 0; i < products.length; i += across)
                  _Board(
                    products: products.skip(i).take(across).toList(),
                    across: across,
                    inBasket: inBasket,
                    onTake: onTake,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A single shelf board and what stands on it.
class _Board extends StatelessWidget {
  const _Board({
    required this.products,
    required this.across,
    required this.inBasket,
    required this.onTake,
  });

  final List<Product> products;
  final int across;
  final int Function(String productId) inBasket;
  final void Function(Product product, BuildContext from) onTake;

  static const _room = 100.0;
  static const _edge = 27.0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned(
        left: 0,
        right: 0,
        top: _room,
        height: _edge,
        child: CustomPaint(painter: _EdgePainter()),
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in products)
            Expanded(
              child: _Spot(
                key: ValueKey(p.id),
                product: p,
                taken: inBasket(p.id),
                onTake: (from) => onTake(p, from),
              ),
            ),
          for (var i = products.length; i < across; i++)
            const Expanded(child: SizedBox.shrink()),
        ],
      ),
    ],
  );
}

/// The place of one product: what stands there, its price and how many are left.
class _Spot extends StatefulWidget {
  const _Spot({
    super.key,
    required this.product,
    required this.taken,
    required this.onTake,
  });

  final Product product;

  /// How many are in the basket.
  final int taken;
  final ValueChanged<BuildContext> onTake;

  @override
  State<_Spot> createState() => _SpotState();
}

class _SpotState extends State<_Spot> {
  final _picture = GlobalKey();
  int _refused = 0;

  int get _left => math.max(0, widget.product.stock - widget.taken);

  void _tap() {
    if (_left == 0) return setState(() => _refused++);
    widget.onTake(_picture.currentContext ?? context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = widget.product;
    final left = _left;
    final (words, tone) = switch (left) {
      0 when widget.taken > 0 => ('All in the basket', k.muted),
      0 => ('Sold out', k.bad),
      _ when left <= p.lowAt => ('Only $left left', k.warn),
      _ => ('$left left', k.muted),
    };
    return Pressable(
      onTap: _tap,
      haptic: left == 0 ? Haptic.none : Haptic.light,
      scale: .95,
      label: [
        p.name,
        Fmt.money(p.price),
        words,
        if (widget.taken > 0) '${widget.taken} in the basket',
      ].join(', '),
      hint: left == 0 ? null : 'Puts it in the basket',
      child: Column(
        children: [
          SizedBox(
            height: _Board._room,
            child: Stack(
              alignment: Alignment.bottomCenter,
              clipBehavior: Clip.none,
              children: [
                // The next one waits behind it.
                if (left > 1)
                  Transform.translate(
                    offset: const Offset(11, -7),
                    child: Opacity(
                      opacity: .34,
                      child: ProductArt(product: p, height: 72),
                    ),
                  ),
                KeyedSubtree(
                  key: _picture,
                  child: left == 0
                      ? const SizedBox(width: 66, height: Shelf.thing)
                      : SpringBuilder(
                          key: ValueKey(widget.taken),
                          from: widget.taken == 0 ? null : 0,
                          to: 1,
                          mass: Mass.kg5,
                          delay: const Duration(milliseconds: 90),
                          builder: (context, v, child) => Transform.translate(
                            offset: Offset(11 * (1 - v), -7 * (1 - v)),
                            child: Transform.scale(
                              scale: .9 + .1 * v,
                              alignment: Alignment.bottomCenter,
                              child: child,
                            ),
                          ),
                          child: ProductArt(product: p, height: Shelf.thing),
                        ),
                ),
                if (widget.taken > 0)
                  Positioned(
                    bottom: 46,
                    right: 10,
                    child: CountBadge(
                      widget.taken,
                      color: k.accent,
                      onColor: k.onAccent,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: _Board._edge,
            child: Center(
              child: Shake(
                times: _refused,
                child: _Tag(p.price, faded: left == 0),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 14),
            child: Column(
              children: [
                Text(
                  _wrapped(p.name),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KType.caption.size(13.5).weight(600).tint(k.ink),
                ),
                const V(2),
                Text(
                  words,
                  textAlign: TextAlign.center,
                  style: KType.micro.size(12).tint(tone),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps amounts such as "1 kg" on one line.
String _wrapped(String name) =>
    name.replaceAllMapped(RegExp(r'(\d) (?=[a-z])'), (m) => '${m[1]}\u00A0');

/// A paper price tag in the edge of the shelf.
class _Tag extends StatelessWidget {
  const _Tag(this.price, {required this.faded});

  final int price;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final paper = Plate.white.fill;
    final ink = Plate.white.onFill;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 2, 9, 2),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .28),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        Fmt.money(price),
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
        style: KType.label
            .flex(weight: 740, width: 108)
            .copyWith(height: 1.2)
            .tint(faded ? ink.withValues(alpha: .4) : ink),
      ),
    );
  }
}

/// The front edge of a shelf: a lip that catches the light and a groove for the
/// tags.
class _EdgePainter extends CustomPainter {
  const _EdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final steel = Plate.steel.fill;
    final edge = Offset.zero & size;
    canvas.drawRect(
      edge,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel, Colors.white, .5)!,
            Color.lerp(steel, Colors.white, .12)!,
            Color.lerp(steel, Colors.black, .16)!,
          ],
          stops: const [0, .3, 1],
        ).createShader(edge),
    );
    canvas
      ..drawLine(
        Offset.zero,
        Offset(size.width, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: .75)
          ..strokeWidth = 2,
      )
      ..drawLine(
        Offset(0, size.height),
        Offset(size.width, size.height),
        Paint()
          ..color = Colors.black.withValues(alpha: .28)
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_EdgePainter old) => false;
}
