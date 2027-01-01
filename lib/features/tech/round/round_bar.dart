import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The bar you load on your way through the club: a plate on each side for
/// every two checks. After the first of the two it hangs at the end of the
/// sleeve, the second pushes it home. Once all are ticked the collars close.
///
/// A [resting] bar still carries the plates of the last round, in bare steel.
/// They come off when a new one starts.
class RoundBar extends StatefulWidget {
  const RoundBar({
    super.key,
    required this.done,
    required this.total,
    this.resting = false,
    this.height = 92,
    this.onClosed,
  });

  final int done;
  final int total;
  final bool resting;
  final double height;

  /// The collars have just closed, because the last check was ticked.
  final VoidCallback? onClosed;

  @override
  State<RoundBar> createState() => _RoundBarState();
}

/// One pair of plates. [slide] is 0 off the bar and 1 in its place.
class _Pair {
  _Pair(this.plate, this.slide);

  final Plate plate;
  final AnimationController slide;
  bool leaving = false;
}

class _RoundBarState extends State<RoundBar> with TickerProviderStateMixin {
  final List<_Pair> _pairs = [];
  final Set<Timer> _timers = {};
  bool _started = false;

  /// How far a plate is on while it waits for the second check.
  static const _half = .74;

  double _placeOf(int pair) =>
      (widget.done - pair * 2).clamp(0, 2) == 1 ? _half : 1;

  int get _count => (widget.done + 1) ~/ 2;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load(stagger: true);
  }

  @override
  void didUpdateWidget(RoundBar old) {
    super.didUpdateWidget(old);
    if (old.done == widget.done && old.resting == widget.resting) return;
    _load(stagger: old.resting != widget.resting);
    final all = widget.done == widget.total && !widget.resting;
    if (all && !old.resting && old.done < old.total) {
      // The last plate has to be home first.
      _later(const Duration(milliseconds: 520), () => widget.onClosed?.call());
    }
  }

  void _later(Duration wait, VoidCallback run) {
    late final Timer timer;
    timer = Timer(wait, () {
      _timers.remove(timer);
      if (mounted) run();
    });
    _timers.add(timer);
  }

  void _load({required bool stagger}) {
    final still = Motion.reduced(context);
    final plate = widget.resting ? Plate.steel : Plate.orange;
    final keep = [
      for (final p in _pairs)
        if (!p.leaving && p.plate == plate) p,
    ];
    // What is too much comes off from the outside.
    for (final p in _pairs.reversed.toList()) {
      final place = keep.indexOf(p);
      if (p.leaving || place >= 0 && place < _count) continue;
      p.leaving = true;
      if (still) {
        _drop(p);
      } else {
        p.slide
            .animateTo(0, duration: Motion.base, curve: Motion.exit)
            .whenComplete(() => mounted ? setState(() => _drop(p)) : null);
      }
    }
    for (var i = 0; i < _count; i++) {
      final pair = i < keep.length
          ? keep[i]
          : _Pair(plate, AnimationController.unbounded(vsync: this, value: 0));
      if (i >= keep.length) _pairs.add(pair);
      final to = _placeOf(i);
      if (still) {
        pair.slide.value = to;
      } else if (stagger) {
        _later(Duration(milliseconds: 160 + 95 * i), () {
          if (!pair.leaving) pair.slide.springTo(_placeOf(i));
        });
      } else {
        pair.slide.springTo(to, mass: Mass.kg15);
      }
    }
  }

  void _drop(_Pair pair) {
    _pairs.remove(pair);
    pair.slide.dispose();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    for (final p in _pairs) {
      p.slide.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.resting
        ? 'The bar is still loaded from the last round'
        : 'Bar with ${Fmt.count(widget.done ~/ 2, 'plate')} on each side',
    child: RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
          painter: BarbellPainter(
            plates: [for (final p in _pairs) (20, p.plate, p.slide, p.leaving)],
            collars: widget.done == widget.total,
          ),
        ),
      ),
    ),
  );
}
