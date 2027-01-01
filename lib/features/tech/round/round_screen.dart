import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../jobs/slot.dart';
import '../report_sheet.dart';
import 'check_card.dart';
import 'round.dart';
import 'round_bar.dart';

/// The daily walk through the club. One check is open at a time, always in the
/// same place under the thumb. Every two of them load a plate.
class RoundScreen extends ConsumerStatefulWidget {
  const RoundScreen({super.key});

  @override
  ConsumerState<RoundScreen> createState() => _RoundScreenState();
}

class _RoundScreenState extends ConsumerState<RoundScreen> {
  final _bar = GlobalKey();

  /// A check opened out of turn.
  String? _picked;

  /// The check ticked last.
  String? _fresh;

  void _tick(RoundCheck check) {
    final done = check.doneOn(now());
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).tickRound(check.id),
    );
    if (!ok) return;
    setState(() {
      _picked = null;
      _fresh = done ? null : check.id;
    });
  }

  Future<void> _trouble(RoundCheck check) async {
    final reported = await reportHere(
      context,
      ref,
      zone: check.zone,
      words: troubleWith(check),
    );
    if (!reported || !mounted) return;
    // It has been looked at, and the rest is a job now.
    final now = ref.read(gymProvider).rounds;
    final same = now.where((c) => c.id == check.id).firstOrNull;
    if (same != null && !Round.of(now).isDone(same)) _tick(same);
  }

  void _clap() {
    final bar = _bar.currentContext;
    if (bar != null && bar.mounted) ChalkLayer.clapFrom(bar, power: 1.6);
  }

  @override
  Widget build(BuildContext context) {
    final actions = [bell(context, ref)];
    if (!ref.watch(canProvider(Permission.manageTickets))) {
      return KScreen(
        title: 'Daily round',
        leading: const MeButton(),
        actions: actions,
        children: const [
          Needs(Permission.manageTickets, child: SizedBox.shrink()),
        ],
      );
    }
    // Every check starts over in the morning.
    ref.watch(gymProvider.select((_) => dayOf(now())));
    final round = Round.of(ref.watch(gymProvider.select((g) => g.rounds)));
    final canReport = ref.watch(canProvider(Permission.reportIssues));
    final left = round.left;
    final open =
        left.where((c) => c.id == _picked).firstOrNull ?? left.firstOrNull;
    final queue = [?open, ...left.where((c) => c.id != open?.id)];
    final gutter = KScreen.pagePadding(context);

    Widget place(RoundCheck c, int i, {required double gap}) => Slot(
      key: ValueKey(c.id),
      child: Reveal(
        index: i,
        child: Padding(
          padding: EdgeInsets.only(top: gap),
          child: c.id == open?.id
              ? OpenCheck(
                  check: c,
                  onGood: () => _tick(c),
                  onTrouble: canReport ? () => _trouble(c) : null,
                )
              : CheckLine(
                  check: c,
                  done: round.isDone(c),
                  fresh: c.id == _fresh,
                  onOpen: round.isDone(c)
                      ? null
                      : () => setState(() => _picked = c.id),
                  onTick: () => _tick(c),
                ),
        ),
      ),
    );

    return KScreen(
      title: round.title,
      subtitle: round.subtitle,
      leading: const MeButton(),
      actions: actions,
      hero: Padding(
        padding: gutter.copyWith(top: 24, bottom: 4),
        child: RoundBar(
          key: _bar,
          done: round.started ? round.done : round.before?.done ?? 0,
          total: round.checks.length,
          resting: !round.started,
          onClosed: _clap,
        ),
      ),
      slivers: [
        SliverPadding(
          padding: gutter,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (round.complete)
                  const Slot(key: ValueKey('over'), child: _Over()),
                for (final (i, c) in queue.indexed)
                  place(c, i, gap: _gap(queue, i)),
                if (round.started)
                  Slot(
                    key: const ValueKey('done'),
                    child: Reveal(
                      index: queue.length,
                      child: const Padding(
                        padding: EdgeInsets.only(top: Gap.xl, bottom: Gap.xs),
                        child: SectionTitle('Done'),
                      ),
                    ),
                  ),
                for (final (i, c) in round.ticked.indexed)
                  place(c, queue.length + i, gap: i == 0 ? 0 : Gap.xs),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Checks in one zone stand close together.
  double _gap(List<RoundCheck> queue, int i) => i == 0
      ? 0
      : i == 1 || queue[i - 1].zone != queue[i].zone
      ? Gap.md
      : Gap.xs;
}

/// What comes after the round.
class _Over extends ConsumerWidget {
  const _Over();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(
      gymProvider.select((g) => g.tickets.where((t) => t.isOpen).length),
    );
    return Reveal(
      child: KButton(
        open == 0 ? 'Look at the machines' : 'On to the jobs',
        trailing: Ph.arrowRight,
        expand: true,
        onPressed: () =>
            context.go(open == 0 ? '/tech/machines' : '/tech/jobs'),
      ),
    );
  }
}
