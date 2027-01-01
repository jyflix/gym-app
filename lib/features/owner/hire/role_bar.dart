import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../staff/role_rack.dart';

/// Pick a role by loading the bar. The plate jumps off the rack, turns on its
/// edge and slides onto both ends of the bar, which gives under the weight.
class RoleBar extends StatefulWidget {
  const RoleBar({super.key, required this.value, required this.onChanged});

  final Role? value;
  final ValueChanged<Role> onChanged;

  @override
  State<RoleBar> createState() => _RoleBarState();
}

class _RoleBarState extends State<RoleBar> with TickerProviderStateMixin {
  static const _tall = 92.0;
  static const _flight = Duration(milliseconds: 430);

  final _stage = GlobalKey();
  final _spots = {for (final r in teamRoles) r: GlobalKey()};

  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: _flight,
  )..addListener(_handOver);

  /// How far the bar hangs down after a plate has hit the collar.
  late final AnimationController _dip = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// On the bar. Empty while a plate is in the air.
  late Role? _loaded = widget.value;
  Role? _flying;
  Offset _from = Offset.zero;
  double _size = 50;

  Future<void> _take(Role role) async {
    if (role == (_flying ?? _loaded)) return;
    final spot = _spots[role]?.currentContext?.findRenderObject();
    final stage = _stage.currentContext?.findRenderObject();
    widget.onChanged(role);
    if (spot is! RenderBox || stage is! RenderBox || Motion.reduced(context)) {
      setState(() => _loaded = role);
      return;
    }
    _from = spot.localToGlobal(spot.size.center(Offset.zero), ancestor: stage);
    _size = spot.size.width;
    setState(() {
      _loaded = null;
      _flying = role;
    });
    await _fly.forward(from: 0);
    if (!mounted || _flying != role) return;
    setState(() => _flying = null);
    // When the plate has slid home.
    await Future<void>.delayed(const Duration(milliseconds: 190));
    if (!mounted || _loaded != role) return;
    Haptics.fire(Haptic.heavy);
    _dip.springTo(0, mass: Mass.kg15, velocity: 190);
  }

  /// The bar takes over just before the flight ends, so that the plate never
  /// stops on its way.
  void _handOver() {
    if (_fly.value < .76 || _loaded != null || _flying == null) return;
    setState(() => _loaded = _flying);
  }

  @override
  void dispose() {
    _fly.dispose();
    _dip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _loaded;
    return Stack(
      key: _stage,
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedBuilder(
              animation: _dip,
              builder: (context, bar) => Transform.translate(
                offset: Offset(0, _dip.value),
                child: bar,
              ),
              child: Barbell(
                perSide: [if (loaded != null) loaded.plate.kg.toDouble()],
                colors: [if (loaded != null) loaded.plate],
                height: _tall,
                animateIn: false,
              ),
            ),
            const V(26),
            RoleRack(
              value: widget.value,
              stays: false,
              onFloor: true,
              keys: _spots,
              onTap: _take,
            ),
          ],
        ),
        if (_flying case final role?)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FlightPainter(
                    t: _fly,
                    role: role,
                    from: _from,
                    size: _size,
                    bar: _tall,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The same plate twice, on its way to both ends of the bar.
class _FlightPainter extends CustomPainter {
  _FlightPainter({
    required this.t,
    required this.role,
    required this.from,
    required this.size,
    required this.bar,
  }) : super(repaint: t);

  final Animation<double> t;
  final Role role;
  final Offset from;
  final double size;

  /// Height of the biggest plate on the bar.
  final double bar;

  @override
  void paint(Canvas canvas, Size area) {
    final v = Curves.easeInOutCubic.transform(t.value);
    final plate = role.plate;
    final (tall, thick) = BarbellPainter.sizeOf(plate.kg.toDouble());
    final height = size + (bar * tall - size) * v;
    // From face on to edge on.
    final edge = bar * thick / (bar * tall);
    final turn = math.cos(v * math.pi / 2);
    final width = math.max(edge, turn);
    for (final right in const [true, false]) {
      final end = Offset(
        right ? area.width + bar * (.1 + thick / 2) : -bar * (.1 + thick / 2),
        bar / 2,
      );
      final lift = math.sin(v * math.pi) * 26;
      final at = Offset.lerp(from, end, v)! - Offset(0, lift);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(width, 1);
      canvas.translate(-height / 2, -height / 2);
      PlatePainter(
        plate: plate,
        detail: PlateDetail.simple,
        turn: (right ? v : -v) * .5,
      ).paint(canvas, Size.square(height));
      canvas.restore();
      if (turn > .25) _icon(canvas, at, height * .42, turn);
    }
  }

  void _icon(Canvas canvas, Offset at, double size, double turn) {
    final icon = role.icon;
    final p = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          height: 1,
          color: role.plate.onFill.withValues(
            alpha: ((turn - .25) / .5).clamp(0, 1),
          ),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(turn, 1);
    p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
    canvas.restore();
    p.dispose();
  }

  @override
  bool shouldRepaint(_FlightPainter old) => true;
}
