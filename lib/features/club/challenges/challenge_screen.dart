import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../app/new_day.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../standings.dart';
import 'challenge_words.dart';
import 'loading_bar.dart';
import 'race.dart';

/// One challenge: your bar, and everyone's way so far. The days play by once,
/// and people overtake each other until they stand where they are today.
class ChallengeScreen extends ConsumerStatefulWidget {
  const ChallengeScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends ConsumerState<ChallengeScreen>
    with RowInView, NewDay {
  Race? _race;

  /// The day that is shown. The last one is today.
  int _day = 0;
  Timer? _next;
  final _bar = GlobalKey();

  Challenge? _find(GymState g) =>
      g.challenges.where((c) => c.id == widget.id).firstOrNull;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_race == null) _load(play: true);
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _load({bool play = false}) {
    final gym = ref.read(gymProvider);
    final c = _find(gym);
    if (c == null) return;
    final race = _race = Race.of(gym, c);
    if (play && race.days.length > 1 && !Motion.reduced(context)) {
      _day = 0;
      _next?.cancel();
      _next = Timer(const Duration(milliseconds: 650), _step);
    } else {
      _next?.cancel();
      _day = race.days.length - 1;
    }
    lookSoon();
  }

  /// Takes in what has happened since, without starting over.
  void _refresh() {
    final gym = ref.read(gymProvider);
    final c = _find(gym);
    final race = _race;
    if (c == null || race == null) return;
    final today = _day == race.days.length - 1;
    _race = Race.of(gym, c);
    if (today) _day = _race!.days.length - 1;
    lookSoon();
  }

  /// Changes whenever someone in [c] may have moved up.
  static int _pulse(GymState g, Challenge? c) => switch (c?.metric) {
    null => 0,
    ChallengeMetric.visits => {
      for (final v in g.visits.takeWhile((v) => sameDay(v.inAt, now())))
        if (c!.joined.contains(v.personId)) v.personId,
    }.length,
    ChallengeMetric.classes => identityHashCode(g.sessions),
    ChallengeMetric.volume || ChallengeMetric.minutes => g.workouts.length,
  };

  /// Turns the page to the next day. Long challenges turn faster.
  void _step() {
    final last = _race!.days.length - 1;
    if (!mounted || _day >= last) return;
    setState(() => _day++);
    lookSoon();
    if (_day == last) return;
    _next = Timer(
      Duration(milliseconds: (2300 / last).round().clamp(60, 240)),
      _step,
    );
  }

  void _toggle(Challenge c, {required bool joined}) {
    final ok = attempt(
      context,
      () => ref.read(gymProvider.notifier).toggleChallenge(c.id),
      done: joined
          ? 'You left ${c.name}. Your numbers stay yours.'
          : 'You are in',
    );
    if (!ok) return;
    if (!joined && _bar.currentContext != null) {
      ChalkLayer.clapFrom(_bar.currentContext!, power: 1.1);
    }
    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final c = ref.watch(gymProvider.select(_find));
    if (me == null) return const SizedBox.shrink();
    if (c == null || _race == null) {
      return const KScreen(
        title: 'Challenge',
        children: [
          EmptyState(
            title: 'This one is gone',
            body: 'The club has taken this challenge down.',
          ),
        ],
      );
    }
    // At midnight the race gets another day.
    if (_race!.days.length != Race.daysOf(c)) _refresh();
    final joined = c.joined.contains(me.id);
    final score = ref.watch(
      gymProvider.select((g) => g.challengeProgress(c, me.id)),
    );
    // The club lives on while you look: whoever walks in now moves up.
    ref.listen(
      gymProvider.select((g) => _pulse(g, _find(g))),
      (_, _) => setState(_refresh),
    );
    final race = _race!;
    final day = math.min(_day, race.days.length - 1);
    final today = day == race.days.length - 1;
    final rows = Standing.rank(
      race.at(day),
      text: (s) => s == 0 ? 'Warming up' : c.amount(s),
      share: (s) => s / c.target,
    );
    final mine = rows.where((r) => r.person.id == me.id).firstOrNull;
    return PinnedPlace(
      away: rowAway,
      row: mine == null
          ? null
          : StandingRow(mine, mine: true, note: _ahead(c, rows, mine)),
      page: KScreen(
        title: c.name,
        subtitle: c.blurb,
        controller: pageScroll,
        hero: _Mine(challenge: c, score: score, joined: joined, bar: _bar),
        bottom: joined || c.isOver
            ? null
            : KButton(
                'Join the challenge',
                expand: true,
                onPressed: () => _toggle(c, joined: false),
              ),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RaceTitle(
                people: c.joined.length,
                day: race.days[day],
                playing: !today,
                onReplay: race.days.length < 2 || Motion.reduced(context)
                    ? null
                    : () => setState(() => _load(play: true)),
              ),
              const V(Gap.md),
              if (rows.isEmpty)
                const EmptyState(
                  title: 'Nobody yet',
                  body: 'Join, and the first plate is yours.',
                )
              else
                StandingsBoard(rows: rows, meId: me.id, myKey: rowKey),
            ],
          ),
          if (joined && !c.isOver)
            Center(
              child: Pressable(
                onTap: () => _toggle(c, joined: true),
                scale: .95,
                radius: 12,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Leave the challenge',
                    style: KType.label.tint(context.k.muted),
                  ),
                ),
              ),
            ),
          if (joined) SizedBox(height: PinnedPlace.room(context) - Gap.xl),
        ],
      ),
    );
  }

  /// How far the next person is.
  String _ahead(Challenge c, List<Standing> rows, Standing mine) {
    Standing? next;
    for (final r in rows) {
      if (r.score > mine.score) next = r;
    }
    if (next == null) return 'Nobody is ahead of you.';
    return '${c.amount(next.score - mine.score)} behind ${next.person.firstName}';
  }
}

/// Counts the people. While the days play by it shows which one it is, then it
/// offers to play them again.
class _RaceTitle extends StatelessWidget {
  const _RaceTitle({
    required this.people,
    required this.day,
    required this.playing,
    required this.onReplay,
  });

  final int people;
  final DateTime day;
  final bool playing;
  final VoidCallback? onReplay;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        Expanded(
          child: Text(
            Fmt.count(people, 'person', 'people'),
            style: KType.title.tint(k.ink),
          ),
        ),
        if (playing)
          Text(Fmt.date(day), style: KType.label.tabular.tint(k.muted))
        else if (onReplay != null)
          Pressable(
            onTap: onReplay,
            scale: .94,
            radius: 12,
            label: 'Play the days again',
            child: SizedBox(
              height: 44,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Ph.arrowCounterClockwise, size: 15, color: k.accentInk),
                  const H(6),
                  Text('Watch again', style: KType.label.tint(k.accentInk)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Your own bar on the gym floor, and what is still missing.
class _Mine extends StatelessWidget {
  const _Mine({
    required this.challenge,
    required this.score,
    required this.joined,
    required this.bar,
  });

  final Challenge challenge;
  final int score;
  final bool joined;
  final Key bar;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = challenge;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LoadingBar(
            key: bar,
            value: joined ? score / c.target : 0,
            plates: c.slots,
            height: 92,
            onFloor: true,
            label: joined ? 'You have ${c.progress(score)}' : 'Your bar',
          ),
          const V(18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  joined ? c.progress(score) : c.amount(c.target),
                  style: KType.title.tint(k.onFloor),
                ),
              ),
              const H(Gap.md),
              Text(c.timeLeft, style: KType.label.tint(k.onFloorMuted)),
            ],
          ),
          const V(4),
          Text(
            joined
                ? c.pace(score)
                : score > 0
                ? 'You already have ${c.amount(score)}. Join to make it count.'
                : 'Join, and everything since ${Fmt.date(c.start)} counts.',
            style: KType.body.tint(k.onFloorMuted),
          ),
        ],
      ),
    );
  }
}
