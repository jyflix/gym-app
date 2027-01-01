import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../member/plan_words.dart';
import 'basket.dart';
import 'product_art.dart';

/// Opens the basket: how many of each, and who it is for. Returns true when the
/// person at the desk wants to take the payment.
Future<bool> openBasket(BuildContext context, Basket basket) async {
  final pay = await showKSheet<bool>(
    context,
    title: 'Basket',
    builder: (_) => _Lines(basket),
    footer: (_) => _Total(basket),
  );
  return pay ?? false;
}

class _Lines extends ConsumerStatefulWidget {
  const _Lines(this.basket);

  final Basket basket;

  @override
  ConsumerState<_Lines> createState() => _LinesState();
}

class _LinesState extends ConsumerState<_Lines> {
  Basket get _basket => widget.basket;

  @override
  void initState() {
    super.initState();
    _basket.addListener(_closeWhenEmpty);
  }

  @override
  void dispose() {
    _basket.removeListener(_closeWhenEmpty);
    super.dispose();
  }

  void _closeWhenEmpty() {
    if (_basket.isEmpty && mounted && ModalRoute.of(context)!.isCurrent) {
      Navigator.pop(context, false);
    }
  }

  Future<void> _pickBuyer() async {
    final gym = ref.read(gymProvider);
    final contacts = ref.read(canProvider(Permission.viewContacts));
    final inside = {for (final v in gym.inside) v.personId: v.inAt};
    final people = gym.members
      ..sort((a, b) {
        final here = inside.containsKey(a.id) ? 0 : 1;
        final there = inside.containsKey(b.id) ? 0 : 1;
        return here != there ? here - there : a.name.compareTo(b.name);
      });
    final who = await pickPerson(
      context,
      title: 'Who is it for?',
      people: people,
      note: (p) => switch (inside[p.id]) {
        final at? => 'Inside since ${Fmt.time(at)}',
        null when contacts => p.phone,
        null => planWords(gym, p).text,
      },
    );
    if (who != null && mounted) _basket.buyer = who.id;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.products));
    final gym = ref.read(gymProvider);
    return ListenableBuilder(
      listenable: _basket,
      builder: (context, _) {
        final buyer = gym.personOrNull(_basket.buyer);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SmoothSize(
              duration: Motion.base,
              alignment: Alignment.topCenter,
              child: KGroup(
                indent: 76,
                children: [
                  for (final MapEntry(key: id, value: n)
                      in _basket.items.entries)
                    if (gym.product(id) case final p?)
                      _Line(
                        key: ValueKey(id),
                        product: p,
                        quantity: n,
                        onChanged: (n) => _basket.put(id, n),
                      ),
                ],
              ),
            ),
            const V(Gap.md),
            KGroup(
              children: [
                KRow(
                  title: buyer?.name ?? 'Walk-in guest',
                  subtitle: buyer == null
                      ? 'Pick a member to save the receipt'
                      : 'They find the receipt in their app',
                  leading: buyer == null
                      ? const IconWell(Ph.userFill)
                      : PersonAvatar(look: buyer.look, size: 42),
                  trailing: buyer == null
                      ? null
                      : KIconButton(
                          Ph.x,
                          label: 'Not for ${buyer.firstName}',
                          size: 44,
                          iconSize: 17,
                          color: k.muted,
                          onPressed: () => _basket.buyer = null,
                        ),
                  onTap: _pickBuyer,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.product,
    required this.quantity,
    required this.onChanged,
  });

  final Product product;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final all = quantity >= product.stock;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Center(child: ProductArt(product: product, height: 50)),
          ),
          const H(Gap.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name, style: KType.strong.tint(k.ink)),
                const V(2),
                Text(
                  all
                      ? 'That is all we have'
                      : '${Fmt.money(product.price)} each',
                  style: KType.caption.tint(all ? k.warn : k.muted),
                ),
              ],
            ),
          ),
          const H(Gap.sm),
          KStepper(
            value: quantity.toDouble(),
            label: product.name,
            max: product.stock.toDouble(),
            compact: true,
            onChanged: (v) => onChanged(v.round()),
          ),
        ],
      ),
    );
  }
}

class _Total extends ConsumerWidget {
  const _Total(this.basket);

  final Basket basket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    return ListenableBuilder(
      listenable: basket,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Total', style: KType.heading.tint(k.ink))),
              RollingNumber(
                basket.totalIn(ref.read(gymProvider)),
                format: Fmt.money,
                rollIn: false,
                style: KType.figure.tint(k.ink),
              ),
            ],
          ),
          const V(14),
          KButton(
            'Take payment',
            expand: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
  }
}
