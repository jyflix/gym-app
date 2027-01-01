import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'journey.dart';
import 'late.dart';
import 'mono.dart';
import 'start_hero.dart';
import 'start_made_for_you.dart';
import 'start_steps.dart';
import 'start_ticket.dart';

/// The new user's home: what to do next, and how far they have come.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // A visit that was tomorrow may be today when they come back to the app.
    _life = AppLifecycleListener(onShow: () => setState(() {}));
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Late(
    value: ref.watch(journeyProvider),
    builder: (context, journey) => _Start(journey: journey),
  );
}

class _Start extends ConsumerWidget {
  const _Start({required this.journey});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    final visit = journey.visit;
    final ticket = switch (visit) {
      VisitStage.planned || VisitStage.today || VisitStage.missed => true,
      _ => false,
    };
    return KScreen(
      title: 'Hello, ${me.firstName}',
      subtitle: switch (journey.plates) {
        _ when visit == VisitStage.inside => 'Good to have you here.',
        0 => 'Four steps and the bar is loaded.',
        1 => 'One plate on, three to go.',
        2 => 'Two plates on, two to go.',
        _ => 'One plate to go, and it is a green one.',
      },
      leading: const Mono(child: MeButton()),
      actions: [bell(context, ref), ?_chat(context, ref, me.id)],
      hero: Padding(
        padding: KScreen.pagePadding(context),
        child: StartHero(
          plates: journey.plates,
          ticket: ticket ? StartTicket(journey: journey) : null,
        ),
      ),
      children: [
        if (visit == VisitStage.inside) const InsideCard(),
        StepList(journey: journey),
        if (journey.answered) MadeForYou(memberId: me.id),
        KGroup(
          children: [
            KRow(
              title: 'Calculators',
              subtitle: 'Daily energy, one-rep max, heart zones',
              leading: const IconWell(Ph.calculatorFill),
              onTap: () => context.push('/start/tools'),
            ),
          ],
        ),
      ],
    );
  }

  /// A line to the front desk. Null when nobody works there.
  BarAction? _chat(BuildContext context, WidgetRef ref, String me) {
    ref.watch(gymProvider.select((g) => g.people));
    final unread = ref.watch(gymProvider.select((g) => g.unreadMessages(me)));
    final desk = frontDesk(ref.read(gymProvider), me);
    if (desk == null) return null;
    return BarAction(
      Ph.chatCircleDots,
      'Write to the front desk',
      () => context.push('/chat/${desk.id}'),
      badge: unread,
    );
  }
}
