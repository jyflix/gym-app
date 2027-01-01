import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../today/countdown.dart';
import '../today/duty.dart';
import '../today/every.dart';
import '../today/fit_line.dart';
import '../today/hero_parts.dart';
import 'session_phase.dart';
import 'stopwatch_plate.dart';

/// The one thing that matters in each phase of a one-to-one: the day someone
/// asks for, the countdown, the stopwatch or the outcome.
class SessionHero extends StatefulWidget {
  const SessionHero({
    super.key,
    required this.session,
    required this.who,
    required this.phase,
    required this.started,
  });

  final Appointment session;
  final Person who;
  final SessionPhase phase;

  /// When the stopwatch started.
  final DateTime started;

  @override
  State<SessionHero> createState() => _SessionHeroState();
}

class _SessionHeroState extends State<SessionHero> {
  final _face = GlobalKey();
  Timer? _applause;

  @override
  void didUpdateWidget(SessionHero old) {
    super.didUpdateWidget(old);
    final open =
        old.phase == SessionPhase.running ||
        old.phase == SessionPhase.unwritten;
    if (!open || widget.phase != SessionPhase.done) return;
    // Chalk flies when the rim around the portrait closes.
    _applause = Timer(const Duration(milliseconds: 560), () {
      final face = _face.currentContext;
      if (mounted && face != null) ChalkLayer.clapFrom(face, power: 1.5);
    });
  }

  @override
  void dispose() {
    _applause?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: KScreen.pagePadding(context).copyWith(top: 16, bottom: 4),
    child: AnimatedSize(
      duration: Motion.slow,
      curve: Motion.move,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: AnimatedSwitcher(
        duration: Motion.slow,
        reverseDuration: Motion.fast,
        layoutBuilder: (child, old) => Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [...old, ?child],
        ),
        child: KeyedSubtree(
          key: ValueKey(widget.phase),
          child: _scene(widget.session, widget.who),
        ),
      ),
    ),
  );

  Widget _scene(Appointment a, Person who) => switch (widget.phase) {
    SessionPhase.asked => _Asked(session: a, who: who),
    SessionPhase.ahead => _Ahead(session: a, who: who),
    SessionPhase.running => _Running(
      session: a,
      who: who,
      started: widget.started,
    ),
    SessionPhase.unwritten => _outcome('How did it go?', 'Over'),
    SessionPhase.done => _outcome('You two met', 'Done', ring: 1),
    SessionPhase.missed => _outcome(
      '${who.firstName} did not show up',
      'Missed',
    ),
    SessionPhase.cancelled => _outcome('This one is off', 'Cancelled'),
  };

  Widget _outcome(String small, String big, {double ring = 0}) => _Pair(
    who: widget.who,
    ring: ring,
    // Only the final scene needs it, and two may never share one key.
    face: widget.phase == SessionPhase.done ? _face : null,
    words: _Words(
      small: small,
      big: big,
      after:
          '${Fmt.day(widget.session.start)}, ${Fmt.span(widget.session.start, widget.session.minutes)}',
    ),
  );
}

/// Words on the left, the person on the right.
class _Pair extends StatelessWidget {
  const _Pair({
    required this.words,
    required this.who,
    this.ring = 1,
    this.face,
  });

  final Widget words;
  final Person who;
  final double ring;
  final GlobalKey? face;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: words),
      const H(Gap.lg),
      RingedFace(
        key: face,
        who: who,
        value: ring,
        onTap: () => context.push('/trainer/client/${who.id}'),
      ),
    ],
  );
}

class _Words extends StatelessWidget {
  const _Words({required this.small, required this.big, required this.after});

  final String small;
  final String big;
  final String after;

  @override
  Widget build(BuildContext context) {
    final quiet = KType.body.tint(context.k.onFloorMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(small, style: quiet),
        const V(4),
        BigWord(big),
        const V(6),
        Text(after, style: quiet),
      ],
    );
  }
}

class _Asked extends ConsumerWidget {
  const _Asked({required this.session, required this.who});

  final Appointment session;
  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.sessions));
    ref.watch(gymProvider.select((g) => g.appointments));
    final a = session;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Pair(
          who: who,
          words: _Words(
            small: 'Wants to meet',
            big: switch (daysBetween(now(), a.start)) {
              0 => 'Today',
              1 => 'Tomorrow',
              > 1 && < 7 => Fmt.weekday(a.start),
              _ => '${a.start.day} ${Fmt.shortMonth(a.start)}',
            },
            after: Fmt.span(a.start, a.minutes),
          ),
        ),
        const V(Gap.lg),
        FitLine(
          gone: a.start.isBefore(now()),
          clash: clashWith(
            ref.read(gymProvider),
            a.staffId,
            a.start,
            a.end,
            except: a.id,
          ),
          onFloor: true,
        ),
      ],
    );
  }
}

class _Ahead extends StatelessWidget {
  const _Ahead({required this.session, required this.who});

  final Appointment session;
  final Person who;

  @override
  Widget build(BuildContext context) => Every(
    const Duration(minutes: 1),
    stepAt: (t) => Countdown.stepFor(session.start.difference(t)),
    builder: (context, t) => _Pair(
      who: who,
      ring: hourLeft(session.start, session.end, t),
      words: StartsIn(start: session.start, end: session.end, t: t),
    ),
  );
}

class _Running extends ConsumerWidget {
  const _Running({
    required this.session,
    required this.who,
    required this.started,
  });

  final Appointment session;
  final Person who;
  final DateTime started;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final narrow = MediaQuery.sizeOf(context).width < 370;
    return SizedBox(
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          StopwatchPlate(
            started: started,
            minutes: session.minutes,
            size: narrow ? 196 : 240,
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: Pressable(
              onTap: () => context.push('/trainer/client/${who.id}'),
              scale: .92,
              radius: 27,
              label: 'Open ${who.name}',
              child: PersonAvatar(look: who.look, size: 50),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 2,
            child: KIconButton(
              Ph.arrowCounterClockwise,
              label: 'Start the clock again',
              color: k.onFloor,
              background: k.floorRaised,
              onPressed: () {
                final clocks = ref.read(sessionClocksProvider.notifier);
                final before = ref.read(sessionClocksProvider)[session.id];
                clocks.start(session.id);
                KToast.show(
                  context,
                  'The clock starts from zero',
                  icon: Ph.arrowCounterClockwise,
                  action: 'Undo',
                  onAction: () => clocks.set(session.id, before),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
