import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'plan_words.dart';

extension AtTheDoor on GymStore {
  /// Checks [who] in with the right kind of visit.
  Visit open(GymState gym, Person who) => checkIn(
    who.id,
    kind: hasDayPass(gym, who.id, now()) ? VisitKind.dayPass : null,
  );
}

/// Runs [change] later, from a toast. By then the row or the screen that asked
/// for it may be gone.
void laterFromToast(BuildContext context, void Function() change) {
  if (context.mounted) {
    attempt(context, change);
    return;
  }
  try {
    change();
  } on GymRule {
    // Nobody is left to read why.
  }
}

/// Checks [who] in, says so and offers to take it back. Returns whether it
/// worked.
bool letIn(BuildContext context, WidgetRef ref, Person who) {
  final gym = ref.read(gymProvider);
  final store = ref.read(gymProvider.notifier);
  // Without the right to move sign-ups, the store alone puts them back.
  final lead = ref.read(canProvider(Permission.manageLeads))
      ? gym.leadOf(who.id)
      : null;
  final plan = planWords(gym, who);
  late final Visit visit;
  return attempt(
    context,
    () => visit = store.open(gym, who),
    done: switch (plan.tone) {
      _ when who.role == Role.guest =>
        '${who.firstName} is in. Show them around.',
      Tone.warn => '${who.firstName} is in. ${plan.text}.',
      _ => '${who.firstName} is in',
    },
    icon: Ph.signInFill,
    action: 'Undo',
    onAction: () => laterFromToast(context, () {
      store.undoCheckIn(visit.id);
      // Back to exactly where they were on the board.
      if (lead != null && lead.stage.isOpen) {
        store.moveLead(lead.id, lead.stage);
      }
    }),
  );
}

/// Checks [who] out, says so and offers to take it back. Their locker opens for
/// the next person, so it asks about that first. Returns whether they are out.
Future<bool> letOut(BuildContext context, WidgetRef ref, Person who) async {
  final locker = ref.read(gymProvider).lockerOf(who.id);
  if (locker != null) {
    final sure = await confirmSheet(
      context,
      title: 'Is locker ${locker.number} empty?',
      body:
          'It opens for the next person as soon as ${who.firstName} is checked out.',
      confirm: 'Check out',
      cancel: 'Not yet',
      destructive: false,
    );
    if (!sure || !context.mounted) return false;
  }
  final gym = ref.read(gymProvider);
  final store = ref.read(gymProvider.notifier);
  final visit = gym.openVisit(who.id);
  final stay = visit == null ? 0 : now().difference(visit.inAt).inMinutes;
  return attempt(
    context,
    () => store.checkOut(who.id),
    done: stay < 1
        ? '${who.firstName} is out'
        : '${who.firstName} is out after ${Fmt.minutes(stay)}',
    icon: Ph.signOutFill,
    action: 'Undo',
    onAction: () => laterFromToast(context, () {
      if (visit != null) store.undoCheckOut(visit.id);
      if (locker != null) store.assignLocker(locker.number, who.id);
    }),
  );
}
