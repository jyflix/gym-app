import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/charts/chart_motion.dart' show SpringSet;
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'permission_words.dart';

/// The roles as plates on a steel bar. Everything a role may do weighs a kilo:
/// give it more and the plate grows, the bar dips, and the number rolls on.
///
/// Swipe to roll another role to the middle.
class AccessRail extends StatefulWidget {
  const AccessRail({
    super.key,
    required this.controller,
    required this.roles,
    required this.kilos,
    required this.current,
    required this.onChanged,
    required this.onTap,
    required this.keys,
  });

  final PageController controller;
  final List<Role> roles;

  /// How many things each role may do.
  final List<int> kilos;
  final int current;
  final ValueChanged<int> onChanged;
  final ValueChanged<int> onTap;

  /// One for every plate, to find out where it is.
  final List<GlobalKey> keys;

  /// Everything there is.
  static const plate = 154.0;
  static const height = plate + _sag + _bar + 10;

  /// How far the heaviest role bends the bar.
  static const _sag = 15.0;
  static const _bar = 8.0;

  @override
  State<AccessRail> createState() => _AccessRailState();
}

class _AccessRailState extends State<AccessRail> with TickerProviderStateMixin {
  late final SpringSet _kilos = SpringSet(this, mass: Mass.kg25)
    ..place([for (final k in widget.kilos) k.toDouble()]);

  /// The bar swinging after something landed on it, or was taken off.
  late final AnimationController _swing = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void didUpdateWidget(AccessRail old) {
    super.didUpdateWidget(old);
    final now = [for (final k in widget.kilos) k.toDouble()];
    if (Motion.reduced(context)) return _kilos.place(now);
    _kilos.aim(now);
    if (old.current != widget.current) return;
    final more = widget.kilos[widget.current] - old.kilos[widget.current];
    if (more == 0) return;
    _swing.springTo(
      0,
      mass: Mass.kg25,
      velocity: more.sign * math.min(460, 250 + more.abs() * 24),
    );
  }

  @override
  void dispose() {
    _kilos.dispose();
    _swing.dispose();
    super.dispose();
  }

  double get _page {
    final c = widget.controller;
    return c.hasClients && c.position.haveDimensions
        ? c.page ?? widget.current.toDouble()
        : widget.current.toDouble();
  }

  /// Weight in the middle of the bar. Between two roles while they roll past.
  double _load() {
    final page = _page.clamp(0.0, _kilos.length - 1.0);
    final low = page.floor();
    final high = math.min(low + 1, _kilos.length - 1);
    return _kilos[low] + (_kilos[high] - _kilos[low]) * (page - low);
  }

  /// How far the bar hangs down at [x].
  double _dip(double x, double width) {
    final u = (x - width / 2) / (width / 2);
    final middle = _load() / everyPermission * AccessRail._sag + _swing.value;
    return middle * math.max(0, 1 - u * u);
  }

  static double _sizeOf(double kilos) =>
      AccessRail.plate * (.6 + .4 * (kilos / everyPermission).clamp(0, 1.1));

  Widget _plate(int i, Listenable motion, double slot, double width) {
    final role = widget.roles[i];
    return AnimatedBuilder(
      animation: motion,
      builder: (context, number) {
        final off = i - _page;
        final near = (1 - off.abs()).clamp(0.0, 1.0);
        final size = _sizeOf(_kilos[i]);
        final dip = _dip(width / 2 + off * slot, width);
        return Align(
          alignment: Alignment.topCenter,
          child: Transform.translate(
            offset: Offset(0, AccessRail.plate - size + dip),
            child: Opacity(
              opacity: .34 + .66 * near,
              child: PlateDisc(
                key: widget.keys[i],
                plate: role.plate,
                size: size,
                top: role.plateText,
                bottom: 'KG',
                turn: off * slot / (math.pi * size),
                child: Transform.scale(
                  scale: size / AccessRail.plate,
                  child: number,
                ),
              ),
            ),
          ),
        );
      },
      // Cast into the plate, so it does not grow with the text size.
      child: MediaQuery.withNoTextScaling(
        child: RollingNumber(
          widget.kilos[i],
          rollIn: false,
          style: KType.hero.size(54).tint(role.plate.onFill),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final motion = Listenable.merge([widget.controller, _kilos, _swing]);
    return SizedBox(
      height: AccessRail.height,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final slot = width * widget.controller.viewportFraction;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _BarPainter(
                      motion,
                      top: AccessRail.plate,
                      thickness: AccessRail._bar,
                      dipAt: (x) => _dip(x, width),
                    ),
                  ),
                ),
              ),
              PageView.builder(
                controller: widget.controller,
                clipBehavior: Clip.none,
                itemCount: widget.roles.length,
                onPageChanged: widget.onChanged,
                itemBuilder: (context, i) => Semantics(
                  button: true,
                  selected: i == widget.current,
                  label:
                      '${widget.roles[i].label}, '
                      '${widget.kilos[i]} switched on',
                  excludeSemantics: true,
                  onTap: () => widget.onTap(i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onTap(i),
                    child: _plate(i, motion, slot, width),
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

/// A round bar that bends under what stands on it.
class _BarPainter extends CustomPainter {
  _BarPainter(
    Listenable motion, {
    required this.top,
    required this.thickness,
    required this.dipAt,
  }) : super(repaint: motion);

  final double top;
  final double thickness;
  final double Function(double x) dipAt;

  @override
  void paint(Canvas canvas, Size size) {
    Path line(double y) {
      const steps = 28;
      final path = Path();
      for (var i = 0; i <= steps; i++) {
        final x = size.width * i / steps;
        final at = y + dipAt(x);
        i == 0 ? path.moveTo(x, at) : path.lineTo(x, at);
      }
      return path;
    }

    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final third = thickness / 3;
    for (final (i, color) in steelShades.indexed) {
      canvas.drawPath(
        line(top + third * (i + .5)),
        pen
          ..color = color
          // A hair of overlap, so no gap shows between the shades.
          ..strokeWidth = third + .6,
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => true;
}
