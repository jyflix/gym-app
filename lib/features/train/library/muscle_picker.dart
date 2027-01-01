import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/body_map.dart';
import '../../../data/data.dart';

/// The athlete you pick a muscle on, front and back.
///
/// Once a muscle is picked, the body zooms in on it until it fits into a chip.
/// Tap the chip and the body grows back.
class MusclePicker extends StatefulWidget {
  const MusclePicker({
    super.key,
    required this.muscle,
    required this.open,
    required this.onPick,
    required this.onReopen,
  });

  final Muscle? muscle;

  /// Shows the whole body. Otherwise only the chip.
  final bool open;
  final ValueChanged<Muscle> onPick;
  final VoidCallback onReopen;

  @override
  State<MusclePicker> createState() => _MusclePickerState();
}

class _MusclePickerState extends State<MusclePicker> {
  static const _chip = 52.0;
  static const _lens = 20.0;
  static const _lensAt = Offset(26, 26);

  /// What is in the chip, and the side of the body it comes from. While the
  /// body grows back, the chip stays as it was.
  late Muscle? _muscle = widget.muscle;
  late BodySide _side = _sideOf(_muscle);

  @override
  void didUpdateWidget(MusclePicker old) {
    super.didUpdateWidget(old);
    if (widget.open) return;
    _muscle = widget.muscle;
    if (_muscle == null || !_side.muscles.contains(_muscle)) {
      _side = _sideOf(_muscle);
    }
  }

  void _pick(BodySide side, Muscle muscle) {
    _side = side;
    widget.onPick(muscle);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final open = widget.open;
    final tall = (MediaQuery.sizeOf(context).height * .36)
        .clamp(216.0, 330.0)
        .roundToDouble();
    final wide = tall * .414;
    final heat = {if (!open) ?widget.muscle: 1.0};
    final hint = MediaQuery.textScalerOf(context).scale(34).roundToDouble();
    final pixels = MediaQuery.devicePixelRatioOf(context);

    Widget body(BodySide side) => IgnorePointer(
      ignoring: !open,
      child: ExcludeSemantics(
        excluding: !open,
        child: SizedBox(
          width: wide,
          height: tall,
          child: BodyMap(
            heat: heat,
            side: side,
            height: tall,
            onFloor: true,
            onTap: (m) => _pick(side, m),
          ),
        ),
      ),
    );
    final bodies = {for (final s in BodySide.values) s: body(s)};

    return LayoutBuilder(
      builder: (context, box) {
        final room = Size(box.maxWidth, tall + hint);
        return SpringBuilder(
          to: open ? 0 : 1,
          mass: Mass.kg15,
          builder: (context, v, _) {
            final t = v.clamp(0.0, 1.0);
            Widget placed(BodySide side) => Positioned.fill(
              key: ValueKey(side),
              child: _Zoom(
                t: t,
                chosen: side == _side,
                room: room,
                home: Offset(
                  room.width / 2 +
                      (wide / 2 + 14) * (side == BodySide.front ? -1 : 1),
                  tall / 2,
                ),
                size: Size(wide, tall),
                focus: _levelOf(_muscle),
                lens: Rect.fromCircle(center: _lensAt, radius: _lens),
                child: bodies[side]!,
              ),
            );
            final height = math.max(_chip, lerpDouble(room.height, _chip, v)!);
            return SizedBox(
              // On whole pixels, or the floor shines through below it.
              height: (height * pixels).roundToDouble() / pixels,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: _chip,
                    child: Opacity(
                      opacity: ((t - .45) / .55).clamp(0, 1),
                      child: IgnorePointer(
                        ignoring: open,
                        child: ExcludeSemantics(
                          excluding: open,
                          child: _MuscleChip(
                            label: _muscle?.label ?? 'Any muscle',
                            picked: _muscle != null,
                            slide: 1 - t,
                            onTap: widget.onReopen,
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final side in BodySide.values)
                    if (side != _side) placed(side),
                  placed(_side),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: tall + 10,
                    child: Opacity(
                      opacity: (1 - t * 3).clamp(0, 1),
                      child: Text(
                        'Tap the muscle you want to train',
                        textAlign: TextAlign.center,
                        style: KType.caption.tint(k.onFloorMuted),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Moves one body between its place on the floor and the chip's round window.
class _Zoom extends StatelessWidget {
  const _Zoom({
    required this.t,
    required this.chosen,
    required this.room,
    required this.home,
    required this.size,
    required this.focus,
    required this.lens,
    required this.child,
  });

  /// 0 is the whole body, 1 is the chip.
  final double t;

  /// The body that goes into the chip. The other one only steps back.
  final bool chosen;
  final Size room;

  /// Its middle when it stands on the floor.
  final Offset home;
  final Size size;

  /// Height of the muscle, from 0 at the head to 1 at the feet.
  final double focus;
  final Rect lens;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final muscle = home.translate(0, (focus - .5) * size.height);
    final at = chosen ? Offset.lerp(muscle, lens.center, t)! : muscle;
    final zoom = chosen
        ? math.pow(lens.width * 1.06 / size.width, t).toDouble()
        : 1 - .12 * t;
    return Opacity(
      opacity: chosen ? 1 : (1 - t * 2.6).clamp(0, 1),
      child: ClipRRect(
        clipper: _Window(chosen ? t : 0, Offset.zero & room, lens),
        clipBehavior: chosen && t > 0 ? Clip.antiAlias : Clip.none,
        child: Transform(
          transform: Matrix4.identity()
            ..translateByDouble(at.dx, at.dy, 0, 1)
            ..scaleByDouble(zoom, zoom, 1, 1)
            ..translateByDouble(-muscle.dx, -muscle.dy, 0, 1),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: home.dx - size.width / 2,
                top: home.dy - size.height / 2,
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The frame that closes in on the muscle.
class _Window extends CustomClipper<RRect> {
  const _Window(this.t, this.whole, this.lens);

  final double t;
  final Rect whole;
  final Rect lens;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    Rect.lerp(whole, lens, t)!,
    Radius.circular(lens.width / 2),
  );

  @override
  bool shouldReclip(_Window old) =>
      old.t != t || old.whole != whole || old.lens != lens;
}

/// What the body turns into. Leaves room for the round window on the left.
class _MuscleChip extends StatelessWidget {
  const _MuscleChip({
    required this.label,
    required this.picked,
    required this.slide,
    required this.onTap,
  });

  final String label;
  final bool picked;

  /// How far the label still is behind the body, 0 to 1.
  final double slide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Align(
      alignment: Alignment.centerLeft,
      child: Pressable(
        onTap: onTap,
        label: picked ? '$label. Show all muscles' : 'Pick a muscle',
        haptic: Haptic.select,
        scale: .96,
        radius: 26,
        child: Container(
          height: double.infinity,
          padding: const EdgeInsets.only(left: 56, right: 18),
          decoration: BoxDecoration(
            color: k.floorRaised,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Transform.translate(
                  offset: Offset(-22 * slide, 0),
                  child: Text(
                    label,
                    style: KType.heading.tint(k.onFloor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const H(10),
              Icon(
                picked ? Ph.x : Ph.caretDown,
                size: 15,
                color: k.onFloorMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The side that shows [muscle] best.
BodySide _sideOf(Muscle? muscle) => switch (muscle) {
  Muscle.triceps ||
  Muscle.traps ||
  Muscle.lats ||
  Muscle.lowerBack ||
  Muscle.glutes ||
  Muscle.hamstrings ||
  Muscle.calves => BodySide.back,
  _ => BodySide.front,
};

/// How far down the body a muscle is, 0 to 1.
double _levelOf(Muscle? muscle) => switch (muscle) {
  Muscle.traps => .23,
  Muscle.shoulders => .25,
  Muscle.chest => .27,
  Muscle.triceps => .34,
  Muscle.biceps || Muscle.lats => .36,
  Muscle.abs || Muscle.obliques => .41,
  Muscle.forearms => .42,
  Muscle.lowerBack => .46,
  Muscle.glutes => .54,
  Muscle.quads => .6,
  Muscle.hamstrings => .67,
  Muscle.calves => .82,
  null => .3,
};
