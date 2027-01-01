import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import 'paper_ticket.dart';

/// A ticket that can be torn in two to cancel what it is for.
///
/// Pull it sideways, or tap the stub, and it starts to tear. It waits like that
/// until [onTear] has asked the person. A no lets it grow back together. After
/// a yes both halves drop and [onGone] runs when they are out of sight.
///
/// A [fresh] one is printed: it feeds out from above into the place it opens.
class TearTicket extends StatefulWidget {
  const TearTicket({
    super.key,
    required this.child,
    required this.stub,
    required this.onTear,
    required this.onGone,
    this.onTap,
    this.stubLabel,
    this.header,
    this.fresh = false,
    this.gap = Gap.md,
  });

  final Widget child;
  final Widget stub;

  /// Asks and cancels. Null when it can't be cancelled.
  final Future<bool> Function()? onTear;
  final VoidCallback onGone;
  final VoidCallback? onTap;

  /// What tapping the stub does, for screen readers.
  final String? stubLabel;

  /// Stands above the ticket and leaves with it.
  final Widget? header;

  /// Comes out of the printer the first time it is shown.
  final bool fresh;

  /// Space below, which closes together with the ticket.
  final double gap;

  @override
  State<TearTicket> createState() => _TearTicketState();
}

class _TearTicketState extends State<TearTicket> with TickerProviderStateMixin {
  /// Torn this far, it asks.
  static const _enough = .5;

  /// The paper gives easily at first and holds at [_most].
  static const _most = .85;
  static const _give = 95.0;

  late final AnimationController _tear = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  late final AnimationController _room = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: Motion.base,
    value: widget.fresh ? 0 : 1,
  );
  Timer? _print;
  double _pulled = 0;
  bool _asking = false;
  bool _gone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.fresh || _room.value > 0 || _print != null) return;
    if (Motion.reduced(context)) {
      _room.value = 1;
      return;
    }
    // Whatever asked for it gets out of the way first.
    _print = Timer(const Duration(milliseconds: 320), () {
      Haptics.fire(Haptic.light);
      _room.forward();
    });
  }

  @override
  void dispose() {
    _print?.cancel();
    _tear.dispose();
    _fall.dispose();
    _room.dispose();
    super.dispose();
  }

  void _grab(DragStartDetails d) {
    // Takes over where it was, also when it was just growing back together.
    _pulled = -_give * math.log(1 - _tear.value.clamp(0, _most * .99) / _most);
  }

  void _pull(DragUpdateDetails d) {
    if (_asking) return;
    final holes = (_tear.value * 12).floor();
    _pulled += d.primaryDelta ?? 0;
    _tear.value = _most * (1 - math.exp(-_pulled.abs() / _give));
    // One click for every hole that gives way.
    if ((_tear.value * 12).floor() > holes) Haptics.fire(Haptic.select);
  }

  void _release(DragEndDetails d) {
    if (_asking) return;
    _tear.value >= _enough ? _ask() : _mend();
  }

  void _mend() {
    if (!_asking && _tear.value > 0) _tear.springTo(0, mass: Mass.kg5);
  }

  Future<void> _ask() async {
    final onTear = widget.onTear;
    if (_asking || onTear == null) return;
    _asking = true;
    if (!Motion.reduced(context)) {
      unawaited(_tear.springTo(.62, mass: Mass.kg5));
    }
    final yes = await onTear();
    if (!mounted) return;
    if (!yes) {
      _asking = false;
      _mend();
      return;
    }
    if (!Motion.reduced(context)) {
      // Let the sheet get out of the way first.
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!mounted) return;
      Haptics.fire(Haptic.heavy);
      await _tear.animateTo(
        1,
        duration: const Duration(milliseconds: 110),
        curve: Motion.exit,
      );
      if (!mounted) return;
      await _fall.forward();
      if (!mounted) return;
      _gone = true;
      await _room.reverse();
      if (!mounted) return;
    }
    widget.onGone();
  }

  @override
  Widget build(BuildContext context) {
    final can = widget.onTear != null;
    final stub = can
        ? Pressable(
            onTap: _ask,
            scale: .93,
            label: widget.stubLabel,
            child: widget.stub,
          )
        : widget.stub;
    Widget ticket = AnimatedBuilder(
      animation: Listenable.merge([_tear, _fall]),
      builder: (context, _) => PaperTicket(
        stubColor: context.k.sunken,
        tear: _tear.value,
        fall: _fall.value,
        stub: stub,
        child: widget.child,
      ),
    );
    if (widget.onTap != null) {
      ticket = Pressable(onTap: widget.onTap, scale: .98, child: ticket);
    }
    return AnimatedBuilder(
      animation: _room,
      builder: (context, child) {
        final printing = _room.status == AnimationStatus.forward;
        return ClipRect(
          clipper: _Slot(closed: _room.value < 1 && !_gone),
          child: Align(
            alignment: printing ? Alignment.bottomCenter : Alignment.topCenter,
            heightFactor: (printing ? Motion.enter : Motion.move).transform(
              _room.value,
            ),
            child: child,
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.header != null)
            FadeTransition(opacity: _room, child: widget.header),
          GestureDetector(
            onHorizontalDragStart: can ? _grab : null,
            onHorizontalDragUpdate: can ? _pull : null,
            onHorizontalDragEnd: can ? _release : null,
            onHorizontalDragCancel: can ? _mend : null,
            child: Padding(
              padding: EdgeInsets.only(bottom: widget.gap),
              child: ticket,
            ),
          ),
        ],
      ),
    );
  }
}

/// The slot a ticket comes out of. Open, nothing is cut off, so a ticket can
/// swing beyond its own edges.
class _Slot extends CustomClipper<Rect> {
  const _Slot({required this.closed});

  final bool closed;

  @override
  Rect getClip(Size size) => closed
      ? Rect.fromLTRB(-40, 0, size.width + 40, size.height)
      : Rect.fromLTRB(-400, -400, size.width + 400, size.height + 400);

  @override
  bool shouldReclip(_Slot old) => old.closed != closed;
}
