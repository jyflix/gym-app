import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../domain/domain.dart';
import 'pass_card.dart';
import 'pass_code.dart';

/// The side for the scanner: a living QR code, and whose it is.
class CodeFace extends StatelessWidget {
  const CodeFace({
    super.key,
    required this.person,
    required this.note,
    this.plateKey,
  });

  final Person person;

  /// See [PassPlate].
  final GlobalKey? plateKey;

  /// What the pass is worth right now, such as "Six months, 55 days left".
  final String note;

  static const _margin = 33.0;

  @override
  Widget build(BuildContext context) {
    // Printed on white in both themes, so it can't take the theme's ink.
    final ink = Plate.white.onFill;
    final plate = person.role.plate;
    return ColoredBox(
      color: Colors.white,
      child: PassClock(
        builder: (context, counter, passed, left) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const V(_margin),
            Center(
              child: CodeMarks(
                passCode(person.id, counter),
                size: PassCard.face.width - _margin * 2,
                delay: const Duration(milliseconds: 80),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                children: [
                  RunDownRing(
                    left: left,
                    size: 62,
                    color: plate.inkOnLight,
                    track: ink.withValues(alpha: .1),
                    child: PassPlate(
                      key: plateKey,
                      // One notch on with every new code.
                      child: SpringBuilder(
                        to: passed / 3,
                        mass: Mass.kg25,
                        builder: (context, turn, _) => PlateMark(
                          icon: person.role.icon,
                          plate: plate,
                          size: 48,
                          turn: turn,
                        ),
                      ),
                    ),
                  ),
                  const H(14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.heading.size(18).tint(ink),
                        ),
                        const V(2),
                        Text(
                          note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KType.caption.tint(ink.withValues(alpha: .68)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const V(22),
          ],
        ),
      ),
    );
  }
}

/// The side for people: the role's plate with their portrait in its hub.
class BadgeFace extends StatelessWidget {
  const BadgeFace({
    super.key,
    required this.person,
    required this.club,
    required this.headline,
    required this.since,
    this.plateKey,
  });

  final Person person;

  /// See [PassPlate].
  final GlobalKey? plateKey;

  /// Name of the club.
  final String club;

  /// Name of the plan, or what someone without one is here for.
  final String headline;
  final String since;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final role = person.role;
    return RubberFloor(
      color: k.floorRaised,
      flecks: role.plate.inkOnDark,
      density: .55,
      seed: 5,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    club,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.label
                        .flex(weight: 880, width: 125)
                        .tint(k.onFloor),
                  ),
                ),
                const H(Gap.md),
                Text(headline, style: KType.label.tint(k.onFloor)),
              ],
            ),
            Expanded(
              child: Center(
                child: PassPlate(
                  key: plateKey,
                  child: PlateDisc(
                    plate: role.plate,
                    size: 218,
                    top: role.plateText,
                    bottom: role.kg,
                    // A steel hub keeps the portrait apart from the plate.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(Plate.steel.fill, Colors.white, .7)!,
                            Color.lerp(Plate.steel.fill, Colors.black, .2)!,
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(3.5),
                        child: PersonAvatar(look: person.look, size: 101),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                person.name,
                style: KType.display.size(28).tint(k.onFloor),
              ),
            ),
            const V(3),
            Text(since, style: KType.caption.size(14).tint(k.onFloorMuted)),
          ],
        ),
      ),
    );
  }
}

/// The plate that flies over from the card on the Today screen and rolls into
/// its place on the pass.
///
/// Both sides of the pass have it. Give them the same [GlobalKey], so that it is
/// one plate that moves over when the card turns, even while it is still flying.
class PassPlate extends StatelessWidget {
  const PassPlate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'pass-plate',
    flightShuttleBuilder: (context, flight, direction, from, to) {
      final target = (to.widget as Hero).child;
      final origin = (from.widget as Hero).child;
      return AnimatedBuilder(
        animation: flight,
        builder: (context, _) {
          final v = direction == HeroFlightDirection.push
              ? flight.value
              : 1 - flight.value;
          return Transform.rotate(
            angle: (v - 1) * 6.2832 * .75,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (v < .6) FittedBox(child: origin),
                Opacity(
                  opacity: ((v - .2) / .4).clamp(0, 1),
                  child: FittedBox(child: target),
                ),
              ],
            ),
          );
        },
      );
    },
    child: child,
  );
}
