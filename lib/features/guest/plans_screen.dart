import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'fit_line.dart';
import 'journey.dart';
import 'mono.dart';
import 'plan_compare.dart';
import 'plan_rail.dart';
import 'suggestion.dart';

/// The plans on a rail. Roll one to the front to see what it costs and what
/// comes with it.
///
/// Opening `/start/plans?plan=halfyear` rolls that plan to the front.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen> {
  PageController? _pages;
  int _at = 0;
  String? _asked;

  /// What is on sale, from the shortest to the longest.
  List<Plan> get _plans =>
      [
        for (final p in ref.read(gymProvider).plans)
          if (p.active) p,
      ]..sort((a, b) {
        final months = a.months.compareTo(b.months);
        return months != 0 ? months : a.price.compareTo(b.price);
      });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final asked = GoRouterState.of(context).uri.queryParameters['plan'];
    final pages = _pages;
    if (pages == null) {
      _asked = asked;
      _at = _first(asked);
      _pages = PageController(
        // The next plates peek in, on a phone and on a tablet.
        viewportFraction: (232 / MediaQuery.sizeOf(context).width).clamp(
          .26,
          .6,
        ),
        initialPage: _at,
      );
    } else if (asked != null && asked != _asked) {
      _asked = asked;
      final to = _plans.indexWhere((p) => p.id == asked);
      if (to < 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _roll(to);
      });
    }
  }

  /// The plan that was asked for, or what fits their answers, or the favourite.
  int _first(String? asked) {
    final plans = _plans;
    final gym = ref.read(gymProvider);
    final id =
        asked ??
        (ref.read(journeyProvider).answered
            ? suggestFor(gym, ref.read(sessionProvider).personId ?? '').plan?.id
            : plans.where((p) => p.popular).firstOrNull?.id);
    final i = plans.indexWhere((p) => p.id == id);
    return i < 0 ? 0 : i;
  }

  void _roll(int to) {
    final pages = _pages;
    if (pages == null || !pages.hasClients) return;
    if (Motion.reduced(context)) {
      pages.jumpToPage(to);
    } else {
      pages.animateToPage(
        to,
        duration: const Duration(milliseconds: 760),
        curve: const Cubic(.3, 1, .4, 1),
      );
    }
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  Future<void> _compare(List<Plan> plans, Plan current) async {
    final picked = await comparePlans(context, plans: plans, current: current);
    if (picked == null || !mounted) return;
    _roll(plans.indexWhere((p) => p.id == picked.id));
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.plans));
    final k = context.k;
    final plans = _plans;
    if (plans.isEmpty) {
      final desk = frontDesk(
        ref.read(gymProvider),
        ref.read(sessionProvider).personId ?? '',
      );
      return KScreen(
        title: 'Plans',
        leading: const Mono(child: MeButton()),
        actions: [bell(context, ref)],
        children: [
          EmptyState(
            title: 'Nothing on sale right now',
            body: 'The front desk knows what is coming.',
            action: desk == null ? null : 'Write to the front desk',
            onAction: () => context.push('/chat/${desk?.id}'),
          ),
        ],
      );
    }
    final at = _at.clamp(0, plans.length - 1);
    final plan = plans[at];
    void choose() => context.push('/start/checkout/${plan.id}');
    return KScreen(
      title: 'Plans',
      leading: const Mono(child: MeButton()),
      actions: [bell(context, ref)],
      hero: Night(
        child: Column(
          children: [
            PlanRail(
              controller: _pages!,
              plans: plans,
              current: at,
              onTap: choose,
              onChanged: (i) {
                Haptics.fire(Haptic.medium);
                setState(() => _at = i);
              },
            ),
            const V(Gap.lg),
            Padding(
              padding: KScreen.pagePadding(context),
              child: _Price(plan: plan),
            ),
          ],
        ),
      ),
      bottom: KButton('Choose ${plan.name}', expand: true, onPressed: choose),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(plan.tagline, style: KType.title.tint(k.ink)),
            const V(Gap.md),
            for (final (i, perk) in plan.perks.indexed)
              Reveal(
                key: ValueKey('${plan.id} $i'),
                index: i,
                from: const Offset(24, 0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(Ph.check, size: 19, color: k.ink),
                      ),
                      const H(Gap.md),
                      Expanded(
                        child: Text(perk, style: KType.body.tint(k.ink)),
                      ),
                    ],
                  ),
                ),
              ),
            if (plans.length > 1) ...[
              const V(Gap.sm),
              Center(
                child: KButton(
                  'Compare all plans',
                  kind: KButtonKind.ghost,
                  size: KButtonSize.medium,
                  onPressed: () => _compare(plans, plan),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Name, price a month and what it adds up to.
class _Price extends StatelessWidget {
  const _Price({required this.plan});

  final Plan plan;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: FlexText(
                plan.name,
                key: ValueKey(plan.id),
                style: KType.title.size(24).tint(k.onFloor),
                letterDelay: const Duration(milliseconds: 12),
                maxLines: 1,
              ),
            ),
            if (plan.popular) ...[
              const H(Gap.md),
              const StatusTag('Most picked', tone: Tone.accent),
            ],
          ],
        ),
        const V(10),
        FitLine(
          height: 60,
          child: RollingNumber(
            plan.perMonth,
            format: Fmt.money,
            rollIn: false,
            style: KType.hero.size(60).tint(k.onFloor),
            semanticLabel: '${Fmt.money(plan.perMonth)} a month',
          ),
        ),
        const V(6),
        Text(
          plan.months == 1
              ? 'a month'
              : 'a month, ${Fmt.money(plan.price)} in total',
          textAlign: TextAlign.center,
          style: KType.body.tint(k.onFloorMuted),
        ),
      ],
    );
  }
}
