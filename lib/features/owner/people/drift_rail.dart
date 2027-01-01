import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Someone who stopped coming, and for how many days.
typedef Away = ({Person who, int days});

/// Who drifts away from the club. Everyone who still comes is in the plate at
/// the start of the rail. Those who stopped slide out from behind it, and the
/// longer they have been away, the further they get. Someone who comes back
/// slides home.
class DriftRail extends StatefulWidget {
  const DriftRail({
    super.key,
    required this.regulars,
    required this.away,
    required this.onTap,
  });

  /// How many still come.
  final int regulars;

  /// Longest first.
  final List<Away> away;
  final ValueChanged<Person> onTap;

  @override
  State<DriftRail> createState() => _DriftRailState();
}

class _DriftRailState extends State<DriftRail> {
  static const _plate = 84.0;
  static const _face = 44.0;

  /// The least room between two faces in a row. They may overlap a little.
  static const _shoulder = 37.0;
  static const _rail = 7.0;
  static const _mostRows = 3;
  static const _mostFaces = 15;

  /// Nobody counts as quiet before this many days.
  static const _from = 12;

  /// People who came back and are still on their way home.
  final _home = <String, Away>{};

  @override
  void didUpdateWidget(DriftRail old) {
    super.didUpdateWidget(old);
    final here = {for (final a in widget.away) a.who.id};
    _home.removeWhere((id, _) => here.contains(id));
    for (final a in old.away.take(_mostFaces)) {
      if (!here.contains(a.who.id)) _home[a.who.id] = a;
    }
  }

  /// The day at the far end of the rail.
  int get _to {
    final longest = widget.away.firstOrNull?.days ?? 0;
    return longest.clamp(25, 45);
  }

  double _x(num days, double width) {
    const start = _plate + 12 + _face / 2;
    final end = width - _face / 2;
    final share = (days - _from) / (_to - _from);
    return start + (end - start) * share.clamp(0, 1);
  }

  /// A place on the rail for everyone: as far along as they have been away, and
  /// on top of each other where it gets crowded.
  Map<String, (double x, int row)> _places(List<Away> away, double width) {
    final rows = List.generate(_mostRows, (_) => <(String, double)>[]);
    double gap(int row, double x) => rows[row].fold(
      double.infinity,
      (least, other) => math.min(least, (other.$2 - x).abs()),
    );
    for (final a in away) {
      final x = _x(a.days, width);
      var row = 0;
      while (row < _mostRows && gap(row, x) < _shoulder) {
        row++;
      }
      if (row == _mostRows) {
        row = [for (var i = 0; i < _mostRows; i++) i]
            .reduce((a, b) => gap(b, x) > gap(a, x) ? b : a);
      }
      rows[row].add((a.who.id, x));
    }
    final out = <String, (double, int)>{};
    for (final (i, row) in rows.indexed) {
      // Everyone gets some room: first from the far end back, then from the plate
      // on, so that nobody is pushed behind it.
      row.sort((a, b) => b.$2.compareTo(a.$2));
      var edge = width - _face / 2;
      final placed = <(String, double)>[];
      for (final (id, x) in row) {
        final at = math.min(x, edge);
        placed.add((id, at));
        edge = at - _shoulder;
      }
      edge = _x(_from, width);
      for (final (id, x) in placed.reversed) {
        final at = math.max(x, edge);
        out[id] = (at, i);
        edge = at + _shoulder;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final away = widget.away.take(_mostFaces).toList();
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final places = _places(away, width);
        final rows = places.values.fold(1, (n, p) => math.max(n, p.$2 + 1));
        final tall = math.max(_plate, rows * _face + 2);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: tall + _rail,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _rail,
                    child: SteelRail(),
                  ),
                  for (final (i, a) in [...away, ..._home.values].indexed)
                    _Face(
                      key: ValueKey(a.who.id),
                      away: a,
                      from: _plate / 2,
                      place: places[a.who.id],
                      bottom: _rail,
                      size: _face,
                      order: i,
                      onTap: () => widget.onTap(a.who),
                      onHome: () => setState(() => _home.remove(a.who.id)),
                    ),
                  Positioned(
                    left: 0,
                    bottom: _rail,
                    child: Semantics(
                      label: '${widget.regulars} still come',
                      excludeSemantics: true,
                      child: PlateDisc(
                        plate: k.plate,
                        size: _plate,
                        detail: PlateDetail.simple,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: FittedBox(
                            child: RollingNumber(
                              widget.regulars,
                              style: KType.figure.size(24).tint(k.plate.onFill),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const V(9),
            _Marks(
              marks: [
                (_plate / 2, 'Still come'),
                if (away.isNotEmpty)
                  for (var days = 14; days <= _to; days += 7)
                    (_x(days, width), '${days ~/ 7} weeks'),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({
    super.key,
    required this.away,
    required this.from,
    required this.place,
    required this.bottom,
    required this.size,
    required this.order,
    required this.onTap,
    required this.onHome,
  });

  final Away away;

  /// The middle of the plate everyone starts behind.
  final double from;

  /// Null for someone on the way home.
  final (double x, int row)? place;
  final double bottom;
  final double size;
  final int order;
  final VoidCallback onTap;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final to = place;
    return SpringBuilder(
      from: from,
      to: to?.$1 ?? from,
      mass: Mass.kg25,
      delay: Duration(milliseconds: 260 + 45 * order),
      onRest: to == null ? onHome : null,
      builder: (context, x, face) => SpringBuilder(
        from: 0,
        to: (to?.$2 ?? 0).toDouble(),
        mass: Mass.kg15,
        delay: Duration(milliseconds: 520 + 45 * order),
        builder: (context, row, _) => Positioned(
          left: x - size / 2,
          bottom: bottom + row * size,
          child: face!,
        ),
      ),
      child: Pressable(
        onTap: onTap,
        scale: .9,
        radius: size / 2,
        label: '${away.who.name}, last here ${away.days} days ago',
        child: PersonAvatar(look: away.who.look, size: size),
      ),
    );
  }
}

/// Words centred under places on the rail. Leaves out what does not fit.
class _Marks extends StatelessWidget {
  const _Marks({required this.marks});

  final List<(double x, String text)> marks;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(
      double.infinity,
      MediaQuery.textScalerOf(context).scale(KType.micro.fontSize ?? 12) * 1.3,
    ),
    painter: _MarksPainter(
      marks: marks,
      style: KType.micro.tint(context.k.onFloorMuted),
      scaler: MediaQuery.textScalerOf(context),
    ),
  );
}

class _MarksPainter extends CustomPainter {
  _MarksPainter({
    required this.marks,
    required this.style,
    required this.scaler,
  });

  final List<(double x, String text)> marks;
  final TextStyle style;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    var edge = double.negativeInfinity;
    for (final (x, text) in marks) {
      final p = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final room = math.max(0.0, size.width - p.width);
      final left = (x - p.width / 2).clamp(0.0, room).toDouble();
      if (left > edge) {
        p.paint(canvas, Offset(left, 0));
        edge = left + p.width + 10;
      }
      p.dispose();
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) => true;
}

/// A round steel bar to stand things on.
class SteelRail extends StatelessWidget {
  const SteelRail({super.key});

  @override
  Widget build(BuildContext context) {
    final steel = Plate.steel.fill;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3.5),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel, Colors.white, .6) ?? steel,
            steel,
            Color.lerp(steel, Colors.black, .45) ?? steel,
          ],
        ),
      ),
    );
  }
}
