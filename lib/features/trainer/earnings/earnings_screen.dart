import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'earnings_math.dart';

/// What the trainer earned this month and where it comes from, worked out from
/// the sessions that took place.
class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final work = ref.watch(gymProvider.select((g) => g.staff[me]));
    if (work == null) {
      return const KScreen(
        title: 'Your pay',
        children: [
          EmptyState(
            title: 'Nothing to show',
            body: 'Only people on the team have pay.',
          ),
        ],
      );
    }
    ref.watch(gymProvider.select((g) => g.appointments));
    ref.watch(gymProvider.select((g) => g.sessions));
    final gym = ref.read(gymProvider);
    final month = earningsIn(gym, me, now());
    return KScreen(
      title: 'Your pay',
      hero: _Total(month: month, weeks: paidWeeks(gym, me, now())),
      children: [
        _Sum(month: month, work: work),
        _Praise(staffId: me, work: work),
      ],
    );
  }
}

/// The month in one number, over its weeks. Tap a week and the number rolls to
/// what that week brought.
class _Total extends StatefulWidget {
  const _Total({required this.month, required this.weeks});

  final Earnings month;
  final List<PaidWeek> weeks;

  @override
  State<_Total> createState() => _TotalState();
}

class _TotalState extends State<_Total> {
  /// The week that is read, or null for the whole month.
  int? _week;

  static String _dayMonth(DateTime d) => '${d.day} ${Fmt.shortMonth(d)}';

  /// "₹14.6K". One way of writing for the whole axis.
  static String _short(double v) =>
      v < 1000 ? Fmt.money(v) : '${Fmt.currency}${Fmt.plain(v / 1000)}K';

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final m = widget.month;
    final weeks = widget.weeks;
    final at = _week;
    final week = at == null || at >= weeks.length ? null : weeks[at];
    final (title, amount, detail) = week == null
        ? (
            'For ${Fmt.month(m.month)} so far',
            m.total,
            m.commission == 0
                ? 'Your pay. Every session you give adds ${Fmt.money(m.perSession)}.'
                : 'Your pay and ${Fmt.count(m.finished.length, 'session')}',
          )
        : (
            sameDay(week.monday, weekOf(now()))
                ? 'From sessions this week'
                : 'From sessions, week of ${_dayMonth(week.monday)}',
            week.amount,
            week.sessions == 0
                ? 'No sessions that week'
                : '${Fmt.count(week.sessions, 'session')} at ${Fmt.money(m.perSession)}',
          );
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: KType.body.tint(k.onFloorMuted)),
                  const V(4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RollingNumber(
                      amount,
                      format: Fmt.money,
                      mass: Mass.kg25,
                      style: KType.hero.size(58).tint(k.onFloor),
                    ),
                  ),
                ],
              ),
              if (week != null)
                Positioned(
                  right: -12,
                  top: -12,
                  child: Reveal(
                    from: const Offset(12, 0),
                    child: Pressable(
                      onTap: () => setState(() => _week = null),
                      radius: 12,
                      scale: .94,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'All of ${Fmt.month(m.month)}',
                          style: KType.label.tint(k.floorAccent),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const V(6),
          Text(detail, style: KType.body.tint(k.onFloorMuted)),
          if (weeks.isNotEmpty) ...[
            const V(10),
            BarChart(
              values: [for (final w in weeks) w.amount.toDouble()],
              labels: [for (final w in weeks) _dayMonth(w.monday)],
              nameOf: (i) => Fmt.count(weeks[i].sessions, 'session'),
              format: _short,
              highlight: week == null ? null : at,
              onSelect: (i) => setState(() => _week = i == _week ? null : i),
              onFloor: true,
              height: 172,
              semanticLabel: 'Earned from sessions per week',
            ),
          ],
        ],
      ),
    );
  }
}

/// The sum, line by line, so nobody has to trust a number.
class _Sum extends StatelessWidget {
  const _Sum({required this.month, required this.work});

  final Earnings month;
  final StaffProfile work;

  @override
  Widget build(BuildContext context) {
    final m = month;
    return KGroup(
      children: [
        _Line(
          title: 'Monthly pay',
          detail: m.classes == 0
              ? 'Classes are part of it'
              : 'Covers ${Fmt.count(m.classes, 'class', 'classes')}, ${Fmt.count(m.guests, 'person', 'people')} came',
          amount: m.pay,
        ),
        _Line(
          title: Fmt.count(m.finished.length, 'session'),
          detail:
              '${Fmt.money(m.perSession)} each, ${work.commission}% of ${Fmt.money(work.sessionRate)}',
          amount: m.commission,
        ),
        if (m.ahead > 0)
          _Line(
            title: 'Still to come',
            detail:
                '${Fmt.count(m.ahead, 'session')} booked until ${_lastDay(m.month)}',
            amount: m.expected,
            plus: true,
          ),
      ],
    );
  }

  static String _lastDay(DateTime month) {
    final d = DateTime(month.year, month.month + 1, 0);
    return '${d.day} ${Fmt.month(d)}';
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.title,
    required this.detail,
    required this.amount,
    this.plus = false,
  });

  final String title;
  final String detail;
  final int amount;

  /// Not earned yet.
  final bool plus;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return KRow(
      title: title,
      subtitle: detail,
      trailing: Text(
        '${plus ? '+ ' : ''}${Fmt.money(amount)}',
        style: KType.heading.tint(plus ? k.muted : k.ink),
      ),
    );
  }
}

/// The rating and what people wrote, newest first.
class _Praise extends ConsumerStatefulWidget {
  const _Praise({required this.staffId, required this.work});

  final String staffId;
  final StaffProfile work;

  @override
  ConsumerState<_Praise> createState() => _PraiseState();
}

class _PraiseState extends ConsumerState<_Praise> {
  static const _few = 3;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.reviews));
    final gym = ref.read(gymProvider);
    final said = [
      for (final r in gym.reviewsOf(widget.staffId))
        if (r.text.isNotEmpty) r,
    ]..sort((a, b) => b.at.compareTo(a.at));
    final shown = _all ? said : said.take(_few).toList();
    final work = widget.work;
    return Section(
      title: 'What people say',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              RollingNumber(
                work.rating,
                format: (v) => v.toStringAsFixed(1),
                style: KType.figure.size(34).tint(k.ink),
              ),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stars(work.rating, size: 19),
                    const V(3),
                    Text(
                      work.ratings == 0
                          ? 'No ratings yet'
                          : Fmt.count(work.ratings, 'rating'),
                      style: KType.caption.tint(k.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const V(Gap.md),
          if (said.isEmpty)
            Text(
              'Members can rate you after a session. Their words show up here.',
              style: KType.body.tint(k.muted),
            )
          else
            KGroup(
              indent: 72,
              children: [
                for (final r in shown)
                  _ReviewRow(review: r, by: gym.person(r.by)),
              ],
            ),
          if (said.length > _few && !_all) ...[
            const V(Gap.sm),
            KButton(
              'Show all ${said.length}',
              kind: KButtonKind.tonal,
              size: KButtonSize.medium,
              expand: true,
              onPressed: () => setState(() => _all = true),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.review, required this.by});

  final Review review;
  final Person by;

  /// A review counts as new for two weeks.
  static const _fresh = 14;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final fresh = daysBetween(review.at, now()) < _fresh;
    return Pressable(
      onTap: () => context.push('/trainer/client/${by.id}'),
      scale: .985,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PersonAvatar(look: by.look, size: 42),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                by.firstName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: KType.strong.tint(k.ink),
                              ),
                            ),
                            const H(8),
                            Stars(review.stars.toDouble(), size: 13),
                          ],
                        ),
                      ),
                      if (fresh) const StatusTag('New', tone: Tone.accent),
                    ],
                  ),
                  const V(3),
                  Text(review.text, style: KType.body.tint(k.ink)),
                  const V(3),
                  Text(Fmt.ago(review.at), style: KType.caption.tint(k.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Five stars, filled as far as the rating goes.
class Stars extends StatelessWidget {
  const Stars(this.rating, {super.key, this.size = 16});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget row(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++) Icon(Ph.starFill, size: size, color: color),
      ],
    );
    return Semantics(
      label: '${Fmt.plain(rating)} of 5 stars',
      excludeSemantics: true,
      child: Stack(
        children: [
          row(k.line),
          ClipRect(
            clipper: _Share((rating / 5).clamp(0, 1)),
            child: row(k.accentInk),
          ),
        ],
      ),
    );
  }
}

class _Share extends CustomClipper<Rect> {
  const _Share(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_Share old) => old.share != share;
}
