import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// Opens a client's food. The portrait tagged [from] comes along, and goes back
/// to its place afterwards.
void openClient(BuildContext context, String id, {String? from}) =>
    context.push('/nutrition/client/$id', extra: from);

/// A portrait that can fly to the client's own page. Each place on a screen has
/// its own [tag], because the same person may be in several.
class FlyingFace extends StatelessWidget {
  const FlyingFace({
    super.key,
    required this.look,
    required this.size,
    required this.tag,
  });

  final AvatarLook look;
  final double size;
  final String? tag;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: tag != null && TickerMode.valuesOf(context).enabled,
    child: Hero(
      tag: tag ?? 'nobody',
      child: PersonAvatar(look: look, size: size),
    ),
  );
}

/// Follows a list of short phrases that can be tapped into a text, and out
/// again.
extension Phrases on TextEditingController {
  bool has(String phrase) => text.contains(phrase);

  /// Adds [phrase] to the end, or takes it out when it is already there.
  void toggle(String phrase) {
    final next = has(phrase)
        ? text.replaceFirst(phrase, '').replaceAll('  ', ' ').trim()
        : [text.trim(), phrase].where((s) => s.isNotEmpty).join(' ');
    value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    Haptics.fire(Haptic.select);
  }
}
