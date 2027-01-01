import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'amount_field.dart';
import 'effect.dart';
import 'weight_stack.dart';

/// Puts more of a product on the shelf, or changes what it costs.
Future<void> restockProduct(BuildContext context, Product product) =>
    showKSheet<void>(
      context,
      title: product.name,
      builder: (context) => _ProductSheet(id: product.id),
    );

/// Adds a new product.
Future<void> editProduct(BuildContext context) => showKSheet<void>(
  context,
  title: 'New product',
  builder: (context) => const _Details(product: null),
);

enum _Pane {
  restock('Restock'),
  details('Price and warning');

  const _Pane(this.label);

  final String label;
}

class _ProductSheet extends ConsumerStatefulWidget {
  const _ProductSheet({required this.id});

  final String id;

  @override
  ConsumerState<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends ConsumerState<_ProductSheet> {
  _Pane _pane = _Pane.restock;

  @override
  Widget build(BuildContext context) {
    final product = ref.watch(gymProvider.select((g) => g.product(widget.id)));
    if (product == null) {
      return Text(
        'This product is gone.',
        style: KType.body.tint(context.k.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KSegmented<_Pane>(
          options: _Pane.values,
          value: _pane,
          labelOf: (p) => p.label,
          onChanged: (p) => setState(() => _pane = p),
        ),
        const V(Gap.xl),
        SmoothSize(
          duration: Motion.base,
          alignment: Alignment.topCenter,
          child: switch (_pane) {
            _Pane.restock => _Restock(product: product),
            _Pane.details => _Details(product: product),
          },
        ),
      ],
    );
  }
}

/// How many came in. They drop onto the stack while you count.
class _Restock extends ConsumerStatefulWidget {
  const _Restock({required this.product});

  final Product product;

  @override
  ConsumerState<_Restock> createState() => _RestockState();
}

class _RestockState extends ConsumerState<_Restock> {
  int _count = 0;
  int _cost = 0;
  bool _done = false;

  /// Enough for four times the warning level, which fills the stack.
  int get _full =>
      (widget.product.lowAt * 4 - widget.product.stock).clamp(0, 999);

  Future<void> _put() async {
    final p = widget.product;
    final count = _count;
    final cost = _cost;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).restock(p.id, count, cost: cost),
    );
    if (!ok) return;
    Haptics.fire(Haptic.heavy);
    setState(() => _done = true);
    // Long enough to see the stack settle.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    KToast.show(
      context,
      cost > 0
          ? '$count more of ${p.name}, ${Fmt.money(cost)} booked'
          : '$count more of ${p.name}',
    );
    // Somebody may have closed it meanwhile, and then it is on its way out.
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = widget.product;
    final full = _full;
    final coming = _done ? 0 : _count;
    // Only owners get that note.
    final mine = ref.watch(roleProvider) == Role.owner;
    void count(int n) {
      if (!_done) setState(() => _count = n);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            WeightStack(
              stock: p.stock,
              lowAt: p.lowAt,
              coming: coming,
              size: const Size(112, 158),
            ),
            const H(Gap.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitLine(
                    height: 62,
                    alignment: Alignment.bottomLeft,
                    child: RollingNumber(
                      p.stock + coming,
                      format: Fmt.number,
                      rollIn: false,
                      style: KType.hero.size(60).tint(k.ink),
                      semanticLabel: '${p.stock + coming} on the shelf',
                    ),
                  ),
                  Text('on the shelf', style: KType.heading.tint(k.ink)),
                  const V(4),
                  Text(
                    p.isLow
                        ? 'The pin is at ${p.lowAt}. Below it ${mine ? 'you get' : 'the owner gets'} a note.'
                        : '${mine ? 'You get' : 'The owner gets'} a note when ${p.lowAt} are left.',
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const V(Gap.xl),
        Row(
          children: [
            Expanded(
              child: Text('How many came in', style: KType.strong.tint(k.ink)),
            ),
            KStepper(
              value: _count.toDouble(),
              label: 'pieces',
              max: 500,
              onChanged: (v) => count(v.round()),
            ),
          ],
        ),
        const V(Gap.sm),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final n in const [6, 12, 24])
              KChip('$n', selected: _count == n, onTap: () => count(n)),
            if (full > 0 && !_done)
              KChip(
                'Fill up, $full',
                selected: _count == full,
                onTap: () => count(full),
              ),
          ],
        ),
        const V(Gap.lg),
        AmountField(
          label: 'What it cost',
          hint: 'Leave empty if you paid nothing',
          value: _cost,
          onChanged: (v) => setState(() => _cost = v),
          helper: 'Goes into the books as shop stock.',
        ),
        const V(Gap.xl),
        KButton(
          _done
              ? 'On the shelf'
              : _count == 0
              ? 'Put it on the shelf'
              : 'Put $_count on the shelf',
          icon: _done ? Ph.check : null,
          expand: true,
          haptic: Haptic.medium,
          onPressed: _count == 0
              ? null
              : _done
              ? () {}
              : _put,
        ),
      ],
    );
  }
}

/// Name, kind, price and warning level. Without a [product] it makes a new one.
class _Details extends ConsumerStatefulWidget {
  const _Details({required this.product});

  final Product? product;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  late final _name = TextEditingController(text: widget.product?.name);
  late ProductKind _kind = widget.product?.kind ?? ProductKind.drinks;
  late int _price = widget.product?.price ?? 0;
  late int _lowAt = widget.product?.lowAt ?? 5;
  int _stock = 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _changed {
    final p = widget.product;
    return p == null ||
        _name.text.trim() != p.name ||
        _kind != p.kind ||
        _price != p.price ||
        _lowAt != p.lowAt;
  }

  void _save() {
    final old = widget.product;
    final name = _name.text.trim();
    final saved = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .saveProduct(
            old?.copyWith(
                  name: name,
                  kind: _kind,
                  price: _price,
                  lowAt: _lowAt,
                ) ??
                Product(
                  id: '',
                  name: name,
                  kind: _kind,
                  price: _price,
                  stock: _stock,
                  lowAt: _lowAt,
                ),
          ),
      done: old == null
          ? '$name is in the shop'
          : old.price == _price
          ? '$name is saved'
          : '$name costs ${Fmt.money(_price)} at the till now',
    );
    if (saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final old = widget.product;
    Widget count(
      String title,
      String label,
      int value,
      ValueChanged<int> onChanged,
    ) => Row(
      children: [
        Expanded(child: Text(title, style: KType.strong.tint(k.ink))),
        KStepper(
          value: value.toDouble(),
          label: label,
          compact: true,
          max: 500,
          onChanged: (v) => setState(() => onChanged(v.round())),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KField(
          label: 'Name',
          controller: _name,
          hint: 'Water, 1 litre',
          maxLength: 40,
          capitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
        ),
        const V(Gap.lg),
        AmountField(
          label: 'Price',
          hint: 'What people pay',
          value: _price,
          onChanged: (v) => setState(() => _price = v),
        ),
        Effect(
          old != null && _price > 0 && _price != old.price
              ? 'It costs ${Fmt.money(_price)} at the till from now on.'
              : null,
          padding: const EdgeInsets.only(top: Gap.sm),
        ),
        const V(Gap.md),
        Wrap(
          spacing: Gap.sm,
          children: [
            for (final kind in ProductKind.values)
              KChip(
                kind.label,
                selected: kind == _kind,
                onTap: () => setState(() => _kind = kind),
              ),
          ],
        ),
        const V(Gap.md),
        if (old == null) ...[
          count('On the shelf now', 'pieces', _stock, (v) => _stock = v),
          const V(Gap.sm),
        ],
        count(
          ref.watch(roleProvider) == Role.owner
              ? 'Warn me at'
              : 'Warn the owner at',
          'pieces left',
          _lowAt,
          (v) => _lowAt = v,
        ),
        const V(Gap.xl),
        KButton(
          old == null ? 'Add to the shop' : 'Save',
          expand: true,
          onPressed: _name.text.trim().isEmpty || _price <= 0 || !_changed
              ? null
              : _save,
        ),
      ],
    );
  }
}
