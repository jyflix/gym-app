import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/minute_clock.dart';
import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';
import '../../core/figure/floor_map.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';
import 'class_action.dart';
import 'class_kind.dart';
import 'class_marks.dart';
import 'class_words.dart';
import 'plate_rating.dart';
import 'seats.dart';

/// Everything about one class: what happens, when, where, with whom, and a
/// button to be part of it.
class ClassScreen extends ConsumerStatefulWidget {
  const ClassScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ClassScreen> createState() => _ClassScreenState();
}

class _ClassScreenState extends ConsumerState<ClassScreen> with MinuteClock {
  @override
  Widget build(BuildContext context) {
    final s = ref.watch(gymProvider.select((g) => g.session(widget.id)));
    final me = ref.watch(meProvider);
    if (s == null || me == null) {
      return KScreen(
        title: 'Class',
        children: [
          EmptyState(
            title: 'This class is gone',
            body: 'It is no longer in the timetable.',
            action: 'Go back',
            onAction: () => Navigator.maybePop(context),
          ),
        ],
      );
    }
    ref.watch(gymProvider.select((g) => g.reviews));
    final gym = ref.read(gymProvider);
    final type = gym.classType(s.typeId);
    final spot = Spot.of(s, me.id, time);
    final reviews = gym.reviewsOf(type.id);
    final took =
        spot == Spot.over &&
        (s.attended.contains(me.id) ||
            s.attended.isEmpty && s.booked.contains(me.id));
    return KScreen(
      title: type.name,
      subtitle: '${Fmt.day(s.start)}, ${Fmt.span(s.start, s.minutes)}',
      hero: _Stage(session: s, type: type),
      // The team reads along.
      bottom: me.role.isStaff
          ? null
          : ClassAction(session: s, type: type, me: me, spot: spot),
      children: [
        if (spot == Spot.cancelled) const _CalledOff(),
        if (took) _HowWasIt(type: type),
        if (spot != Spot.cancelled) _Who(session: s, me: me.id, spot: spot),
        _Details(session: s, type: type, member: me.role == Role.member),
        if (reviews.isNotEmpty)
          Section(
            title: 'What people say',
            child: Column(
              spacing: Gap.lg,
              children: [
                for (final r in reviews.take(3))
                  ReviewQuote(review: r, by: gym.person(r.by)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The athlete doing the class on the gym floor.
class _Stage extends StatelessWidget {
  const _Stage({required this.session, required this.type});

  final ClassSession session;
  final ClassType type;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AthleteHero(
            tag: 'athlete-${session.id}',
            child: ExerciseFigure(
              type.motion,
              height: 206,
              showTrack: true,
              label: 'An athlete in ${type.name}',
            ),
          ),
          const V(18),
          Text(type.blurb, style: KType.body.tint(k.onFloor)),
          const V(14),
          Row(
            children: [
              Icon(Ph.clock, size: 18, color: k.onFloorMuted),
              const H(7),
              Text(
                Fmt.minutes(session.minutes),
                style: KType.label.tint(k.onFloorMuted),
              ),
              const H(Gap.xl),
              LoadMark(type.intensity, height: 16, onFloor: true),
              const H(9),
              Flexible(
                child: ExcludeSemantics(
                  child: Text(
                    intensityWord(type.intensity),
                    style: KType.label.tint(k.onFloorMuted),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalledOff extends StatelessWidget {
  const _CalledOff();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KCard(
      color: k.badSoft,
      child: Row(
        children: [
          Icon(Ph.warningCircleFill, size: 26, color: k.bad),
          const H(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This class is cancelled',
                  style: KType.heading.tint(k.ink),
                ),
                const V(2),
                Text(
                  'Everyone on the list has been told.',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HowWasIt extends StatelessWidget {
  const _HowWasIt({required this.type});

  final ClassType type;

  @override
  Widget build(BuildContext context) => KCard(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'How was it?',
          textAlign: TextAlign.center,
          style: KType.title.tint(context.k.ink),
        ),
        const V(Gap.lg),
        RatingForm(
          about: type.id,
          hint: 'What should others know about ${type.name}?',
          folded: true,
        ),
      ],
    ),
  );
}

/// Who is going, seat by seat, and who is waiting.
class _Who extends ConsumerWidget {
  const _Who({required this.session, required this.me, required this.spot});

  final ClassSession session;
  final String me;
  final Spot spot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final s = session;
    final over = spot == Spot.over;
    final ids = over && s.attended.isNotEmpty ? s.attended : s.booked;
    final people = [for (final id in ids) gym.person(id)];
    final line = [for (final id in s.waitlist) gym.person(id).look];
    final style = KType.title.tint(k.ink);
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          switch (spot) {
            Spot.over => Text(
              '${Fmt.count(people.length, 'person was', 'people were')} there',
              style: style,
            ),
            Spot.started => Text(
              '${Fmt.count(people.length, 'person', 'people')} on the list',
              style: style,
            ),
            _ when s.isFull => Text('Fully booked', style: style),
            _ => Row(
              children: [
                RollingNumber(s.spotsLeft, style: style, rollIn: false),
                Flexible(
                  child: Text(
                    s.spotsLeft == 1 ? ' spot left' : ' spots left',
                    style: style,
                  ),
                ),
              ],
            ),
          },
          const V(14),
          Seats(
            count: over ? people.length : s.capacity,
            people: people,
            me: me,
            label: over
                ? Fmt.count(people.length, 'person', 'people')
                : '${people.length} of ${s.capacity} spots taken',
          ),
          if (line.isNotEmpty && !over) ...[
            const V(14),
            Row(
              children: [
                AvatarStack(looks: line, size: 28),
                const H(10),
                Expanded(
                  child: Text(
                    'In line for a free spot',
                    style: KType.caption.tint(k.muted),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({
    required this.session,
    required this.type,
    required this.member,
  });

  final ClassSession session;
  final ClassType type;

  /// Members can look up the coach.
  final bool member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gym = ref.read(gymProvider);
    final coach = ref.watch(
      gymProvider.select((g) => g.person(session.trainerId)),
    );
    final work = gym.staff[coach.id];
    final bring = [
      for (final (i, b) in type.bring.indexed)
        i == 0 ? b : b[0].toLowerCase() + b.substring(1),
    ].join(', ');
    return KGroup(
      indent: 74,
      children: [
        KRow(
          title: coach.name,
          subtitle: work?.title ?? 'Coach',
          leading: Hero(
            tag: 'coach-${coach.id}',
            child: PersonAvatar(look: coach.look, size: 46),
          ),
          onTap: member && work != null
              ? () => context.push('/member/trainer/${coach.id}')
              : null,
        ),
        KRow(
          title: type.zone.label,
          subtitle: 'See it on the floor map',
          leading: const IconWell(Ph.mapPin, size: 46),
          onTap: () => _showPlace(context, type.zone),
        ),
        if (bring.isNotEmpty)
          KRow(
            title: 'What to bring',
            subtitle: bring,
            leading: const IconWell(Ph.tote, size: 46),
          ),
      ],
    );
  }
}

/// Shows where in the building a class is.
Future<void> _showPlace(BuildContext context, Zone zone) => showKSheet<void>(
  context,
  title: zone.label,
  subtitle: zone.blurb,
  builder: (context) => Consumer(
    builder: (context, ref, _) {
      ref.watch(gymProvider.select((g) => g.visits));
      return FloorMap(
        people: ref.read(gymProvider).zoneCounts,
        height: 270,
        selected: zone,
        onFloor: false,
      );
    },
  ),
);
