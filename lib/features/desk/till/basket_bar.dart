import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'wire_basket.dart';

/// The bar at the bottom of the till: the basket, what it adds up to, and the
/// way to get paid.
class BasketBar extends StatelessWidget {
  const BasketBar({
    super.key,
    required this.basketKey,
    required this.things,
    required this.count,
    required this.total,
    required this.hits,
    required this.onOpen,
    required this.onPay,
    this.buyer,
  });

  /// Where thrown things should land.
  final GlobalKey basketKey;

  /// Different products in the basket.
  final List<Product> things;
  final int count;
  final int total;

  /// Goes up each time something lands.
  final int hits;
  final String? buyer;
  final VoidCallback onOpen;
  final VoidCallback onPay;

  /// Height a screen should keep free for it, without the safe area.
  static const room = 66.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final media = MediaQuery.of(context);
    final empty = count == 0;
    return Padding(
      padding:
          KScreen.pagePadding(context)
              .copyWith(bottom: math.max(media.padding.bottom, 12) + 4) -
          const EdgeInsets.symmetric(horizontal: 6),
      child: LayoutBuilder(
        builder: (context, box) {
          final roomy = box.maxWidth / media.textScaler.scale(1) > 300;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomLeft,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: k.isDark ? .5 : .2),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: RubberFloor(
                  color: k.isDark ? k.raised : k.floor,
                  radius: BorderRadius.circular(24),
                  seed: 7,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 72),
                    child: Row(
                      children: [
                        Expanded(
                          child: Pressable(
                            onTap: empty ? null : onOpen,
                            scale: .97,
                            radius: 24,
                            hint: 'Opens the basket',
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                WireBasket.size.width + 22,
                                9,
                                4,
                                9,
                              ),
                              child: _Sum(
                                empty: empty,
                                total: total,
                                words: [
                                  Fmt.count(count, 'item'),
                                  if (buyer != null) 'for $buyer',
                                ].join(' '),
                              ),
                            ),
                          ),
                        ),
                        if (!empty)
                          Padding(
                            padding: const EdgeInsets.only(right: 13),
                            child: KButton(
                              roomy ? 'Take payment' : 'Take',
                              kind: KButtonKind.floor,
                              size: KButtonSize.medium,
                              onPressed: onPay,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                bottom: 9,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: SizedBox(
                      key: basketKey,
                      width: WireBasket.size.width,
                      child: WireBasket(things: things, hits: hits),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Sum extends StatelessWidget {
  const _Sum({required this.empty, required this.total, required this.words});

  final bool empty;
  final int total;
  final String words;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (empty) {
      return Text(
        'Tap something to sell it',
        style: KType.label.size(14.5).tint(k.onFloorMuted),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RollingNumber(
            total,
            format: Fmt.money,
            style: KType.figure.size(25).tint(k.onFloor),
          ),
        ),
        const V(1),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                words,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KType.caption.tint(k.onFloorMuted),
              ),
            ),
            const H(4),
            Icon(Ph.caretUp, size: 12, color: k.onFloorMuted),
          ],
        ),
      ],
    );
  }
}
