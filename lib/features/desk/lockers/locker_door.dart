import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'locker_painter.dart';

/// One locker in the wall. Free ones are shut, used ones stand open enough to
/// see whose it is, and the one you tap swings wide open.
class LockerDoor extends StatefulWidget {
  const LockerDoor({
    super.key,
    required this.locker,
    required this.who,
    required this.open,
    required this.lit,
    required this.onTap,
  });

  final Locker locker;

  /// Who has it.
  final Person? who;
  final bool open;

  /// Whether it is one of the lockers that were asked for.
  final bool lit;
  final VoidCallback onTap;

  /// How far a used locker stands open, and one that is looked into.
  static const ajar = 1.22;
  static const wide = 1.95;

  @override
  State<LockerDoor> createState() => _LockerDoorState();
}

class _LockerDoorState extends State<LockerDoor> with TickerProviderStateMixin {
  late final _turn = AnimationController.unbounded(vsync: this, value: _rest);
  late final _lit = AnimationController.unbounded(
    vsync: this,
    value: widget.lit ? 1 : 0,
  );
  late AvatarLook? _look = widget.who?.look;
  late TextPainter _number = _stamp(0);
  double _numberWidth = 0;

  /// A hand just let go of the door, so it will hit the frame.
  bool _falling = false;

  double get _rest => widget.open
      ? LockerDoor.wide
      : widget.locker.memberId != null
      ? LockerDoor.ajar
      : 0;

  @override
  void initState() {
    super.initState();
    _turn.addListener(_clunk);
  }

  void _clunk() {
    if (!_falling || _turn.value > 0) return;
    _falling = false;
    Haptics.fire(Haptic.medium);
  }

  @override
  void didUpdateWidget(LockerDoor old) {
    super.didUpdateWidget(old);
    _look = widget.who?.look ?? _look;
    if (old.locker.number != widget.locker.number ||
        old.locker.broken != widget.locker.broken) {
      _number.dispose();
      _number = _stamp(_numberWidth);
    }
    final rest = _rest;
    final was = old.open
        ? LockerDoor.wide
        : old.locker.memberId != null
        ? LockerDoor.ajar
        : 0.0;
    if (rest != was) {
      _falling = old.open && rest == 0;
      if (Motion.reduced(context)) {
        _turn.value = rest;
      } else {
        _turn.springTo(rest, mass: widget.open ? Mass.kg25 : Mass.kg15);
      }
    }
    if (old.lit != widget.lit) {
      final to = widget.lit ? 1.0 : 0.0;
      if (Motion.reduced(context)) {
        _lit.value = to;
      } else {
        _lit.springTo(to, mass: Mass.kg5);
      }
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    _lit.dispose();
    _number.dispose();
    super.dispose();
  }

  /// The number, pressed into the metal.
  TextPainter _stamp(double width) => TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(
      text: '${widget.locker.number}',
      style: KType.figure
          .size(width * .36)
          .tint(Plate.steel.onFill.withValues(alpha: .86))
          .copyWith(
            shadows: [
              Shadow(
                color: Colors.white.withValues(
                  alpha: widget.locker.broken ? .15 : .6,
                ),
                offset: const Offset(0, 1),
              ),
            ],
          ),
    ),
  )..layout();

  String get _words {
    final l = widget.locker;
    final state = l.broken
        ? 'broken'
        : l.memberId == null
        ? 'free'
        : widget.who?.name ?? 'in use';
    return 'Locker ${l.number}, $state';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return RepaintBoundary(
      child: Pressable(
        onTap: widget.lit ? widget.onTap : null,
        label: _words,
        scale: .94,
        radius: 5,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            if (w != _numberWidth) {
              _numberWidth = w;
              _number.dispose();
              _number = _stamp(w);
            }
            return CustomPaint(
              painter: LockerBoxPainter(floor: k.floor),
              foregroundPainter: LockerDoorPainter(
                turn: _turn,
                lit: _lit,
                number: _number,
                broken: widget.locker.broken,
                floor: k.floor,
              ),
              child: Align(
                alignment: const Alignment(.86, .25),
                child: SpringBuilder(
                  to: widget.locker.memberId == null ? 0 : 1,
                  mass: Mass.kg15,
                  builder: (context, v, child) =>
                      Transform.scale(scale: v.clamp(0, 1.3), child: child),
                  child: switch (_look) {
                    final look? => PersonAvatar(look: look, size: w * .58),
                    null => null,
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
