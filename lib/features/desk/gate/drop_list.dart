import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A short list whose rows have weight. A new one drops in at the top and
/// pushes the others down. One that goes lets the others close the gap.
///
/// It only moves what changed, so it can sit on live data.
class DropList<T> extends StatefulWidget {
  const DropList({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
    this.indent = Gap.lg,
  });

  final List<T> items;
  final String Function(T item) idOf;
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Left inset of the hairlines between rows.
  final double indent;

  @override
  State<DropList<T>> createState() => _DropListState<T>();
}

class _Slot<T> {
  _Slot(this.id, this.item, {this.entrance = _Entrance.none});

  final String id;
  T item;
  final _Entrance entrance;
  bool leaving = false;
}

enum _Entrance {
  /// It was there from the start.
  none,

  /// It falls in from the top edge.
  drop,

  /// It was waiting below the last row.
  grow,
}

class _DropListState<T> extends State<DropList<T>> {
  late List<_Slot<T>> _slots = [
    for (final item in widget.items) _Slot(widget.idOf(item), item),
  ];

  @override
  void didUpdateWidget(DropList<T> old) {
    super.didUpdateWidget(old);
    final ids = {for (final item in widget.items) widget.idOf(item)};
    final known = {for (final s in _slots) s.id: s};
    final before = [for (final s in _slots) s.id];
    final next = <_Slot<T>>[];
    for (final (i, item) in widget.items.indexed) {
      final id = widget.idOf(item);
      final slot = known[id];
      if (slot == null) {
        next.add(
          _Slot(id, item, entrance: i == 0 ? _Entrance.drop : _Entrance.grow),
        );
      } else {
        next.add(
          slot
            ..item = item
            ..leaving = false,
        );
      }
    }
    // Rows on their way out stay next to the one they were next to.
    for (final slot in _slots) {
      if (ids.contains(slot.id)) continue;
      slot.leaving = true;
      final at = before.indexOf(slot.id);
      final above = at == 0 ? null : before[at - 1];
      final place = next.indexWhere((s) => s.id == above);
      next.insert(above == null ? _firstOld(next) : place + 1, slot);
    }
    _slots = next;
  }

  /// Where a row goes that used to be the first one.
  int _firstOld(List<_Slot<T>> slots) {
    final i = slots.indexWhere((s) => s.entrance != _Entrance.drop);
    return i < 0 ? slots.length : i;
  }

  void _gone(_Slot<T> slot) {
    if (mounted && slot.leaving) setState(() => _slots.remove(slot));
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      // Built from the bottom up, so a falling row passes in front of others.
      verticalDirection: VerticalDirection.up,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, slot) in _slots.indexed.toList().reversed)
          _Falling(
            key: ValueKey(slot.id),
            entrance: slot.entrance,
            leaving: slot.leaving,
            onGone: () => _gone(slot),
            child: Stack(
              children: [
                widget.itemBuilder(context, slot.item),
                if (i > 0)
                  Positioned(
                    left: widget.indent,
                    right: 0,
                    top: 0,
                    child: ColoredBox(
                      color: k.line,
                      child: const SizedBox(height: 1),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Falling extends StatefulWidget {
  const _Falling({
    super.key,
    required this.entrance,
    required this.leaving,
    required this.onGone,
    required this.child,
  });

  final _Entrance entrance;
  final bool leaving;
  final VoidCallback onGone;
  final Widget child;

  @override
  State<_Falling> createState() => _FallingState();
}

class _FallingState extends State<_Falling> with TickerProviderStateMixin {
  bool get _enters => widget.entrance != _Entrance.none;

  /// How much of its height it takes up.
  late final AnimationController _space = AnimationController.unbounded(
    vsync: this,
    value: _enters ? 0 : 1,
  );

  /// How far it has come down.
  late final AnimationController _fall = AnimationController.unbounded(
    vsync: this,
    value: widget.entrance == _Entrance.drop ? 0 : 1,
  );

  /// The glow of something new.
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
    value: widget.entrance == _Entrance.drop ? 0 : 1,
  );
  late final Listenable _moves = Listenable.merge([_space, _fall, _glow]);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!_enters) return;
    if (Motion.reduced(context)) {
      _space.value = 1;
      _fall.value = 1;
      _glow.value = 1;
      return;
    }
    _space.springTo(1, mass: Mass.kg15);
    if (widget.entrance == _Entrance.drop) {
      _fall.springTo(1, mass: Mass.kg25);
      _glow.forward();
    }
  }

  @override
  void didUpdateWidget(_Falling old) {
    super.didUpdateWidget(old);
    if (old.leaving == widget.leaving) return;
    if (!widget.leaving) {
      _space.springTo(1, mass: Mass.kg5);
      return;
    }
    if (Motion.reduced(context)) {
      _space.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onGone());
      return;
    }
    _space.animateTo(0, duration: Motion.base, curve: Motion.move).whenComplete(
      () {
        if (mounted && widget.leaving) widget.onGone();
      },
    );
  }

  @override
  void dispose() {
    _space.dispose();
    _fall.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return AnimatedBuilder(
      animation: _moves,
      builder: (context, child) {
        final space = _space.value.clamp(0.0, 1.0);
        final glow = 1 - Curves.easeIn.transform(_glow.value);
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: space,
            child: Transform.translate(
              offset: Offset(0, -34 * (1 - _fall.value)),
              child: Opacity(
                opacity: widget.leaving ? space : 1,
                child: ColoredBox(
                  color: Color.lerp(k.surface, k.accentSoft, glow)!,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
