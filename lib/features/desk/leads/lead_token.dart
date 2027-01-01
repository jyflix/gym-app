import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Someone who might join, as the plate the desk rolls along the bar. Shows
/// their face when they have an account, and their initials until then.
class LeadToken extends ConsumerWidget {
  const LeadToken({
    super.key,
    required this.lead,
    this.size = 48,
    this.turn = 0,
    this.plate,
  });

  final Lead lead;
  final double size;

  /// Rotation of the plate in turns. The face stays upright.
  final double turn;

  /// Defaults to the plate of the front desk.
  final Plate? plate;

  /// Tag of the plate on its way from the board to the person's own page.
  static String tagOf(String leadId) => 'lead-$leadId';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plate = this.plate ?? context.k.plate;
    final look = ref.watch(
      gymProvider.select((g) => g.personOrNull(lead.personId)?.look),
    );
    return PlateDisc(
      plate: plate,
      size: size,
      turn: turn,
      detail: PlateDetail.simple,
      child: look == null
          ? Text(
              Fmt.initials(lead.name),
              textScaler: TextScaler.noScaling,
              style: KType.label
                  .flex(weight: 780, width: 112)
                  .size(size * .31)
                  .tint(plate.onFill)
                  // On its way between two screens nothing else says so.
                  .copyWith(decoration: TextDecoration.none),
            )
          : PersonAvatar(look: look, size: size * .7),
    );
  }
}
