import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../domain/domain.dart';

/// The gate opens: the plate someone slid along the bar keeps going, grows until
/// it blocks the way, and then rolls aside.
class GateOpening extends StatefulWidget {
  const GateOpening({
    super.key,
    required this.role,
    required this.from,
    required this.gate,
    required this.onCovered,
    required this.onDone,
  });

  final Role role;

  /// Where the plate starts, in the coordinates of this widget.
  final Rect from;

  /// What it covers.
  final Rect gate;

  /// Everything behind the plate can change now.
  final VoidCallback onCovered;
  final VoidCallback onDone;

  @override
  State<GateOpening> createState() => _GateOpeningState();
}

class _GateOpeningState extends State<GateOpening>
    with SingleTickerProviderStateMixin {
  static const _length = Duration(milliseconds: 1380);

  /// When the plate has landed and when it starts to roll, 0 to 1.
  static const _land = .25;
  static const _roll = .36;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _length,
  );
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _c
      ..addListener(_watch)
      ..forward().whenComplete(() {
        if (mounted) widget.onDone();
      });
  }

  void _watch() {
    if (_covered || _c.value < _land) return;
    _covered = true;
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      ChalkLayer.maybeOf(context)
          ?.clap(box.localToGlobal(widget.gate.center), power: 1.7);
    }
    widget.onCovered();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final width = MediaQuery.sizeOf(context).width;
        final t = _c.value;
        final cover = widget.gate.size.bottomRight(Offset.zero).distance + 12;

        final s = Mass.kg15.at(t / _land * .34);
        final grown = Curves.easeIn.transform(s.clamp(0, 1));
        var center = Offset.lerp(widget.from.center, widget.gate.center, s)!;
        final size = widget.from.width + (cover - widget.from.width) * grown;
        var turn = -.9 * (1 - s);

        if (t > _roll) {
          // Heavy things start slowly.
          final p = Curves.easeInCubic.transform((t - _roll) / (1 - _roll));
          final way = (width - widget.gate.center.dx + cover / 2 + 20) * p;
          center += Offset(way, 0);
          turn = way / (math.pi * cover);
        }
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: Rect.fromCircle(center: center, radius: size / 2),
              child: FittedBox(
                child: PlateDisc(
                  plate: widget.role.plate,
                  size: cover,
                  top: widget.role.plateText,
                  bottom: widget.role.kg,
                  turn: turn,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
