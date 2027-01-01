import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Someone on the team, looking out of the plate of their role.
///
/// The plate rolls in around the portrait. Give them another role and the old
/// plate rolls away before the new one arrives: the person stays.
class RolePortrait extends StatefulWidget {
  const RolePortrait({
    super.key,
    required this.person,
    required this.size,
    this.heroTag,
    this.away,
    this.onLanded,
  });

  final Person person;
  final double size;
  final String? heroTag;

  /// How far to the left a plate has to be to be off the screen. Right for a
  /// portrait at the start of the page when left out.
  final double? away;

  /// Runs when a plate has arrived.
  final VoidCallback? onLanded;

  @override
  State<RolePortrait> createState() => _RolePortraitState();
}

class _RolePortraitState extends State<RolePortrait>
    with SingleTickerProviderStateMixin {
  /// Share of the plate that the hole in the middle takes.
  static const _hole = .52;

  /// How far the plate is from its place, in pixels to the left.
  late final AnimationController _off = AnimationController.unbounded(
    vsync: this,
    value: 0,
  )..addListener(_watch);
  late Role _shown = widget.person.role;
  bool _started = false;
  bool _rolling = false;

  double get _circle => math.pi * widget.size;

  double get _away =>
      widget.away ?? KScreen.pagePadding(context).left + widget.size + 12;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _land());
    } else {
      _off.value = _away;
      _rollIn();
    }
  }

  @override
  void didUpdateWidget(RolePortrait old) {
    super.didUpdateWidget(old);
    if (widget.person.role == _shown) return;
    if (Motion.reduced(context)) {
      _shown = widget.person.role;
    } else {
      _swap();
    }
  }

  Future<void> _swap() async {
    await _off.animateTo(
      _away,
      duration: const Duration(milliseconds: 300),
      curve: Motion.exit,
    );
    if (!mounted) return;
    setState(() => _shown = widget.person.role);
    _rollIn();
  }

  void _rollIn() {
    _rolling = true;
    _off.springTo(0, mass: Mass.kg25, velocity: 0);
  }

  /// It lands when it gets to its place, and then rocks a little.
  void _watch() {
    if (!_rolling || _off.value > 0) return;
    _rolling = false;
    _land();
  }

  void _land() {
    if (mounted) widget.onLanded?.call();
  }

  @override
  void dispose() {
    _off.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final face = LivingAvatar(
      look: widget.person.look,
      size: size * _hole - 8,
      label: widget.person.name,
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Semantics(
            label: '${_shown.label} plate',
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _off,
                // The dark edge of the hole the portrait looks out of.
                child: SizedBox.square(
                  dimension: size * _hole,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.k.floor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                builder: (context, child) => Transform.translate(
                  offset: Offset(-_off.value, 0),
                  child: PlateDisc(
                    plate: _shown.plate,
                    size: size,
                    top: _shown.plateText,
                    bottom: _shown.kg,
                    turn: -_off.value / _circle,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
          // Stands still, so that plates can come and go around it.
          if (widget.heroTag case final tag?)
            Hero(tag: tag, child: face)
          else
            face,
        ],
      ),
    );
  }
}
