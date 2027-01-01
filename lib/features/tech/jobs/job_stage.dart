import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'hanging_tag.dart';
import 'tag_faces.dart';
import 'tag_shape.dart';

/// Where jobs can be: one on the rail, the others in the list.
class JobSpots {
  final rail = GlobalKey();
  final _rows = <String, GlobalKey>{};
  final _away = <String>{};
  int _pushes = 0;

  GlobalKey rowOf(String id) => _rows.putIfAbsent(id, GlobalKey.new);

  /// The job is in the air right now. Its spot stays empty until it lands.
  bool isAway(String id) => _away.contains(id);

  /// Goes up whenever the tag on the rail gets a push.
  int get pushes => _pushes;
}

/// Carries jobs between the list and the rail. A tag that is picked up lifts
/// off the list, grows and hooks onto the rail. One that is put away folds back
/// into its new place in the list.
class JobStage extends StatefulWidget {
  const JobStage({
    super.key,
    required this.job,
    required this.listed,
    required this.reporterOf,
    required this.builder,
  });

  /// The job on the rail.
  final Ticket? job;
  final List<Ticket> listed;
  final Person Function(Ticket job) reporterOf;
  final Widget Function(BuildContext context, JobSpots spots) builder;

  @override
  State<JobStage> createState() => _JobStageState();
}

class _JobStageState extends State<JobStage> with TickerProviderStateMixin {
  final _spots = JobSpots();
  final List<_Flight> _flights = [];

  @override
  void didUpdateWidget(JobStage old) {
    super.didUpdateWidget(old);
    final before = old.job;
    final after = widget.job;
    if (before?.id == after?.id) {
      if (before?.status != after?.status) _spots._pushes++;
      return;
    }
    if (Motion.reduced(context)) return;
    // The render tree still shows the old arrangement.
    final rail = _tagRect();
    final put = _find(widget.listed, before?.id);
    if (before != null && put != null) {
      _fly(hanging: before, lying: put, from: rail, up: false);
    }
    if (after != null) {
      final was = _find(old.listed, after.id);
      _fly(
        hanging: after,
        lying: was,
        from: was == null ? _above(rail) : _rectOf(_spots._rows[after.id]),
        up: true,
      );
    }
  }

  static Ticket? _find(List<Ticket> jobs, String? id) {
    for (final t in jobs) {
      if (t.id == id) return t;
    }
    return null;
  }

  Rect? _above(Rect? r) => r?.translate(0, -r.bottom - 40);

  /// The box of [key] in the coordinates of this stage.
  Rect? _rectOf(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    final stage = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (stage is! RenderBox || !stage.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: stage) & box.size;
  }

  /// The tag on the rail at rest, however it swings right now.
  Rect? _tagRect() {
    final r = _rectOf(_spots.rail);
    if (r == null) return null;
    final gutter = KScreen.pagePadding(context);
    return Rect.fromLTRB(
      r.left + gutter.left,
      r.top + WorkshopRail.drop,
      r.right - gutter.right,
      r.bottom,
    );
  }

  void _fly({
    required Ticket hanging,
    required Ticket? lying,
    required Rect? from,
    required bool up,
  }) {
    final id = hanging.id;
    final again = _flights.where((f) => f.id == id).firstOrNull;
    final start = again?.rect ?? from;
    if (again != null) _drop(again);
    if (start == null) return;
    final flight = _Flight(
      hanging: hanging,
      lying: lying,
      from: start,
      up: up,
      way: AnimationController.unbounded(vsync: this, value: 0),
    );
    flight.way.addListener(() {
      if (flight.way.value >= .995) _land(flight);
    });
    _spots._away.add(id);
    _flights.add(flight);
    flight.way.springTo(1, mass: up ? Mass.kg25 : Mass.kg15);
  }

  void _land(_Flight flight) {
    if (!mounted || !_flights.contains(flight)) return;
    setState(() {
      _drop(flight);
      if (flight.up) _spots._pushes++;
    });
    Haptics.fire(flight.up ? Haptic.medium : Haptic.light);
  }

  void _drop(_Flight flight) {
    _flights.remove(flight);
    _spots._away.remove(flight.id);
    flight.way.stop();
    // It may be telling its listeners right now.
    WidgetsBinding.instance.addPostFrameCallback((_) => flight.way.dispose());
  }

  @override
  void dispose() {
    for (final f in _flights) {
      f.way.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.builder(context, _spots),
      for (final f in _flights)
        AnimatedBuilder(
          key: ObjectKey(f),
          animation: f.way,
          builder: (context, child) {
            final to = f.up ? _tagRect() : _rectOf(_spots._rows[f.id]);
            f.to = to ?? f.to ?? f.from;
            return _InTheAir(flight: f, reporter: widget.reporterOf(f.hanging));
          },
        ),
    ],
  );
}

class _Flight {
  _Flight({
    required this.hanging,
    required this.lying,
    required this.from,
    required this.up,
    required this.way,
  });

  /// The job as it reads on the rail.
  final Ticket hanging;

  /// The job as it reads in the list. Null for a new one, which falls onto the
  /// rail from above.
  final Ticket? lying;
  final Rect from;

  /// To the rail, or back to the list.
  final bool up;

  /// 0 at the start, 1 on arrival.
  final AnimationController way;
  Rect? to;

  String get id => hanging.id;

  Rect get rect => Rect.lerp(from, to ?? from, way.value)!;

  double get hang {
    if (lying == null) return 1;
    final t = way.value.clamp(0.0, 1.0);
    return up ? t : 1 - t;
  }
}

class _InTheAir extends StatelessWidget {
  const _InTheAir({required this.flight, required this.reporter});

  final _Flight flight;
  final Person reporter;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final f = flight;
    final rect = f.rect;
    final hang = f.hang;
    final rowWidth = (f.up ? f.from : f.to ?? f.from).width;
    final tagWidth = (f.up ? f.to ?? f.from : f.from).width;

    Widget face(Widget child, double width, double visible) => Positioned(
      left: 0,
      top: 0,
      width: width,
      child: Opacity(
        opacity: visible.clamp(0, 1),
        child: Transform.scale(
          scale: rect.width / math.max(1, width),
          alignment: Alignment.topLeft,
          child: child,
        ),
      ),
    );

    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Material(
            type: MaterialType.transparency,
            child: CustomPaint(
              painter: TagPainter(
                hang: hang,
                // The colour of the rail catches on early and lets go late.
                color: Color.lerp(
                  k.surface,
                  k.accent,
                  Curves.easeOutCubic.transform(hang),
                )!,
                end: f.lying == null ? null : JobTag.endOf(f.lying!, k),
                lift: .25 + .75 * math.sin(math.pi * f.way.value.clamp(0, 1)),
              ),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  if (f.lying case final job?)
                    face(RowFace(job: job), rowWidth, 1 - hang / .35),
                  face(
                    TagFace(job: f.hanging, reporter: reporter, rollIn: false),
                    tagWidth,
                    (hang - .3) / .5,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
