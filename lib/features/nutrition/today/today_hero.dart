import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../log/open_client.dart';
import '../log/words.dart';
import 'client_table.dart';

/// Whose food to look at: everyone with something new sits around a dinner
/// plate, and the one at the front is the one to start with.
class TodayHero extends ConsumerStatefulWidget {
  const TodayHero({super.key, required this.staffId});

  final String staffId;

  @override
  ConsumerState<TodayHero> createState() => _TodayHeroState();
}

class _TodayHeroState extends ConsumerState<TodayHero> {
  final _front = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _front.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(canProvider(Permission.viewMeals))) return const _Closed();
    final clients = ref.watch(clientLogsProvider(logKey(widget.staffId)));
    final guests = waiting(clients);
    final active = clients.where((c) => !c.isQuiet || c.unseen > 0).length;
    final width = MediaQuery.sizeOf(context).width;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ClientTable(
              guests: [
                for (final c in guests)
                  (
                    id: c.id,
                    look: c.who.look,
                    label:
                        '${c.who.name}, ${Fmt.count(c.unseen, 'day')} of food',
                  ),
              ],
              done: active == 0 ? 1 : 1 - guests.length / active,
              front: _front,
              onOpen: (id) => openClient(context, id, from: 'table-$id'),
              size: math.min(width - 56, 330),
            ),
          ),
          const V(14),
          ValueListenableBuilder(
            valueListenable: _front,
            builder: (context, id, _) {
              final who = clients.where((c) => c.id == id).firstOrNull;
              return _Front(
                client: who,
                nobody: clients.isEmpty,
                onOpen: who == null
                    ? () => context.go('/nutrition/clients')
                    : () =>
                          openClient(context, who.id, from: 'table-${who.id}'),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Who sits at the front, what there is to know, and the way in.
class _Front extends StatelessWidget {
  const _Front({
    required this.client,
    required this.nobody,
    required this.onOpen,
  });

  /// Null when the table is empty.
  final ClientLog? client;

  /// There are no clients at all.
  final bool nobody;
  final VoidCallback onOpen;

  static String _portion(int days) => switch (days) {
    0 => 'All caught up.',
    >= logDays => 'A week of food.',
    _ => '${Fmt.count(days, 'day')} of food.',
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = client;
    final (title, detail) = switch (c) {
      null when nobody => (
        'No clients yet',
        'The front desk pairs people with you. Once they log food, they sit down here.',
      ),
      null => (
        'Everyone is reviewed',
        'Clients come back to the table when they log something new.',
      ),
      _ => (c.who.name, '${_portion(c.unseen)} ${weekText(c)}.'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(78),
          ),
          child: AnimatedSwitcher(
            duration: Motion.base,
            reverseDuration: const Duration(milliseconds: 90),
            switchInCurve: Motion.enter,
            layoutBuilder: (child, old) => Stack(
              alignment: Alignment.topCenter,
              children: [...old, ?child],
            ),
            child: Column(
              key: ValueKey(title),
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KType.title.size(25).tint(k.onFloor),
                ),
                const V(3),
                Text(
                  detail,
                  textAlign: TextAlign.center,
                  style: KType.body.tint(k.onFloorMuted),
                ),
              ],
            ),
          ),
        ),
        const V(14),
        KButton(
          c == null ? 'All clients' : 'See what ${c.who.firstName} ate',
          kind: c == null ? KButtonKind.floorQuiet : KButtonKind.floor,
          expand: true,
          onPressed: onOpen,
        ),
      ],
    );
  }
}

/// The owner switched food logs off for this role.
class _Closed extends StatelessWidget {
  const _Closed();

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18, bottom: 4),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: k.floorRaised,
              shape: BoxShape.circle,
            ),
            child: Icon(Ph.lockKeyFill, size: 25, color: k.floorAccent),
          ),
          const H(Gap.lg),
          Expanded(
            child: Text(
              'You can\'t see food logs right now. The owner can switch that on under Control, Roles.',
              style: KType.body.tint(k.onFloor),
            ),
          ),
        ],
      ),
    );
  }
}
