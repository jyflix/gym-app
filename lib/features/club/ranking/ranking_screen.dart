import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/new_day.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../standings.dart';
import 'podium.dart';

/// How a ranking is counted, in words.
extension _Words on ChallengeMetric {
  String get label => switch (this) {
    ChallengeMetric.visits => 'Visits',
    ChallengeMetric.volume => 'Kilos',
    ChallengeMetric.minutes => 'Minutes',
    ChallengeMetric.classes => 'Classes',
  };

  String amount(int n) => switch (this) {
    ChallengeMetric.visits => Fmt.count(n, 'visit'),
    // Always in tonnes, so people are easy to compare.
    ChallengeMetric.volume => n < 1000 ? '$n kg' : '${Fmt.plain(n / 1000)} t',
    ChallengeMetric.minutes => '${Fmt.number(n)} min',
    ChallengeMetric.classes => Fmt.count(n, 'class', 'classes'),
  };

  /// What to do to get on the list.
  String get start => switch (this) {
    ChallengeMetric.visits => 'One visit gets you in.',
    ChallengeMetric.volume ||
    ChallengeMetric.minutes => 'One workout gets you in.',
    ChallengeMetric.classes => 'One class gets you in.',
  };
}

/// This month's ranking: three plates for the first three, and a short list of
/// those close behind. Nobody further down is put on show.
class RankingScreen extends ConsumerStatefulWidget {
  const RankingScreen({super.key});

  @override
  ConsumerState<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends ConsumerState<RankingScreen>
    with RowInView, NewDay {
  /// How far down the list goes.
  static const _listed = 20;

  ChallengeMetric _metric = ChallengeMetric.visits;
  late DateTime _month = monthOf(now());
  late List<Standing> _all = _rank();
  late final String _meId = ref.read(sessionProvider).personId ?? '';

  @override
  void initState() {
    super.initState();
    lookSoon();
  }

  List<Standing> _rank() {
    final sorted = ref.read(gymProvider).ranking(_metric)
      ..sort((a, b) {
        final by = b.score.compareTo(a.score);
        return by != 0 ? by : a.person.name.compareTo(b.person.name);
      });
    return Standing.rank(sorted, text: _metric.amount);
  }

  void _pick(ChallengeMetric metric) {
    if (metric == _metric) return;
    setState(() {
      _metric = metric;
      _all = _rank();
    });
    lookSoon();
  }

  /// Your own line, and what it takes to move up.
  (Standing, String) _mine(Person me) {
    final i = _all.indexWhere((r) => r.person.id == me.id);
    if (i < 0) {
      return (
        Standing(person: me, place: 0, score: 0, text: _metric.amount(0)),
        _metric.start,
      );
    }
    final mine = _all[i];
    Standing? next;
    for (final r in _all.take(i)) {
      if (r.score > mine.score) next = r;
    }
    return (
      mine,
      next == null
          ? 'Nobody is ahead of you.'
          : '${_metric.amount(next.score - mine.score + 1)} to pass ${next.person.firstName}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    if (me == null) return const SizedBox.shrink();
    // The club moves all the time. This page only follows your own numbers.
    final t = now();
    if (monthOf(t) != _month) {
      _month = monthOf(t);
      _all = _rank();
    }
    ref.listen(
      gymProvider.select((g) => g.metricFor(_meId, _metric, monthOf(t), t)),
      (_, _) => setState(() => _all = _rank()),
    );
    final top = _all.take(3).toList();
    final rest = _all.skip(3).take(_listed - 3).toList();
    final (mine, note) = _mine(me);
    final listed =
        mine.score > 0 && _all.take(_listed).any((r) => r.person.id == me.id);
    return PinnedPlace(
      away: rowAway,
      always: !listed,
      row: StandingRow(mine, mine: true, note: note, showPlace: listed),
      page: KScreen(
        title: '${Fmt.month(t)} so far',
        subtitle: 'Everyone starts again on ${_first(t)}.',
        controller: pageScroll,
        hero: Padding(
          padding: KScreen.pagePadding(context).copyWith(top: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Four words have to fit next to each other, also in large text.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.1,
                child: KSegmented(
                  options: const [
                    ChallengeMetric.visits,
                    ChallengeMetric.volume,
                    ChallengeMetric.minutes,
                    ChallengeMetric.classes,
                  ],
                  value: _metric,
                  labelOf: (m) => m.label,
                  onFloor: true,
                  onChanged: _pick,
                ),
              ),
              const V(Gap.lg),
              Podium(top: top, meId: me.id, myKey: rowKey),
            ],
          ),
        ),
        children: [
          if (rest.isNotEmpty)
            Section(
              title: 'Close behind',
              child: StandingsBoard(rows: rest, meId: me.id, myKey: rowKey),
            )
          else
            EmptyState(
              title: 'Still wide open',
              body: top.isEmpty
                  ? 'Nobody has been here this month. A good day to be the first.'
                  : 'There is room next to ${top.first.person.firstName}.',
              action: 'Find a class',
              onAction: () => context.go('/member/classes'),
            ),
          SizedBox(height: PinnedPlace.room(context) - Gap.xl),
        ],
      ),
    );
  }

  static String _first(DateTime t) {
    final next = DateTime(t.year, t.month + 1);
    return '1 ${Fmt.month(next)}';
  }
}
