import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/call.dart';
import 'client_hero.dart';
import 'history_pane.dart';
import 'plan_pane.dart';
import 'progress_pane.dart';

/// The parts of a client's page.
enum ClientPane {
  plan('Plan'),
  progress('Progress'),
  history('History');

  const ClientPane(this.label);

  final String label;

  static ClientPane of(String? name) =>
      values.where((p) => p.name == name).firstOrNull ?? plan;
}

/// Everything that helps to coach one person.
class ClientScreen extends ConsumerStatefulWidget {
  const ClientScreen({
    super.key,
    required this.id,
    this.pane = ClientPane.plan,
  });

  final String id;

  /// The part to open first.
  final ClientPane pane;

  @override
  ConsumerState<ClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends ConsumerState<ClientScreen> {
  late ClientPane _pane = widget.pane;

  /// Which side the next part comes in from.
  double _side = 1;

  void _open(ClientPane pane) {
    if (pane == _pane) return;
    setState(() {
      _side = pane.index > _pane.index ? 1 : -1;
      _pane = pane;
    });
  }

  @override
  Widget build(BuildContext context) {
    final who = ref.watch(gymProvider.select((g) => g.personOrNull(widget.id)));
    if (who == null || who.role.isStaff) return const _Gone();
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final mine = ref.watch(
      gymProvider.select((g) => g.profileOf(who.id).trainerId == me),
    );
    if (!mine && !ref.watch(canProvider(Permission.viewMembers))) {
      return const KScreen(
        children: [Needs(Permission.viewMembers, child: SizedBox.shrink())],
      );
    }
    final age = ref.watch(
      gymProvider.select((g) => now().year - g.profileOf(who.id).birthYear),
    );
    final goal = ref.watch(
      gymProvider.select((g) => g.profileOf(who.id).goal.label),
    );
    final level = ref.watch(
      gymProvider.select((g) => g.profileOf(who.id).level.short),
    );
    final calls =
        who.phone.isNotEmpty && ref.watch(canProvider(Permission.viewContacts));
    return KScreen(
      title: who.name,
      subtitle: '$goal, ${level.toLowerCase()}, $age years old',
      actions: [
        if (calls)
          BarAction(
            Ph.phone,
            'Call ${who.firstName}',
            () => callNumber(
              context,
              name: who.firstName,
              phone: who.phone,
            ),
          ),
        BarAction(
          Ph.chatCircle,
          'Write to ${who.firstName}',
          () => context.push('/chat/${who.id}'),
        ),
      ],
      hero: ClientHero(who: who),
      children: [
        KSegmented<ClientPane>(
          options: ClientPane.values,
          value: _pane,
          labelOf: (p) => p.label,
          onChanged: _open,
        ),
        Reveal(
          key: ValueKey(_pane),
          from: Offset(44 * _side, 0),
          scale: 1,
          child: switch (_pane) {
            ClientPane.plan => PlanPane(who: who),
            ClientPane.progress => Needs(
              Permission.viewProgress,
              child: ProgressPane(who: who),
            ),
            ClientPane.history => Needs(
              Permission.viewProgress,
              child: HistoryPane(who: who),
            ),
          },
        ),
      ],
    );
  }
}

class _Gone extends StatelessWidget {
  const _Gone();

  @override
  Widget build(BuildContext context) => KScreen(
    children: [
      EmptyState(
        title: 'No such client',
        body: 'This account was closed or is not a member.',
        action: 'All clients',
        onAction: () => context.go('/trainer/clients'),
      ),
    ],
  );
}
