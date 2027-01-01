import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../today/words.dart';
import 'client_board.dart';

/// One client in the list. The rim of the portrait is their programme, the dots
/// are this week's visits.
class ClientRow extends StatelessWidget {
  const ClientRow({super.key, required this.client, required this.onTap});

  final Glance client;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = client;
    final program = c.program;
    return Pressable(
      onTap: onTap,
      scale: .985,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            ClientPortrait(client: c),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.who.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.size(16).tint(k.ink),
                  ),
                  const V(1),
                  if (c.need != null)
                    Text(
                      needText(c),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption.weight(620).tint(k.warn),
                    ),
                  // Someone who went quiet already has their last visit above.
                  if (c.need != Need.quiet)
                    Text(
                      seenText(last: c.lastVisit, inside: c.inside),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption.tint(k.muted),
                    ),
                  if (c.need == null)
                    Text(
                      c.next == null
                          ? 'No session planned'
                          : 'Session ${whenWords(c.next!)}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.caption.tint(k.muted),
                    ),
                ],
              ),
            ),
            const H(Gap.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                WeekDots(visits: c.visits, goal: c.goal),
                if (program != null && c.need != Need.finished) ...[
                  const V(7),
                  Text(
                    'Week ${program.week} of ${program.weeks}',
                    style: KType.micro.weight(480).tint(k.muted),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A portrait with the programme as the lip of a plate around it.
class ClientPortrait extends StatelessWidget {
  const ClientPortrait({super.key, required this.client, this.size = 58});

  final Glance client;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final program = client.program;
    return PlateRing(
      value: program?.done ?? 0,
      size: size,
      thickness: 3.5,
      mass: Mass.kg15,
      track: program == null ? k.line.withValues(alpha: .5) : null,
      label: program == null ? 'No programme' : '${program.name} done',
      child: ClientFace(
        who: client.who,
        size: size - 12,
        present: client.inside,
      ),
    );
  }
}

/// The face that carries over from a list to the client's own screen.
class ClientFace extends StatelessWidget {
  const ClientFace({
    super.key,
    required this.who,
    required this.size,
    this.present = false,
  });

  final Person who;
  final double size;
  final bool present;

  static String tagOf(String id) => 'client-face-$id';

  @override
  Widget build(BuildContext context) => HeroMode(
    // Hidden tabs stay alive, and a face may only take off from one of them.
    enabled: TickerMode.valuesOf(context).enabled,
    child: Hero(
      tag: tagOf(who.id),
      child: PersonAvatar(look: who.look, size: size, present: present),
    ),
  );
}

/// A small plate for every visit someone aims for this week. Filled ones are
/// done.
class WeekDots extends StatelessWidget {
  const WeekDots({
    super.key,
    required this.visits,
    required this.goal,
    this.onFloor = false,
    this.size = 9,
  });

  final int visits;
  final int goal;
  final bool onFloor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final full = onFloor ? k.floorAccent : k.accentInk;
    final empty = onFloor ? k.onFloorMuted : k.faint;
    final count = visits > goal ? visits : goal;
    return Semantics(
      label: '$visits of $goal visits this week',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: size * .45,
        children: [
          for (var i = 0; i < count; i++)
            SpringBuilder(
              from: 0,
              to: i < visits ? 1 : 0,
              mass: Mass.kg5,
              delay: Duration(milliseconds: 260 + 70 * i),
              builder: (context, v, _) {
                final done = v.clamp(0.0, 1.0);
                return Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: full.withValues(alpha: done),
                    border: Border.all(
                      color: Color.lerp(
                        empty.withValues(alpha: .6),
                        full,
                        done,
                      )!,
                      width: 1.6,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
