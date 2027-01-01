import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/person_picker.dart';
import '../log/client_log.dart';
import '../log/day_dots.dart';
import '../log/open_client.dart';
import '../log/words.dart';
import 'client_row.dart';

/// Everyone this nutritionist looks after, the ones who need something first.
class NutritionClientsScreen extends ConsumerStatefulWidget {
  const NutritionClientsScreen({super.key});

  @override
  ConsumerState<NutritionClientsScreen> createState() =>
      _NutritionClientsScreenState();
}

class _NutritionClientsScreenState
    extends ConsumerState<NutritionClientsScreen> {
  String _query = '';

  /// The list has been on screen, so rows that join it from now on are late.
  bool _seen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _seen = true);
  }

  Future<void> _add(Person me) async {
    final gym = ref.read(gymProvider);
    // Someone who left or has another job now looks after nobody.
    final team = {for (final p in gym.withRole(Role.nutritionist)) p.id};
    final free = [
      for (final p in gym.members)
        if (!team.contains(gym.profileOf(p.id).nutritionistId)) p,
    ]..sort((a, b) => a.name.compareTo(b.name));
    final who = await pickPerson(
      context,
      title: 'Who do you take on?',
      people: free,
      note: (p) => goalWords(gym.profileOf(p.id)),
      empty: free.isEmpty
          ? 'Every member has a nutritionist.'
          : 'Nobody by that name without a nutritionist.',
    );
    if (who == null || !mounted) return;
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).assignCoach(who.id, me.id),
      done: '${who.firstName} is your client now',
    );
    if (ok && mounted) openClient(context, who.id);
  }

  /// Most urgent first, and of those the ones furthest from their plan.
  static int _byNeed(ClientLog a, ClientLog b) {
    final need = needOf(a)!.index.compareTo(needOf(b)!.index);
    if (need != 0) return need;
    final off = (a.average ?? 0).compareTo(b.average ?? 0);
    return off != 0 ? off : a.who.name.compareTo(b.who.name);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final clients = ref.watch(clientLogsProvider(logKey(me.id)));
    final meals = ref.watch(canProvider(Permission.viewMeals));
    final weight = ref.watch(canProvider(Permission.viewProgress));
    final adds =
        ref.watch(canProvider(Permission.editMembers)) &&
        ref.watch(canProvider(Permission.viewMembers));
    final notifications = bell(context, ref);

    final needy = meals
        ? ([
            for (final c in clients)
              if (needOf(c) != null) c,
          ]..sort(_byNeed))
        : const <ClientLog>[];
    final fine = [
      for (final c in clients)
        if (!needy.contains(c)) c,
    ];
    final q = _query.trim().toLowerCase();
    bool found(ClientLog c) => c.who.name.toLowerCase().contains(q);

    Widget row(ClientLog c) => Glide(
      key: ValueKey(c.id),
      late: _seen,
      child: ClientRow(log: c, seesMeals: meals, seesWeight: weight),
    );
    final rows = [
      if (q.isNotEmpty) ...[
        for (final c in [...needy, ...fine])
          if (found(c)) row(c),
      ] else ...[
        if (needy.isNotEmpty) ...[
          _Head('Need you', week: meals, key: const ValueKey('needy')),
          for (final c in needy) row(c),
        ],
        if (fine.isNotEmpty) ...[
          if (needy.isNotEmpty) const V(Gap.lg, key: ValueKey('gap')),
          _Head(
            needy.isEmpty ? 'Everyone' : 'Doing fine',
            week: meals && needy.isEmpty,
            key: const ValueKey('fine'),
          ),
          for (final c in fine) row(c),
        ],
        if (meals)
          Padding(
            key: const ValueKey('legend'),
            padding: const EdgeInsets.only(top: Gap.lg),
            child: Text(
              'The bigger the dot, the closer the day was to plan.',
              textAlign: TextAlign.end,
              style: KType.caption.tint(context.k.faint),
            ),
          ),
      ],
    ];
    return KScreen(
      title: 'Clients',
      subtitle: switch (needy.length) {
        _ when clients.isEmpty || !meals => null,
        0 when clients.length == 1 => 'Nothing to worry about.',
        0 => 'All ${clients.length} are close to their plan.',
        final n => '$n of ${clients.length} need you.',
      },
      leading: const MeButton(),
      actions: [
        if (adds) BarAction(Ph.userPlus, 'Add a client', () => _add(me)),
        notifications,
      ],
      gap: Gap.lg,
      children: [
        if (clients.isEmpty)
          EmptyState(
            title: 'No clients yet',
            body: adds ? 'Take on a member who has no nutritionist.' : 'The front desk pairs members with you. They show up here right away.',
            action: adds ? 'Add a client' : null,
            onAction: adds ? () => _add(me) : null,
          )
        else ...[
          KSearchField(
            hint: 'Find a client',
            onChanged: (v) => setState(() => _query = v),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows.isNotEmpty
                ? rows
                : [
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
      ],
    );
  }
}

/// Name of a group, with the days of the week over the dots below.
class _Head extends StatelessWidget {
  const _Head(this.title, {super.key, required this.week});

  final String title;
  final bool week;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final step = WeekDots.stepOf(ClientRow.dotSize(context));
    final t = now();
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: SectionTitle(title)),
          if (week)
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    for (var ago = logDays; ago >= 1; ago--)
                      SizedBox(
                        width: step,
                        child: Text(
                          Fmt.shortWeekday(
                            DateTime(t.year, t.month, t.day - ago),
                          ).substring(0, 1),
                          textAlign: TextAlign.center,
                          textScaler: TextScaler.noScaling,
                          style: KType.micro.tint(k.muted),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
