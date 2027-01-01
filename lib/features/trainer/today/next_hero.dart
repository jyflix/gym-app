import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/clips.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../core/figure/rig.dart';
import '../../../data/data.dart';
import 'countdown.dart';
import 'duty.dart';
import 'every.dart';
import 'hero_parts.dart';

/// Who or what is next on the gym floor, how long that is away, and what they
/// need from the trainer.
class NextHero extends ConsumerWidget {
  const NextHero({super.key, required this.trainerId});

  final String trainerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.appointments));
    Duty? next(DateTime t) => nextDuty(ref.read(gymProvider), trainerId, t);
    return Padding(
      padding: KScreen.pagePadding(context)
          .copyWith(top: isShort(context) ? 6 : 14),
      child: Every(
        const Duration(minutes: 1),
        stepAt: (t) => switch (next(t)) {
          null => const Duration(minutes: 1),
          final duty => Countdown.stepFor(duty.start.difference(t)),
        },
        builder: (context, t) {
          final duty = next(t);
          return AnimatedSwitcher(
            duration: Motion.slow,
            switchInCurve: Motion.enter,
            switchOutCurve: Motion.exit,
            layoutBuilder: (child, old) => Stack(
              alignment: Alignment.topCenter,
              children: [...old, ?child],
            ),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(.14, 0),
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
            ),
            child: switch (duty) {
              null => const _NothingPlanned(key: ValueKey('none')),
              ClassDuty(:final session) => _NextClass(
                key: ValueKey(duty.id),
                session: session,
                t: t,
              ),
              MeetingDuty(:final appointment) => _NextClient(
                key: ValueKey(duty.id),
                appointment: appointment,
                t: t,
              ),
            },
          );
        },
      ),
    );
  }
}

/// A one-to-one: the person, what they want, and what to look out for.
class _NextClient extends ConsumerWidget {
  const _NextClient({super.key, required this.appointment, required this.t});

  final Appointment appointment;
  final DateTime t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    final notes = ref.watch(
      gymProvider.select((g) => g.profileOf(a.memberId).notes),
    );
    final here = ref.watch(gymProvider.select((g) => g.isInside(a.memberId)));
    return _Stand(
      scene: Row(
        children: [
          Expanded(
            child: StartsIn(start: a.start, end: a.end, t: t),
          ),
          const H(Gap.lg),
          // The rim runs empty during the last hour.
          RingedFace(
            who: who,
            value: hourLeft(a.start, a.end, t),
            onTap: () => context.push('/trainer/client/${who.id}'),
          ),
        ],
      ),
      title: who.name,
      detail: [
        a.focus.isEmpty ? a.kind.label : a.focus,
        if (here) 'already in the club',
      ].join(', '),
      notes: [if (notes.isNotEmpty) (null, notes)],
      action: 'Open the session',
      onAction: () => context.push('/trainer/session/${a.id}'),
    );
  }
}

/// A class: the movement, how full it is, and who needs extra care.
class _NextClass extends ConsumerWidget {
  const _NextClass({super.key, required this.session, required this.t});

  final ClassSession session;
  final DateTime t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = session;
    final type = ref.watch(gymProvider.select((g) => g.classType(s.typeId)));
    ref.watch(gymProvider.select((g) => g.profiles));
    final gym = ref.read(gymProvider);
    final careful = [
      for (final id in s.booked)
        if (gym.profileOf(id).notes case final n when n.isNotEmpty)
          (gym.person(id).firstName, n),
    ];
    return _Stand(
      scene: _Stage(
        motion: type.motion,
        label: '${type.name}, animated',
        child: StartsIn(start: s.start, end: s.end, t: t),
      ),
      title: type.name,
      detail:
          '${Fmt.count(s.booked.length, 'person', 'people')} booked, ${type.zone.label.toLowerCase()}',
      notes: careful,
      action: 'Open the class',
      onAction: () => context.push('/trainer/class/${s.id}'),
    );
  }
}

/// The athlete does the movement of the class on the right, the clock stands on
/// the same floor on the left.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.motion,
    required this.label,
    required this.child,
  });

  final String motion;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final height = isShort(context) ? 118.0 : 158.0;
      final width = height * 1.06;
      // The figure draws the floor under its feet. Work out where that is, so
      // the same floor can run from edge to edge.
      final stage = (motionClips[motion] ?? motionClips['idle']!).stage;
      final scale = math.min(
        width / stage.width.abs(),
        height / stage.height.abs(),
      );
      final ground = -math.min(stage.top, stage.bottom) * scale;
      final thick = .8 * scale;
      final edge = -KScreen.pagePadding(context).left;
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Stack(
          alignment: Alignment.bottomLeft,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: edge,
              right: edge,
              bottom: ground - thick,
              height: thick,
              child: ColoredBox(
                color: FigureStyle.onFloor(context.k).floorLine,
              ),
            ),
            Positioned(
              right: 0,
              width: width,
              bottom: 0,
              child: ExerciseFigure(motion, height: height, label: label),
            ),
            // The clock sets the height when large text needs more room.
            Padding(
              padding: EdgeInsets.only(right: width + 6, bottom: ground + 9),
              child: child,
            ),
          ],
        ),
      );
    },
  );
}

class _Stand extends StatelessWidget {
  const _Stand({
    required this.scene,
    required this.title,
    required this.detail,
    required this.notes,
    required this.action,
    required this.onAction,
  });

  final Widget scene;
  final String title;
  final String detail;

  /// Things to look out for, with a name in front when it is a group.
  final List<(String? who, String text)> notes;
  final String action;
  final VoidCallback onAction;

  static const _most = 2;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gap = isShort(context) ? 11.0 : 18.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        scene,
        V(gap),
        Text(title, style: KType.title.size(25).tint(k.onFloor)),
        const V(3),
        Text(detail, style: KType.body.tint(k.onFloorMuted)),
        if (notes.isNotEmpty) ...[
          V(gap - 4),
          CareNotes(notes: notes, most: isShort(context) ? 1 : _most),
        ],
        V(gap - 2),
        KButton(
          action,
          kind: KButtonKind.floor,
          expand: true,
          onPressed: onAction,
        ),
      ],
    );
  }
}

class _NothingPlanned extends StatelessWidget {
  const _NothingPlanned({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Barbell(perSide: [], height: 84),
        const V(18),
        Text(
          'Nothing planned yet',
          style: KType.title.size(25).tint(k.onFloor),
        ),
        const V(3),
        Text(
          'Classes and booked sessions show up here.',
          style: KType.body.tint(k.onFloorMuted),
        ),
        const V(Gap.lg),
        KButton(
          'Check your hours',
          kind: KButtonKind.floor,
          expand: true,
          onPressed: () => context.push('/trainer/hours'),
        ),
      ],
    );
  }
}
