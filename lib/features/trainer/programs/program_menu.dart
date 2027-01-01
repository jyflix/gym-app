import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

enum ProgramChoice { copy, delete }

/// Whether [me] may change [p]: it is their own, or whoever wrote it has left.
bool ownsProgram(GymState gym, String me, Program p) =>
    p.authorId == me || !gym.person(p.authorId).active;

/// How many people train by [id].
int followersOf(GymState gym, String id) =>
    gym.assignments.values.where((a) => a.programId == id).length;

/// What can be done with a programme besides opening it.
Future<ProgramChoice?> showProgramMenu(
  BuildContext context,
  WidgetRef ref,
  Program p, {
  required bool mine,
}) {
  final n = followersOf(ref.read(gymProvider), p.id);
  return showKSheet<ProgramChoice>(
    context,
    title: p.name,
    builder: (context) => KGroup(
      indent: 70,
      children: [
        KRow(
          title: 'Duplicate',
          subtitle: mine
              ? 'Start the next one from this'
              : 'Your own copy, to change as you like',
          leading: const IconWell(Ph.copy),
          showCaret: false,
          onTap: () => Navigator.pop(context, ProgramChoice.copy),
        ),
        if (mine)
          KRow(
            title: 'Delete',
            subtitle: n == 0
                ? 'Nobody follows it'
                : '${Fmt.count(n, 'person follows', 'people follow')} it, so it has to stay',
            leading: IconWell(Ph.trash, tone: n == 0 ? Tone.bad : Tone.neutral),
            showCaret: false,
            onTap: () => Navigator.pop(context, ProgramChoice.delete),
          ),
      ],
    ),
  );
}

/// "Full body copy", then "Full body copy 2".
String copyName(Iterable<String> taken, String name) {
  final base = '${name.replaceFirst(RegExp(r' copy( \d+)?$'), '')} copy';
  if (!taken.contains(base)) return base;
  var n = 2;
  while (taken.contains('$base $n')) {
    n++;
  }
  return '$base $n';
}

/// Puts a copy of [p] on the signed-in trainer's shelf. A copy is for everyone,
/// also when the original was written for one client. Returns its id.
String? copyProgram(BuildContext context, WidgetRef ref, Program p) {
  final store = ref.read(gymProvider.notifier);
  final gym = ref.read(gymProvider);
  final me = ref.read(sessionProvider).personId ?? '';
  final name = copyName([for (final x in gym.programs) x.name], p.name);
  String? id;
  attempt(
    context,
    () => id = store.saveProgram(
      Program(
        id: '',
        name: name,
        blurb: p.blurb,
        authorId: me,
        goal: p.goal,
        level: p.level,
        weeks: p.weeks,
        days: p.days,
      ),
    ),
    done: '$name is on your shelf',
    icon: Ph.copy,
    action: 'Undo',
    onAction: () {
      if (id case final id?) store.deleteProgram(id);
    },
  );
  return id;
}

/// Deletes [p] after asking. While someone follows it, the club's rule says no.
/// Returns whether it is gone.
Future<bool> deleteProgram(
  BuildContext context,
  WidgetRef ref,
  Program p,
) async {
  final store = ref.read(gymProvider.notifier);
  if (followersOf(ref.read(gymProvider), p.id) == 0) {
    final sure = await confirmSheet(
      context,
      title: 'Delete ${p.name}?',
      body: 'Nobody follows it. Workouts people did with it stay in their history.',
      confirm: 'Delete it',
    );
    if (!sure || !context.mounted) return false;
  }
  return attempt(
    context,
    () => store.deleteProgram(p.id),
    done: '${p.name} is gone',
    icon: Ph.trash,
  );
}
