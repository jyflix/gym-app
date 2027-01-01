import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The parts of the player, from back to front.
enum PlayerPart { stage, slab, resting, bar, strip, title, panel, actions }

/// Stacks the player's parts. Text and dials take the height they need and the
/// stage gets the rest. The slab travels between the button's place at the
/// bottom and the plate's place on the stage.
class PlayerLayout extends MultiChildLayoutDelegate {
  PlayerLayout({
    required this.morph,
    required this.aside,
    required this.buttonHeight,
  }) : super(relayout: morph);

  /// 0 is a button, 1 is a plate.
  final Animation<double> morph;

  /// Room to keep free left of the button.
  final double aside;
  final double buttonHeight;

  /// Height of the resting athlete, as a share of the plate.
  static const _athlete = .52;

  /// How high the floor is drawn above the athlete's box, as a share of the
  /// plate. The plate stands on the same line.
  static const _floor = _athlete * 5 / 85;

  @override
  void performLayout(Size size) {
    // As high as they like: each part is asked for its natural height.
    final row = BoxConstraints(minWidth: size.width, maxWidth: size.width);
    double put(PlayerPart part, double y) {
      final s = layoutChild(part, row);
      positionChild(part, Offset(0, y));
      return s.height;
    }

    final barHeight = put(PlayerPart.bar, 0);
    final top = barHeight + put(PlayerPart.strip, barHeight);

    var y = size.height - buttonHeight;
    layoutChild(
      PlayerPart.actions,
      BoxConstraints.tightFor(width: size.width, height: buttonHeight),
    );
    positionChild(PlayerPart.actions, Offset(0, y));
    final button = Rect.fromLTWH(aside, y, size.width - aside, buttonHeight);

    y -= layoutChild(PlayerPart.panel, row).height;
    positionChild(PlayerPart.panel, Offset(0, y));
    y -= layoutChild(PlayerPart.title, row).height;
    positionChild(PlayerPart.title, Offset(0, y));

    final stage = Rect.fromLTRB(0, top, size.width, math.max(top + 1, y));
    layoutChild(PlayerPart.stage, BoxConstraints.tight(stage.size));
    positionChild(PlayerPart.stage, stage.topLeft);

    final d = ((stage.height - 6) / (1 + _floor)).clamp(1.0, size.width * .86);
    final plate = Rect.fromLTWH(
      (size.width - d) / 2,
      stage.bottom - d * (1 + _floor),
      d,
      d,
    );
    final slab = Rect.lerp(button, plate, morph.value)!;
    layoutChild(
      PlayerPart.slab,
      BoxConstraints.tight(
        Size(math.max(1, slab.width), math.max(1, slab.height)),
      ),
    );
    positionChild(PlayerPart.slab, slab.topLeft);

    // In front of the plate, standing on the same floor.
    final h = d * _athlete;
    layoutChild(PlayerPart.resting, BoxConstraints.tight(Size(size.width, h)));
    positionChild(PlayerPart.resting, Offset(0, stage.bottom - h));
  }

  @override
  bool shouldRelayout(PlayerLayout old) =>
      old.morph != morph ||
      old.aside != aside ||
      old.buttonHeight != buttonHeight;
}
