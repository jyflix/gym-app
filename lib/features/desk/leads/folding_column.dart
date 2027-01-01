import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// A column that makes room with a spring when a child joins it, and closes the
/// gap when one leaves. Every child needs a key.
class FoldingColumn extends StatefulWidget {
  const FoldingColumn({super.key, required this.children, this.gap = Gap.md});

  final List<Widget> children;

  /// Space below every child.
  final double gap;

  @override
  State<FoldingColumn> createState() => _FoldingColumnState();
}

class _Fold {
  _Fold(this.child, this.open);

  Widget child;

  /// 1 while it takes up its space, 0 when the gap is closed.
  final AnimationController open;
  bool leaving = false;
}

class _FoldingColumnState extends State<FoldingColumn>
    with TickerProviderStateMixin {
  late List<_Fold> _folds = [
    for (final c in widget.children) _Fold(c, _controller(1)),
  ];

  AnimationController _controller(double value) =>
      AnimationController.unbounded(vsync: this, value: value);

  @override
  void didUpdateWidget(FoldingColumn old) {
    super.didUpdateWidget(old);
    final still = Motion.reduced(context);
    final had = {for (final f in _folds) f.child.key: f};
    final stays = {for (final c in widget.children) c.key};
    final next = <_Fold>[];
    for (final child in widget.children) {
      final fold = had[child.key];
      if (fold == null) {
        final fresh = _Fold(child, _controller(still ? 1 : 0));
        if (!still) fresh.open.springTo(1, mass: Mass.kg15);
        next.add(fresh);
        continue;
      }
      fold.child = child;
      if (fold.leaving) {
        fold.leaving = false;
        fold.open.springTo(1, mass: Mass.kg15);
      }
      next.add(fold);
    }
    for (final (i, fold) in _folds.indexed) {
      if (stays.contains(fold.child.key)) continue;
      if (still) {
        fold.open.dispose();
        continue;
      }
      // Closes its gap behind the neighbour it used to follow.
      var place = 0;
      for (final before in _folds.take(i).toList().reversed) {
        final at = next.indexOf(before);
        if (at < 0) continue;
        place = at + 1;
        break;
      }
      next.insert(place, fold);
      if (!fold.leaving) {
        fold.leaving = true;
        fold.open
            .animateTo(0, duration: Motion.base, curve: Motion.move)
            .whenComplete(() => _drop(fold));
      }
    }
    _folds = next;
  }

  void _drop(_Fold fold) {
    if (!mounted || !fold.leaving) return;
    setState(() => _folds.remove(fold));
    fold.open.dispose();
  }

  @override
  void dispose() {
    for (final f in _folds) {
      f.open.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final f in _folds)
        AnimatedBuilder(
          key: f.child.key,
          animation: f.open,
          builder: (context, child) {
            final v = f.open.value;
            return Align(
              alignment: Alignment.topCenter,
              heightFactor: v.clamp(0, 1.2),
              child: Opacity(opacity: v.clamp(0, 1), child: child),
            );
          },
          // The one that leaves may already be back in the column next to it.
          child: IgnorePointer(
            ignoring: f.leaving,
            child: ExcludeSemantics(
              excluding: f.leaving,
              child: HeroMode(
                enabled: !f.leaving,
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.only(bottom: widget.gap),
                  child: f.child,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
