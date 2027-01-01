import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../client/plan_session_sheet.dart';
import '../today/duty.dart';
import 'finish_sheet.dart';
import 'session_phase.dart';

/// The next step of a one-to-one, always at the bottom of the screen.
class SessionAction extends ConsumerWidget {
  const SessionAction({
    super.key,
    required this.session,
    required this.who,
    required this.phase,
  });

  final Appointment session;
  final Person who;
  final SessionPhase phase;

  GymStore _store(WidgetRef ref) => ref.read(gymProvider.notifier);

  Future<void> _decline(BuildContext context, WidgetRef ref) async {
    if (!await confirmDecline(context, session, who)) return;
    if (!context.mounted) return;
    attempt(
      context,
      () => _store(ref).answerAppointment(session.id, accept: false),
      done: '${who.firstName} knows you can\'t make it',
    );
  }

  void _accept(BuildContext context, WidgetRef ref) => attempt(
    context,
    () => _store(ref).answerAppointment(session.id, accept: true),
    done: '${who.firstName} is in for ${Fmt.dayTime(session.start)}',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (phase) {
    SessionPhase.asked => _answer(context, ref),
    SessionPhase.ahead => KButton(
      'Start the session',
      icon: Ph.playFill,
      expand: true,
      haptic: Haptic.medium,
      onPressed: () =>
          ref.read(sessionClocksProvider.notifier).start(session.id),
    ),
    SessionPhase.running || SessionPhase.unwritten => KButton(
      phase == SessionPhase.running ? 'Finish the session' : 'Write it up',
      expand: true,
      haptic: Haptic.medium,
      onPressed: () => finishSession(context, session, who),
    ),
    SessionPhase.done ||
    SessionPhase.missed ||
    SessionPhase.cancelled => KButton(
      phase == SessionPhase.done ? 'Plan the next one' : 'Plan a new time',
      icon: Ph.calendarPlus,
      expand: true,
      onPressed: () => planSession(context, ref, client: who),
    ),
  };

  Widget _answer(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.sessions));
    final gone = session.start.isBefore(now());
    final clash = clashWith(
      ref.read(gymProvider),
      session.staffId,
      session.start,
      session.end,
      except: session.id,
    );
    return Row(
      children: [
        Expanded(
          child: KButton(
            'Decline',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () => _decline(context, ref),
          ),
        ),
        const H(10),
        Expanded(
          child: KButton(
            clash == null || gone ? 'Accept' : 'Accept anyway',
            expand: true,
            haptic: Haptic.medium,
            onPressed: gone ? null : () => _accept(context, ref),
          ),
        ),
      ],
    );
  }
}

/// Asks before turning a request down.
Future<bool> confirmDecline(
  BuildContext context,
  Appointment request,
  Person who,
) => confirmSheet(
  context,
  title: 'Can\'t make it?',
  body:
      '${who.firstName} gets a notice and can pick another time than ${Fmt.dayTime(request.start)}.',
  confirm: 'Decline',
);

/// The way out when a session does not take place: nobody came, or the trainer
/// calls it off.
class SessionWayOut extends ConsumerWidget {
  const SessionWayOut({
    super.key,
    required this.session,
    required this.who,
    required this.started,
  });

  final Appointment session;
  final Person who;

  /// The hour has begun, so it can only be missed.
  final bool started;

  Future<void> _missed(BuildContext context, WidgetRef ref) async {
    final yes = await confirmSheet(
      context,
      title: 'No sign of ${who.firstName}?',
      body: 'The session counts as missed. It stays paid for, because you kept the hour free.',
      confirm: 'Mark as missed',
      cancel: 'Wait a bit',
    );
    if (!yes || !context.mounted) return;
    attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .finishAppointment(session.id, missed: true),
      done: 'Marked as missed',
    );
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final yes = await confirmSheet(
      context,
      title: 'Cancel ${Fmt.dayTime(session.start)}?',
      body:
          '${who.firstName} gets a notice and the session back, so nothing is lost.',
      confirm: 'Cancel the session',
    );
    if (!yes || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).cancelAppointment(session.id),
      done: '${who.firstName} has been told',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: KButton(
      started ? '${who.firstName} did not show up' : 'Cancel this session',
      kind: KButtonKind.ghost,
      size: KButtonSize.medium,
      onPressed: () => started ? _missed(context, ref) : _cancel(context, ref),
    ),
  );
}
