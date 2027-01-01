import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../domain/look.dart';
import '../plate/cutlery.dart';
import '../plate/porcelain.dart';
import 'seat.dart';

/// Someone who can sit at the table. [label] is for screen readers.
typedef Guest = ({String id, AvatarLook look, String label});

/// A dinner plate with clients around it, waiting for a look at their food.
///
/// The one at the front, closest to you, is who the table suggests. Spin it like
/// a lazy Susan to choose someone else. Whoever is done gets up, and the others
/// walk around the rim to close the gap. An empty table has its cutlery laid
/// together: finished.
class ClientTable extends StatefulWidget {
  const ClientTable({
    super.key,
    required this.guests,
    required this.done,
    required this.front,
    required this.onOpen,
    required this.size,
  });

  /// In the order they should be served.
  final List<Guest> guests;

  /// Share of the work that is behind you, 0 to 1. Fills the rim.
  final double done;

  /// Set to whoever sits at the front, or null when the table is empty.
  final ValueNotifier<String?> front;
  final ValueChanged<String> onOpen;

  /// Everything included: plate and portraits.
  final double size;

  @override
  State<ClientTable> createState() => _ClientTableState();
}

class _ClientTableState extends State<ClientTable>
    with TickerProviderStateMixin {
  /// More than this don't fit around a plate. The rest wait for a chair.
  static const _chairs = 14;

  /// How far the table is turned, in radians.
  late final _turn = AnimationController.unbounded(vsync: this, value: 0)
    ..addListener(_report);

  /// How full the rim is.
  late final _rim = AnimationController.unbounded(vsync: this, value: 0);

  /// Fork, then knife: 0 is off the table, 1 is laid on the plate.
  late final _fork = AnimationController.unbounded(vsync: this, value: 0);
  late final _knife = AnimationController.unbounded(vsync: this, value: 0);

  /// Clockwise, beginning with who was at the front when they sat down.
  List<Seat> _seats = const [];

  /// [_turn] at that moment.
  double _rest = 0;
  int _count = 0;
  bool _open = false;
  bool _stale = false;
  final _timers = <Timer>{};
  Offset _finger = Offset.zero;

  List<Seat> get _seated => [
    for (final s in _seats)
      if (!s.leaving) s,
  ];
  bool get _still => Motion.reduced(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inView = TickerMode.valuesOf(context).enabled;
    if (!_open) {
      if (!inView) return;
      _open = true;
      _sitDown();
    } else if (inView && _stale) {
      // Back from another screen: first arrive, then see who gets up.
      _stale = false;
      _later(_still ? 0 : 430, _update);
    }
  }

  @override
  void didUpdateWidget(ClientTable old) {
    super.didUpdateWidget(old);
    if (!_open) return;
    if (TickerMode.valuesOf(context).enabled && !_stale) {
      _update();
    } else {
      _stale = true;
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    for (final s in _seats) {
      s.dispose();
    }
    _turn.dispose();
    _rim.dispose();
    _fork.dispose();
    _knife.dispose();
    super.dispose();
  }

  void _later(int ms, VoidCallback run) {
    late final Timer timer;
    timer = Timer(Duration(milliseconds: ms), () {
      _timers.remove(timer);
      if (mounted) run();
    });
    _timers.add(timer);
  }

  /// Everyone comes to the table while it turns into place.
  void _sitDown() {
    final guests = widget.guests.take(_chairs).toList();
    _count = widget.guests.length;
    _seats = [
      for (final (i, g) in guests.indexed)
        Seat(g, this, angle: _chair(i, guests.length), away: _still ? 0 : 1),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.front.value = guests.firstOrNull?.id;
    });
    if (_still) {
      _rim.value = widget.done;
      if (guests.isEmpty) _layCutlery();
      return;
    }
    _rim.springTo(widget.done, mass: Mass.kg25);
    if (guests.isEmpty) {
      _later(260, _layCutlery);
      return;
    }
    _turn.value = -1.25;
    _turn.springTo(0, mass: Mass.kg25);
    for (final (i, seat) in _seats.indexed) {
      _later(90 + 45 * i, () => seat.away.springTo(0, mass: Mass.kg15));
    }
  }

  static double _chair(int i, int of) =>
      Seat.front + i * 2 * math.pi / math.max(1, of);

  /// Brings the table in line with the guest list.
  void _update() {
    final coming = {for (final g in widget.guests.take(_chairs)) g.id: g};
    final gone = <Seat>[];
    for (final seat in _seats) {
      final guest = coming.remove(seat.guest.id);
      if (guest == null) {
        if (!seat.leaving) gone.add(seat);
      } else {
        seat.guest = guest;
        if (seat.leaving) seat.comeBack(still: _still);
      }
    }
    for (final seat in gone) {
      seat.leave();
    }
    _still
        ? _rim.value = widget.done
        : _rim.springTo(widget.done, mass: Mass.kg25);
    if (gone.isEmpty && coming.isEmpty) {
      if (_count != widget.guests.length) {
        setState(() => _count = widget.guests.length);
      } else {
        setState(() {});
      }
      return;
    }
    setState(() {
      _count = widget.guests.length;
      if (coming.isNotEmpty) {
        _fork.value = 0;
        _knife.value = 0;
      }
      _seats = [
        ..._seats,
        for (final g in coming.values)
          // They take the chair before the one at the front.
          Seat(g, this, angle: Seat.front - _turn.value - .5, away: 1),
      ];
    });
    if (gone.isEmpty || _still) return _closeUp(gone);
    // First you see who it is, then they go, then the others move up.
    _later(380, () {
      for (final seat in gone) {
        seat.away.springTo(1, mass: Mass.kg15);
      }
      _later(120, () => _closeUp(gone));
    });
  }

  /// Spreads everyone who is left around the plate.
  void _closeUp(List<Seat> gone) {
    final everyone = _seated;
    _turn.stop();
    _rest = _turn.value;
    final front = widget.front.value;
    // Whoever is at the front stays there. After them, the next one moves up.
    var first = everyone.indexWhere((s) => s.guest.id == front);
    if (first < 0) {
      final was = _seats.indexWhere((s) => s.guest.id == front);
      first = was < 0
          ? 0
          : math.max(0, everyone.indexWhere((s) => _seats.indexOf(s) > was));
    }
    final order = [
      for (var i = 0; i < everyone.length; i++)
        everyone[(first + i) % everyone.length],
    ];
    for (final (i, seat) in order.indexed) {
      seat.moveTo(_chair(i, order.length) - _rest, still: _still);
      if (seat.away.value != 0) {
        _still ? seat.away.value = 0 : seat.away.springTo(0, mass: Mass.kg15);
      }
    }
    setState(() => _seats = [...order, ..._seats.where((s) => s.leaving)]);
    widget.front.value = order.firstOrNull?.guest.id;
    if (order.isEmpty) {
      _later(_still ? 0 : 300, () {
        _layCutlery();
        if (gone.isNotEmpty && mounted) {
          _later(360, () => ChalkLayer.clapFrom(context));
        }
      });
    }
    _later(_still ? 0 : 900, _clearAway);
  }

  /// Drops the chairs of people who have left.
  void _clearAway() {
    final left = [
      for (final s in _seats)
        if (s.leaving) s,
    ];
    if (left.isEmpty) return;
    setState(() => _seats = _seated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final s in left) {
        s.dispose();
      }
    });
  }

  void _layCutlery() {
    if (_still) {
      _fork.value = 1;
      _knife.value = 1;
      return;
    }
    _fork.springTo(1, mass: Mass.kg25);
    _later(110, () => _knife.springTo(1, mass: Mass.kg25));
  }

  // Spinning ------------------------------------------------------------------

  double get _step => 2 * math.pi / math.max(1, _seated.length);

  /// Tells the page who came to the front.
  void _report() {
    final n = _seated.length;
    if (n == 0 || !_open) return;
    final steps = ((_turn.value - _rest) / _step).round();
    final id = _seats[(-steps) % n].guest.id;
    if (id == widget.front.value || widget.front.value == null) return;
    Haptics.fire(Haptic.select);
    widget.front.value = id;
  }

  /// A finger's place, from the middle of the plate. Close to the middle it
  /// counts as on the rim, or a small move would throw the table around.
  Offset _arm(Offset local) {
    final from = local - Offset(widget.size / 2, widget.size / 2);
    final least = widget.size * .3;
    return from.distance >= least
        ? from
        : from.distance < 1
        ? Offset(0, least)
        : from / from.distance * least;
  }

  static double _spinOf(Offset arm, Offset by) =>
      (arm.dx * by.dy - arm.dy * by.dx) / arm.distanceSquared;

  void _grab(DragStartDetails d) {
    _turn.stop();
    _finger = d.localPosition;
  }

  void _spin(DragUpdateDetails d) {
    final by = d.localPosition - _finger;
    _turn.value += _spinOf(_arm(_finger), by);
    _finger = d.localPosition;
  }

  void _letGo(DragEndDetails d) {
    final speed = _spinOf(_arm(_finger), d.velocity.pixelsPerSecond);
    final coast = FrictionSimulation(.06, _turn.value, speed).finalX;
    final to = _rest + ((coast - _rest) / _step).round() * _step;
    _still
        ? _turn.value = to
        : _turn.springTo(to, mass: Mass.kg25, velocity: speed);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final size = widget.size;
    final n = math.max(1, _seated.length);
    // Six people sit well around a plate. More of them move closer together.
    final big = size * .205;
    final plate = size / 2 - big * .62;
    final small = math.min(
      big * .8,
      2 * math.pi * (plate + big * .12) / n * .86,
    );
    final table = TableLayout(
      seats: _seats,
      turn: _turn,
      plate: plate,
      big: big,
      small: small,
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: _count == 0 ? 'Nobody left to review' : '$_count to review',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: _seated.length < 2 ? null : _grab,
        onHorizontalDragUpdate: _seated.length < 2 ? null : _spin,
        onHorizontalDragEnd: _seated.length < 2 ? null : _letGo,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _TablePainter(table: table, rim: _rim, k: k),
                  ),
                ),
              ),
              _middle(context, plate),
              _cutlery(plate, knife: false),
              _cutlery(plate, knife: true),
              Flow(
                delegate: table,
                // People come from beyond the table, and go back there.
                clipBehavior: Clip.none,
                children: [
                  for (final seat in _seats)
                    _SeatedGuest(
                      key: ValueKey(seat),
                      seat: seat,
                      size: big,
                      onOpen: () => widget.onOpen(seat.guest.id),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _middle(BuildContext context, double plate) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: _count == 0 ? 0 : 1,
        duration: Motion.base,
        child: SizedBox(
          width: plate * 1.15,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RollingNumber(
                  _count,
                  style: KType.hero.size(plate * .62).tint(Plate.white.onFill),
                  mass: Mass.kg25,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'to review',
                  style: KType.label.tint(Plate.steel.inkOnLight),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  /// The fork and the knife arrive from their side and lie down together.
  Widget _cutlery(double plate, {required bool knife}) {
    final length = plate * 1.42;
    final side = knife ? 1.0 : -1.0;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: knife ? _knife : _fork,
        builder: (context, child) {
          final v = (knife ? _knife : _fork).value;
          final off = 1 - v;
          return Opacity(
            opacity: (v * 2).clamp(0, 1),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..translateByDouble(side * plate * .9 * off, 0, 0, 1)
                ..rotateZ(-.9 * v)
                ..translateByDouble(side * plate * .125, 0, 0, 1),
              child: child,
            ),
          );
        },
        child: CustomPaint(
          size: Size(length * CutleryPainter.slim, length),
          painter: CutleryPainter(knife: knife),
        ),
      ),
    );
  }
}

/// A portrait on its chair. Turns into a tick when its food has been seen.
class _SeatedGuest extends StatelessWidget {
  const _SeatedGuest({
    super.key,
    required this.seat,
    required this.size,
    required this.onOpen,
  });

  final Seat seat;
  final double size;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final guest = seat.guest;
    return Pressable(
      onTap: seat.leaving ? null : onOpen,
      label: guest.label,
      scale: .9,
      radius: size / 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          HeroMode(
            enabled: !seat.leaving && TickerMode.valuesOf(context).enabled,
            child: Hero(
              tag: 'table-${guest.id}',
              child: PersonAvatar(look: guest.look, size: size),
            ),
          ),
          Positioned(
            right: -size * .06,
            bottom: -size * .04,
            child: SpringBuilder(
              to: seat.leaving ? 1 : 0,
              mass: Mass.kg5,
              builder: (context, v, child) =>
                  Transform.scale(scale: math.max(0, v), child: child),
              child: PlateMark(icon: Ph.check, size: size * .46),
            ),
          ),
        ],
      ),
    );
  }
}

/// The plate, what has been done on its rim, and a place for every guest.
class _TablePainter extends CustomPainter {
  _TablePainter({required this.table, required this.rim, required this.k})
    : super(repaint: Listenable.merge([table.moves, rim]));

  final TableLayout table;
  final Animation<double> rim;
  final KPalette k;

  @override
  void paint(Canvas canvas, Size size) {
    final r = table.plate;
    final c = size.center(Offset.zero);
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      // Its weight on the floor.
      ..drawCircle(
        Offset(0, r * .05),
        r * 1.006,
        Paint()..color = Colors.black.withValues(alpha: .34),
      );
    paintPorcelain(canvas, r);

    final mid = r * .85;
    final band = r * .1;
    final full = Rect.fromCircle(center: Offset.zero, radius: mid);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band
      ..color = bareRim;
    canvas.drawOval(full, line);
    final done = rim.value.clamp(0.0, 1.0);
    if (done > .002) {
      canvas.drawArc(
        full,
        -math.pi / 2,
        done * 2 * math.pi,
        false,
        line
          ..color = k.accent
          ..strokeCap = done > .995 ? StrokeCap.butt : StrokeCap.round,
      );
    }
    // Small marks turn with the table, so you see it spin.
    final mark = Paint()..color = Plate.white.onFill.withValues(alpha: .2);
    for (var i = 0; i < 36; i++) {
      final at = table.turn.value + i * math.pi / 18;
      canvas.drawCircle(
        Offset.fromDirection(at, r * .745),
        i % 3 == 0 ? r * .0125 : r * .008,
        mark,
      );
    }
    canvas.restore();

    for (final s in table.seats) {
      final (:at, :scale, :near) = table.spotOf(s, size);
      final here = (1 - s.away.value).clamp(0.0, 1.0);
      final radius = table.big / 2 * scale;
      canvas.drawCircle(
        at,
        radius + 4,
        Paint()
          ..color = Color.lerp(
            k.floor,
            k.floorAccent,
            Curves.easeIn.transform(near),
          )!.withValues(alpha: here),
      );
    }
  }

  @override
  bool shouldRepaint(_TablePainter old) =>
      old.k != k ||
      old.table.plate != table.plate ||
      !listEquals(old.table.seats, table.seats);
}
