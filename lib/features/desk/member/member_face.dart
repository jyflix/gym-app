import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Carries a portrait from a list to the file of that person and back.
class MemberFace extends StatelessWidget {
  const MemberFace({
    super.key,
    required this.id,
    required this.look,
    required this.size,
    required this.child,
  });

  final String id;
  final AvatarLook look;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'member-face-$id',
    // A plain portrait while it travels. The living one wakes on arrival.
    flightShuttleBuilder: (_, _, _, _, _) => FittedBox(
      child: PersonAvatar(look: look, size: size),
    ),
    createRectTween: (from, to) => RectTween(begin: from, end: to),
    child: child,
  );
}
