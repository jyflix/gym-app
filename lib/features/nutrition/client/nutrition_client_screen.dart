import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/call.dart';
import '../log/client_log.dart';
import '../log/words.dart';
import 'client_facts.dart';
import 'client_hero.dart';
import 'day_words.dart';
import 'meals_of_day.dart';
import 'note_sheet.dart';
import 'notes_card.dart';
import 'plan_card.dart';
import 'week_card.dart';

/// One client: a week of plates, what was on them, and a word about it.
class NutritionClientScreen extends ConsumerStatefulWidget {
  const NutritionClientScreen({super.key, required this.id, this.face});

  final String id;

  /// Tag of the portrait that was tapped to get here.
  final String? face;

  @override
  ConsumerState<NutritionClientScreen> createState() =>
      _NutritionClientScreenState();
}

class _NutritionClientScreenState extends ConsumerState<NutritionClientScreen> {
  int? _daysAgo;

  /// A note went out on this visit, so this client is done.
  bool _done = false;

  void _show(int daysAgo) => setState(() => _daysAgo = daysAgo);

  Future<void> _note(ClientLog log, int daysAgo) async {
    final sent = await leaveNote(context, log: log, daysAgo: daysAgo);
    if (sent && mounted) setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final log = ref.watch(clientLogProvider(logKey(widget.id)));
    if (log == null) return const _Gone();
    final meals = ref.watch(canProvider(Permission.viewMeals));
    final daysAgo = _daysAgo ??= firstLook(log);
    return KScreen(
      title: log.who.name,
      subtitle: goalWords(log.profile),
      actions: [
        if (log.who.phone.isNotEmpty &&
            ref.watch(canProvider(Permission.viewContacts)))
          BarAction(
            Ph.phone,
            'Call ${log.who.firstName}',
            () => callNumber(
              context,
              name: log.who.firstName,
              phone: log.who.phone,
            ),
          ),
        BarAction(
          Ph.chatCircle,
          'Write to ${log.who.firstName}',
          () => context.push('/chat/${log.id}'),
        ),
      ],
      hero: ClientHero(
        log: log,
        daysAgo: daysAgo,
        onDay: _show,
        face: widget.face,
      ),
      bottom: !meals
          ? null
          : _NextStep(
              done: _done,
              skip: log.id,
              onNote: () => _note(log, daysAgo),
            ),
      children: [
        if (meals) ...[
          MealsOfDay(log: log, daysAgo: daysAgo),
          WeekCard(log: log, daysAgo: daysAgo, onDay: _show),
        ],
        PlanCard(log: log),
        if (meals) NotesCard(who: log.who),
        ClientFacts(who: log.who),
      ],
    );
  }
}

/// Leave a note. Once it is sent, on to whoever is next at the table.
class _NextStep extends ConsumerWidget {
  const _NextStep({
    required this.done,
    required this.skip,
    required this.onNote,
  });

  final bool done;

  /// The client on this page.
  final String skip;
  final VoidCallback onNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final next = !done
        ? null
        : waiting(ref.watch(clientLogsProvider(logKey(me))))
              .where((c) => c.id != skip)
              .firstOrNull;
    return AnimatedSwitcher(
      duration: Motion.slow,
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      child: next == null
          ? KButton(
              done ? 'Leave another note' : 'Leave a note',
              key: const ValueKey('note'),
              icon: Ph.notePencilFill,
              kind: done ? KButtonKind.tonal : KButtonKind.filled,
              expand: true,
              onPressed: onNote,
            )
          : KButton(
              'Next, ${next.who.firstName}',
              key: const ValueKey('next'),
              trailing: Ph.arrowRight,
              expand: true,
              onPressed: () =>
                  context.pushReplacement('/nutrition/client/${next.id}'),
            ),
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
        onAction: () => context.go('/nutrition/clients'),
      ),
    ],
  );
}
