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

  Future<void> _pickTrainer(BuildContext context, WidgetRef ref) async {
    final gym = ref.read(gymProvider);
    final coach = await pickPerson(
      context,
      title: 'Who trains ${who.firstName}?',
      people: gym.withRole(Role.trainer),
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
    final profile = ref.watch(gymProvider.select((g) => g.profileOf(who.id)));
    final coach = ref.watch(
      gymProvider.select((g) => g.personOrNull(profile.trainerId)),
    );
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
          KRow(
            title: coach?.name ?? 'No trainer yet',
            subtitle: coach == null
                ? 'Pick one who fits'
                : 'Trains ${who.firstName}',
            leading: coach == null
                ? const IconWell(Ph.timerFill, size: 44)
                : PersonAvatar(look: coach.look),
            onTap: edits ? () => _pickTrainer(context, ref) : null,
          ),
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
