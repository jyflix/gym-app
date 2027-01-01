import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../control/parts.dart';

/// The club's name cast into a plate. It rolls in, and takes a knock with every
/// letter you change.
class NamePlate extends StatefulWidget {
  const NamePlate({
    super.key,
    required this.name,
    required this.line,
    this.size = 196,
  });

  final String name;
  final String line;
  final double size;

  @override
  State<NamePlate> createState() => _NamePlateState();
}

class _NamePlateState extends State<NamePlate>
    with SingleTickerProviderStateMixin {
  /// Turns away from upright.
  late final AnimationController _knock = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void didUpdateWidget(NamePlate old) {
    super.didUpdateWidget(old);
    final grew =
        widget.name.length + widget.line.length >=
        old.name.length + old.line.length;
    if ((old.name == widget.name && old.line == widget.line) ||
        Motion.reduced(context)) {
      return;
    }
    _knock.springTo(0, mass: Mass.kg5, velocity: grew ? .24 : -.24);
  }

  @override
  void dispose() {
    _knock.dispose();
    super.dispose();
  }

  static String _cast(String text, String empty) {
    final t = text.trim().toUpperCase();
    return t.isEmpty ? empty : t;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final way = width / 2 + widget.size;
    return Semantics(
      image: true,
      label: 'A plate that says ${widget.name}. ${widget.line}',
      excludeSemantics: true,
      child: Column(
        children: [
          SpringBuilder(
            from: 1,
            to: 0,
            mass: Mass.kg25,
            delay: const Duration(milliseconds: 160),
            builder: (context, toGo, _) => Transform.translate(
              offset: Offset(-way * toGo, 0),
              child: AnimatedBuilder(
                animation: _knock,
                builder: (context, _) => PlateDisc(
                  plate: context.k.plate,
                  size: widget.size,
                  top: _cast(widget.name, '?'),
                  bottom: _cast(widget.line, ''),
                  // Rolls exactly as far as it travels.
                  turn: -way * toGo / (math.pi * widget.size) + _knock.value,
                ),
              ),
            ),
          ),
          const SteelRail(),
        ],
      ),
    );
  }
}
