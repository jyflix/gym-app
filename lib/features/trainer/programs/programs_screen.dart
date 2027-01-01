import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../roster/roster_state.dart';
import 'assign_sheet.dart';
import 'empty_shelf.dart';
import 'program_menu.dart';
import 'shelf_card.dart';

/// The trainer's shelf: every programme with its days as plates, and who trains
/// by it.
class ProgramsScreen extends ConsumerStatefulWidget {
  const ProgramsScreen({super.key});

  @override
  ConsumerState<ProgramsScreen> createState() => _ProgramsScreenState();
}

class _ProgramsScreenState extends ConsumerState<ProgramsScreen> {
  void _open(Program p) => context.push('/trainer/program/${p.id}');

  Future<void> _more(Program p, {required bool mine}) async {
    final choice = await showProgramMenu(context, ref, p, mine: mine);
    if (choice == null || !mounted) return;
    switch (choice) {
      case ProgramChoice.copy:
        copyProgram(context, ref, p);
      case ProgramChoice.delete:
        await deleteProgram(context, ref, p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final writes = ref.watch(canProvider(Permission.writePrograms));
    ref
      ..watch(gymProvider.select((g) => g.programs))
      ..watch(gymProvider.select((g) => g.assignments))
      ..watch(gymProvider.select((g) => g.people));
    final gym = ref.read(gymProvider);
    final mine = <Program>[];
    final club = <Program>[];
    for (final p in gym.programs) {
      if (ownsProgram(gym, me, p)) {
        mine.add(p);
      } else if (p.forMember == null) {
        club.add(p);
      }
    }
    // What a trainer wrote for everyone comes before what is for one person.
    mine.sort(
      (a, b) =>
          (a.forMember == null ? 0 : 1).compareTo(b.forMember == null ? 0 : 1),
    );
    final clients = gym.clientsOf(me);
    final without = [
      for (final c in clients)
        if (gym.programOf(c.id) == null) c.firstName,
    ];

    Widget card(Program p, {required bool own}) => ShelfCard(
      key: ValueKey(p.id),
      program: p,
      followers: _followers(gym, p, me),
      author: own ? null : gym.person(p.authorId),
      only: p.forMember == null ? null : gym.person(p.forMember!),
      onOpen: () => _open(p),
      onAssign: writes ? () => assignProgram(context, ref, p) : null,
      onMore: writes ? () => _more(p, mine: own) : null,
    );

    return KScreen(
      title: 'Programmes',
      subtitle: clients.isEmpty
          ? 'What the club trains by.'
          : without.isEmpty
          ? 'All of your clients have one.'
          : '${someOf(without)} ${without.length == 1 ? 'has' : 'have'} none yet.',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: writes
          ? EmptyShelf(onTap: () => context.push('/trainer/program/new'))
          : null,
      gap: Gap.md,
      children: [
        if (mine.isNotEmpty) const SectionTitle('Yours'),
        for (final p in mine) card(p, own: true),
        if (club.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(top: Gap.md),
            child: SectionTitle('From the club'),
          ),
          for (final p in club) card(p, own: false),
        ],
        if (mine.isEmpty && club.isEmpty)
          const EmptyState(
            title: 'The shelf is empty',
            body: 'Write the first programme, and your clients can train by it today.',
          ),
      ],
    );
  }

  /// People who train by [p], your own clients first.
  List<Person> _followers(GymState gym, Program p, String me) {
    final all = [
      for (final a in gym.assignments.values)
        if (a.programId == p.id) gym.person(a.memberId),
    ];
    bool yours(Person x) => gym.profileOf(x.id).trainerId == me;
    return [
      for (final x in all)
        if (yours(x)) x,
      for (final x in all)
        if (!yours(x)) x,
    ];
  }
}
