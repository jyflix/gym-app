import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'notice_preview.dart';

/// The message above the plates of the people it can go to. Tick a plate and it
/// lights up. When the message is sent, a paper plane leaves for every one of
/// them, and they light up as it lands.
class DeliveryStage extends StatefulWidget {
  const DeliveryStage({
    super.key,
    required this.title,
    required this.body,
    required this.pinned,
    required this.roles,
    required this.chosen,
    required this.onTap,
  });

  final String title;
  final String body;
  final bool pinned;
  final List<Role> roles;
  final Set<Role> chosen;
  final ValueChanged<Role> onTap;

  @override
  State<DeliveryStage> createState() => DeliveryStageState();
}

class DeliveryStageState extends State<DeliveryStage>
    with SingleTickerProviderStateMixin {
  static const _plate = 46.0;

  /// Seconds.
  static const _first = .12;
  static const _between = .15;
  static const _flight = .58;
  static const _after = .85;

  late final AnimationController _c = AnimationController(vsync: this);
  final _card = GlobalKey();
  final _plates = <Role, GlobalKey>{
    for (final r in Role.values) r: GlobalKey(),
  };

  /// Who is being sent to right now, in order, with where their plate is.
  List<(Role, Offset)> _to = const [];
  Offset _from = Offset.zero;

  /// Goes up with every message that left, so the next one comes in fresh.
  int _sent = 0;

  double get _length => _first + _between * (_to.length - 1) + _flight + _after;
  double get _clock => _c.value * _length;
  double _landsAt(int i) => _first + _between * i + _flight;

  /// Plays the delivery to everyone who is ticked. Done when the last plane has
  /// landed and the message is gone.
  Future<void> deliver() async {
    if (Motion.reduced(context) || _c.isAnimating) return;
    final from = _middle(_card);
    final to = [
      for (final r in widget.roles)
        if (widget.chosen.contains(r))
          if (_middle(_plates[r]) case final at?) (r, at),
    ];
    if (from == null || to.isEmpty) return;
    setState(() {
      _from = from;
      _to = to;
    });
    _c.duration = Duration(milliseconds: (_length * 1000).round());
    try {
      await _c.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    setState(() {
      _to = const [];
      _sent++;
    });
  }

  Offset? _middle(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    final mine = context.findRenderObject();
    if (box is! RenderBox || mine is! RenderBox || !box.hasSize) return null;
    return mine.globalToLocal(box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sending = _to.isNotEmpty;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: KScreen.pagePadding(context),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, card) {
                  // The message follows its copies out.
                  final gone = !sending
                      ? 0.0
                      : Curves.easeInCubic.transform(
                          ((_clock - _landsAt(_to.length - 1) - .2) / .34)
                              .clamp(0, 1),
                        );
                  return Opacity(
                    opacity: 1 - gone,
                    child: Transform.translate(
                      offset: Offset(0, -44 * gone),
                      child: card,
                    ),
                  );
                },
                child: SpringBuilder(
                  key: ValueKey(_sent),
                  from: _sent == 0 ? 1 : 0,
                  to: 1,
                  mass: Mass.kg15,
                  builder: (context, v, card) => Opacity(
                    opacity: v.clamp(0, 1),
                    child: Transform.translate(
                      offset: Offset(0, 30 * (1 - v)),
                      child: card,
                    ),
                  ),
                  child: NoticePreview(
                    key: _card,
                    title: widget.title,
                    body: widget.body,
                    pinned: widget.pinned,
                    role:
                        widget.roles
                            .where(widget.chosen.contains)
                            .firstOrNull ??
                        Role.member,
                  ),
                ),
              ),
            ),
            const V(26),
            _rail(),
          ],
        ),
        if (sending)
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _PlanesPainter(
                    _c,
                    planes: [
                      for (final (i, (role, at)) in _to.indexed)
                        (
                          color: role.plate == Plate.white
                              ? Plate.steel.fill
                              : role.plate.fill,
                          to: at,
                          flown: () =>
                              (_clock - _first - _between * i) / _flight,
                        ),
                    ],
                    from: _from,
                    outline: context.k.onFloor,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _rail() => Stack(
    clipBehavior: Clip.none,
    children: [
      const Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: SteelRail(height: 7),
      ),
      Padding(
        padding: KScreen.pagePadding(context).copyWith(bottom: 6),
        child: Row(
          children: [
            for (final role in widget.roles)
              Expanded(
                child: _RolePlate(
                  key: ValueKey(role),
                  role: role,
                  size: _plate,
                  plateKey: _plates[role]!,
                  on: widget.chosen.contains(role),
                  clock: _c,
                  landed: () {
                    final i = _to.indexWhere((t) => t.$1 == role);
                    return i < 0 ? null : _clock - _landsAt(i);
                  },
                  onTap: () {
                    if (_to.isEmpty) widget.onTap(role);
                  },
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

typedef _Plane = ({Color color, Offset to, double Function() flown});

/// Paper planes that climb out of the message, turn over and dive for their
/// plate. Each has the colour of the plate it is for, and leaves a trail.
class _PlanesPainter extends CustomPainter {
  _PlanesPainter(
    Listenable clock, {
    required this.planes,
    required this.from,
    required this.outline,
  }) : super(repaint: clock);

  final List<_Plane> planes;
  final Offset from;

  /// Keeps a plane visible on the floor and on the message.
  final Color outline;

  /// The sheet of paper, pointing right.
  static final _wing = Path()
    ..moveTo(17, 0)
    ..lineTo(-13, -12)
    ..lineTo(-8, 0)
    ..lineTo(-13, 12)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in planes) {
      final t = p.flown();
      if (t <= 0 || t >= 1) continue;
      final side = (p.to.dx - from.dx).sign;
      final a = from + Offset(side * 6, -4);
      final b = Offset(from.dx + (p.to.dx - from.dx) * .5, from.dy - 118);
      Offset at(double e) =>
          a * ((1 - e) * (1 - e)) + b * (2 * e * (1 - e)) + p.to * (e * e);
      final e = Curves.easeInOutSine.transform(t);

      final dot = Paint();
      for (var i = 1; i <= 7; i++) {
        final back = e - i * .055;
        if (back <= 0) break;
        final fade = 1 - i / 8;
        canvas
          ..drawCircle(
            at(back),
            2.9 * fade + .8,
            dot..color = outline.withValues(alpha: fade),
          )
          ..drawCircle(
            at(back),
            2 * fade + .4,
            dot..color = p.color.withValues(alpha: fade),
          );
      }

      final way = (b - a) * (2 * (1 - e)) + (p.to - b) * (2 * e);
      canvas
        ..save()
        ..translate(at(e).dx, at(e).dy)
        ..rotate(way.direction)
        ..scale((t * 6).clamp(0, 1) * (.84 + .36 * math.sin(math.pi * e)))
        ..drawPath(
          _wing,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.5
            ..strokeJoin = StrokeJoin.round
            ..color = outline,
        )
        ..drawPath(_wing, Paint()..color = p.color)
        // The fold in the middle.
        ..drawLine(
          const Offset(-8, 0),
          const Offset(13, 0),
          Paint()
            ..strokeWidth = 1.6
            ..color = Color.lerp(p.color, Colors.black, .35)!,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PlanesPainter old) => true;
}

/// A role to send to. Lit when it is ticked. While the message is on its way it
/// waits in the dark until its plane has landed.
class _RolePlate extends StatelessWidget {
  const _RolePlate({
    super.key,
    required this.role,
    required this.size,
    required this.plateKey,
    required this.on,
    required this.clock,
    required this.landed,
    required this.onTap,
  });

  final Role role;
  final double size;
  final GlobalKey plateKey;
  final bool on;
  final Animation<double> clock;

  /// Seconds since its plane landed. Null when none is coming.
  final double? Function() landed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      selected: on,
      haptic: Haptic.select,
      scale: .9,
      radius: size / 2,
      label: role.label,
      child: Padding(
        // A bigger target than the plate itself.
        padding: const EdgeInsets.only(top: 10),
        child: Center(
          heightFactor: 1,
          child: SpringBuilder(
            to: on ? 1 : 0,
            mass: Mass.kg5,
            builder: (context, v, icon) => AnimatedBuilder(
              animation: clock,
              builder: (context, icon) {
                final since = landed();
                final waiting = since != null && since < 0;
                final hit = since == null || since < 0
                    ? 0.0
                    : (1 - since / .5).clamp(0.0, 1.0);
                final lit = waiting ? .34 : .3 + .7 * v.clamp(0, 1);
                final scale = .8 + .2 * v;
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    if (hit > 0)
                      Positioned.fill(
                        child: Transform.scale(
                          scale: 1 + .75 * (1 - hit),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                width: 3,
                                color: role.plate.inkOnDark.withValues(
                                  alpha: hit,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(
                        0,
                        // A hop when it is ticked, a dip when a plane lands.
                        -11 * math.sin(math.pi * v.clamp(0, 1)) * (on ? 1 : 0) +
                            4 * math.sin(math.pi * hit),
                      ),
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.bottomCenter,
                        child: Opacity(
                          opacity: lit.clamp(0, 1),
                          child: PlateDisc(
                            key: plateKey,
                            plate: role.plate,
                            size: size,
                            detail: PlateDetail.simple,
                            turn: v * .5,
                            child: icon,
                          ),
                        ),
                      ),
                    ),
                    if (since != null && since >= 0)
                      Positioned(
                        right: -3,
                        top: -3,
                        child: Transform.scale(
                          scale: Mass.kg1.at(since),
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: k.onFloor,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Ph.check, size: 12, color: k.floor),
                          ),
                        ),
                      ),
                  ],
                );
              },
              child: icon,
            ),
            child: Icon(role.icon, size: 20, color: role.plate.onFill),
          ),
        ),
      ),
    );
  }
}
