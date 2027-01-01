import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'class_words.dart';
import 'free_class.dart';

/// Books a class for the signed-in person, or puts them in line when it is
/// full. Offers to undo it, or a way out when a rule is in the way. Returns
/// whether it worked.
bool bookSpot(BuildContext context, WidgetRef ref, ClassSession session) {
  final gym = ref.read(gymProvider);
  final store = ref.read(gymProvider.notifier);
  final me = ref.read(meProvider);
  if (me == null) return false;

  if (me.role == Role.guest && !freeClassLeft(gym, me.id)) {
    _oneIsFree(context, ref, me, wanted: session);
    return false;
  }

  final BookingResult result;
  try {
    result = store.bookClass(session.id);
  } on GymRule catch (rule) {
    final router = GoRouter.of(context);
    final covered = me.role == Role.guest || _planCovers(gym, me.id, session);
    KToast.show(
      context,
      rule.message,
      tone: Tone.warn,
      stay: const Duration(milliseconds: 4200),
      action: covered ? null : 'Your plan',
      onAction: covered ? null : () => router.push('/member/plan'),
    );
    return false;
  }

  void undo() {
    try {
      store.cancelBooking(session.id);
    } on GymRule catch (rule) {
      if (context.mounted) {
        KToast.show(context, rule.message, tone: Tone.warn);
      }
    }
  }

  final inLine = result == BookingResult.waitlisted;
  final name = gym.classType(session.typeId).name;
  KToast.show(
    context,
    inLine
        ? 'You are ${ordinal(session.waitlist.length + 1)} in line'
        : '$name is booked',
    icon: inLine ? Ph.hourglassFill : Ph.ticketFill,
    action: 'Undo',
    onAction: undo,
  );
  return true;
}

/// Whether the member's plan is good for this class: still running by then, and
/// for that time of day.
bool _planCovers(GymState gym, String memberId, ClassSession session) {
  final plan = gym.memberships[memberId];
  return plan != null &&
      plan.stateAt(session.start).canEnter &&
      gym.planCovers(memberId, session.start);
}

/// Asks first, then gives the spot or the place in line back. Returns whether
/// the person went through with it.
Future<bool> giveSpotBack(
  BuildContext context,
  WidgetRef ref,
  ClassSession session,
) async {
  final me = ref.read(sessionProvider).personId;
  final name = ref.read(gymProvider).classType(session.typeId).name;
  final waiting = session.waitlist.contains(me);
  final sure = await confirmSheet(
    context,
    title: waiting ? 'Leave the line?' : 'Cancel $name?',
    body: waiting
        ? 'You lose your place. You can join again at the end.'
        : session.waitlist.isEmpty
        ? '${Fmt.dayTime(session.start)}. You can book again while there is room.'
        : '${Fmt.dayTime(session.start)}. Your spot goes to the next person in line.',
    confirm: waiting ? 'Leave the line' : 'Cancel my spot',
    cancel: waiting ? 'Stay in line' : 'Keep it',
  );
  if (!sure || !context.mounted) return false;
  return attempt(
    context,
    () => ref.read(gymProvider.notifier).cancelBooking(session.id),
    done: waiting ? 'You left the line' : 'You gave your spot back',
  );
}

/// New users get one class for free. Lets them swap it or look at the plans.
Future<void> _oneIsFree(
  BuildContext context,
  WidgetRef ref,
  Person me, {
  required ClassSession wanted,
}) async {
  final gym = ref.read(gymProvider);
  final store = ref.read(gymProvider.notifier);
  final router = GoRouter.of(context);
  // Once they have been here there is nothing left to swap.
  final old = gym.hadFreeVisit(me.id)
      ? null
      : gym.bookingsOf(me.id).where((s) => s.isOpenAt(now())).firstOrNull;
  final swap = await showKSheet<bool>(
    context,
    title: 'Your first class is free',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          old == null
              ? 'You have had yours. With a plan you can take as many as you like.'
              : '${old.waitlist.contains(me.id) ? 'You are in line for' : 'You picked'} ${gym.classType(old.typeId).name}, ${atTime(old.start)}. With a plan you can take both.',
          style: KType.body.tint(context.k.muted),
        ),
        const V(Gap.xl),
        KButton(
          'See the plans',
          expand: true,
          onPressed: () => Navigator.pop(context, false),
        ),
        if (old != null && !wanted.isFull) ...[
          const V(Gap.sm),
          KButton(
            'Swap for ${gym.classType(wanted.typeId).name}',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ],
    ),
  );
  if (swap == null || !context.mounted) return;
  if (!swap || old == null) return router.go('/start/plans');
  attempt(context, () {
    store.cancelBooking(old.id);
    try {
      store.bookClass(wanted.id);
    } on GymRule {
      store.bookClass(old.id);
      rethrow;
    }
  }, done: 'Swapped for ${gym.classType(wanted.typeId).name}');
}
