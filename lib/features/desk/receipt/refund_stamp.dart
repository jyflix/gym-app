import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Paper that gets a "Refunded" stamp when [stamped] turns on. The stamp comes
/// down hard and the paper gives a little.
class RefundStamp extends StatefulWidget {
  const RefundStamp({super.key, required this.stamped, required this.child});

  final bool stamped;
  final Widget child;

  @override
  State<RefundStamp> createState() => _RefundStampState();
}

class _RefundStampState extends State<RefundStamp>
    with TickerProviderStateMixin {
  /// 0 high above the paper, 1 on it.
  late final AnimationController _down = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 210),
    value: widget.stamped ? 1 : 0,
  );

  /// How far the paper is pushed down.
  late final AnimationController _paper = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void didUpdateWidget(RefundStamp old) {
    super.didUpdateWidget(old);
    if (widget.stamped == old.stamped) return;
    if (!widget.stamped || Motion.reduced(context)) {
      _down.value = widget.stamped ? 1 : 0;
      return;
    }
    _hit();
  }

  /// Waits until the question is off the screen.
  Future<void> _hit() async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    if (!mounted || !widget.stamped) return;
    await _down.forward(from: 0);
    if (!mounted) return;
    Haptics.fire(Haptic.heavy);
    _paper.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 380),
          bounce: .4,
        ),
        0,
        0,
        330,
      ),
    );
  }

  @override
  void dispose() {
    _down.dispose();
    _paper.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _paper,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, _paper.value),
      child: Transform.rotate(angle: _paper.value * .0022, child: child),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: AnimatedBuilder(
                animation: _down,
                builder: (context, child) {
                  final v = Curves.easeInQuad.transform(_down.value);
                  return Opacity(
                    opacity: (v * 1.6).clamp(0, 1),
                    child: Transform.scale(scale: 2.6 - 1.6 * v, child: child),
                  );
                },
                child: const Align(
                  alignment: Alignment(.1, -.1),
                  child: _Stamp(),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Stamp extends StatelessWidget {
  const _Stamp();

  @override
  Widget build(BuildContext context) {
    final ink = Plate.red.fill.withValues(alpha: .82);
    return Transform.rotate(
      angle: -.2,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: ink, width: 3),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(15, 4, 15, 6),
          decoration: BoxDecoration(
            border: Border.all(color: ink, width: 1.4),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            'Refunded',
            textScaler: TextScaler.noScaling,
            style: KType.title.size(27).flex(weight: 850, width: 118).tint(ink),
          ),
        ),
      ),
    );
  }
}
