import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'client_board.dart';
import 'client_row.dart';
import 'first_in_line.dart';
import 'glide.dart';

/// Everyone this trainer looks after, as a line: who needs them most stands in
/// front, the rest follow by their next session.
class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  String _query = '';

  /// People who were sent to the back of the line, in that order.
  final List<String> _later = [];

  /// The list has been on screen, so rows that join it from now on are late.
  bool _seen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _seen = true);
  }

  /// Waiting clients in the order they are shown.
  List<Glance> _line(ClientBoard board) {
    int place(Glance c) => _later.indexOf(c.who.id);
    final waiting = board.waiting;
    return [
      for (final c in waiting)
        if (place(c) < 0) c,
      ...[
        for (final c in waiting)
          if (place(c) >= 0) c,
      ]..sort((a, b) => place(a).compareTo(place(b))),
    ];
  }

  void _sendBack(String id) => setState(
    () => _later
      ..remove(id)
      ..add(id),
  );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final board = ref.watch(clientBoardProvider(me.id));
    if (board.clients.isEmpty) return const _NoClients();

    final line = _line(board);
    final first = line.firstOrNull;
    final q = _query.trim().toLowerCase();
    final shown = [
      for (final c in [
        ...line,
        for (final c in board.clients)
          if (c.need == null) c,
      ])
        if (q.isEmpty
            ? c.who.id != first?.who.id
            : c.who.name.toLowerCase().contains(q))
          c,
    ];
    return KScreen(
      title: 'Clients',
      subtitle: switch (line.length) {
        0 => 'All ${board.clients.length} are on track.',
        1 => 'One of ${board.clients.length} needs you.',
        final n => '$n of ${board.clients.length} need you.',
      },
      leading: const MeButton(),
      actions: [bell(context, ref)],
      hero: first == null
          ? _AllGood(clients: board.clients.length)
          : FirstInLine(
              client: first,
              more: line.length > 1,
              onlyOne: q.isEmpty,
              onLater: () => _sendBack(first.who.id),
            ),
      children: [
        if (board.clients.length > 1)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              KSearchField(
                hint: 'Find a client',
                onChanged: (v) => setState(() => _query = v),
              ),
              const V(Gap.sm),
              for (final c in shown)
                Glide(
                  key: ValueKey(c.who.id),
                  late: _seen,
                  child: ClientRow(
                    client: c,
                    onTap: () => context.push('/trainer/client/${c.who.id}'),
                  ),
                ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.xl),
                  child: Text(
                    'None of your clients is called "${_query.trim()}".',
                    textAlign: TextAlign.center,
                    style: KType.body.tint(context.k.muted),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Nobody is waiting: every client is a plate on the bar.
class _AllGood extends StatelessWidget {
  const _AllGood({required this.clients});

  final int clients;

  @override
  Widget build(BuildContext context) {
    final side = (clients / 2).ceil().clamp(1, 7);
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20, bottom: 6),
      child: Barbell(
        perSide: List.filled(side, 20),
        colors: List.filled(side, context.k.plate),
        height: 104,
      ),
    );
  }
}

/// The first day of a new trainer.
class _NoClients extends StatelessWidget {
  const _NoClients();

  @override
  Widget build(BuildContext context) => KScreen(
    title: 'Clients',
    leading: const MeButton(),
    children: [
      EmptyState(
        title: 'No clients yet',
        body: 'The front desk pairs people with you. Set your hours first, so they can book a session right away.',
        action: 'Set your hours',
        onAction: () => context.push('/trainer/hours'),
      ),
    ],
  );
}
