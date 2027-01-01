import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/boot.dart';
import '../../../data/data.dart';
import '../../../data/vault.dart';
import '../active_workout.dart';

/// Hands a finished workout to the club. Without an answer to how it felt,
/// [feel] is 0.
WorkoutResult saveWorkout(
  GymStore store,
  ActiveWorkout w, {
  int feel = 0,
  String note = '',
}) => store.finishWorkout(
  name: w.name,
  start: w.start,
  minutes: w.elapsed(w.end ?? w.start).inMinutes,
  sets: w.log,
  feel: feel,
  note: note,
  programId: w.programId,
);

/// What saving [w] will bring, without saving it yet: the member is still asked
/// how it felt. The real rules work it out on a copy of the club.
WorkoutResult previewWorkout(WidgetRef ref, ActiveWorkout w) {
  final copy = ProviderContainer(
    overrides: [
      bootProvider.overrideWithValue(
        Boot(
          gym: ref.read(gymProvider),
          session: ref.read(sessionProvider),
          vault: MemoryVault(),
        ),
      ),
    ],
  );
  try {
    return saveWorkout(copy.read(gymProvider.notifier), w);
  } finally {
    copy.dispose();
  }
}
