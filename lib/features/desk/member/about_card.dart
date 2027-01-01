import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import 'edit_sheet.dart';

/// Who looks after them, how to reach them, and what the team should know.
class AboutCard extends ConsumerWidget {
  const AboutCard({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(gymProvider.select((g) => g.profileOf(who.id)));
    final edits = ref.watch(canProvider(Permission.editMembers));
    final contacts = ref.watch(canProvider(Permission.viewContacts));
    final facts = [
      (Ph.targetFill, profile.goal.label, 'Goal'),
      if (contacts && who.phone.isNotEmpty) (Ph.phoneFill, who.phone, 'Mobile'),
      if (contacts && who.email.isNotEmpty)
        (Ph.envelopeSimpleFill, who.email, 'Email'),
      if (contacts && profile.emergency.isNotEmpty)
        (Ph.firstAidKitFill, profile.emergency, 'In an emergency'),
      if (profile.notes.isNotEmpty) (Ph.noteFill, profile.notes, 'Notes'),
    ];
    return Section(
      title: 'About ${who.firstName}',
      action: edits ? 'Edit' : null,
      onAction: () => editMember(context, ref, who),
      child: KGroup(
        indent: 72,
        children: [
          for (final role in const [Role.trainer, Role.nutritionist])
            _CoachRow(who: who, role: role),
          for (final (icon, value, name) in facts)
            KRow(
              title: value,
              subtitle: name,
              leading: IconWell(icon, size: 44),
            ),
        ],
      ),
    );
  }
}

/// Who does [role] for a member. A tap picks somebody else.
class _CoachRow extends ConsumerWidget {
  const _CoachRow({required this.who, required this.role});

  final Person who;
  final Role role;

  bool get _food => role == Role.nutritionist;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final gym = ref.read(gymProvider);
    final coach = await pickPerson(
      context,
      title: _food
          ? 'Who helps ${who.firstName} with food?'
          : 'Who trains ${who.firstName}?',
      people: gym.withRole(role),
      note: (p) => gym.staff[p.id]?.title,
    );
    if (coach == null || !context.mounted) return;
    attempt(
      context,
      () => ref.read(gymProvider.notifier).assignCoach(who.id, coach.id),
      done: '${coach.firstName} looks after ${who.firstName} now',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Someone who left, or has another job now, looks after nobody.
    final coach = ref.watch(
      gymProvider.select((g) {
        final profile = g.profileOf(who.id);
        final id = _food ? profile.nutritionistId : profile.trainerId;
        return g.withRole(role).where((p) => p.id == id).firstOrNull;
      }),
    );
    final picks =
        ref.watch(canProvider(Permission.editMembers)) &&
        ref.watch(gymProvider.select((g) => g.withRole(role).isNotEmpty));
    return KRow(
      title:
          coach?.name ?? (_food ? 'No nutritionist yet' : 'No trainer yet'),
      subtitle: switch (coach) {
        null => picks ? 'Pick one who fits' : null,
        _ when _food => 'Helps ${who.firstName} with food',
        _ => 'Trains ${who.firstName}',
      },
      leading: coach == null
          ? IconWell(_food ? Ph.carrotFill : Ph.timerFill, size: 44)
          : PersonAvatar(look: coach.look),
      onTap: picks ? () => _pick(context, ref) : null,
    );
  }
}
