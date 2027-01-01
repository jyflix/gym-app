import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../shared/pay_sheet.dart';
import 'discount_code.dart';
import 'fit_line.dart';
import 'journey.dart';
import 'plan_rail.dart';
import 'suggestion.dart';

/// The last step: one plate, one price and a slider.
///
/// Once it is paid the white plate turns green from the middle out, grows over
/// the screen and takes the black and white world with it.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key, required this.planId});

  final String planId;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> with NewDay {
  final _plate = GlobalKey();
  final _scroll = ScrollController();
  String? _code;

  /// It is paid, and everything but the plate has left.
  bool _joined = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Checks a code. Returns what is wrong with it, or null when it works.
  String? _apply(String code) {
    try {
      ref.read(gymProvider.notifier).quote(widget.planId, code: code);
    } on GymRule catch (rule) {
      return rule.message;
    }
    setState(() => _code = code.trim().toUpperCase());
    return null;
  }

  /// What they pay right now. A code that ran out in the meantime is no code.
  ({int price, int discount}) _quote(Plan plan) {
    try {
      return ref.read(gymProvider.notifier).quote(plan.id, code: _code);
    } on GymRule {
      return (price: plan.price, discount: 0);
    }
  }

  Future<bool> _pay(Plan plan) async {
    var price = plan.price;
    // Whatever could be wrong, they hear it before they pay.
    final fine = attempt(
      context,
      () => price = ref
          .read(gymProvider.notifier)
          .quote(plan.id, code: _code)
          .price,
    );
    if (!fine) {
      setState(() => _code = null);
      return false;
    }
    final method = await payWith(
      context,
      amount: price,
      title: 'Pay for ${plan.name}',
    );
    if (method == null || !mounted) return false;
    await _join(plan, method);
    return true;
  }

  Future<void> _join(Plan plan, PayMethod method) async {
    final calm = Motion.reduced(context);
    final router = GoRouter.of(context);
    final wipe = PlateWipe.maybeOf(context);
    final chalk = ChalkLayer.maybeOf(context);
    setState(() => _joined = true);
    Haptics.fire(Haptic.heavy);
    if (!calm) {
      if (_scroll.offset > 0) {
        await _scroll.animateTo(0, duration: Motion.slow, curve: Motion.move);
      }
      await Future<void>.delayed(const Duration(milliseconds: 820));
    }
    if (!mounted) return;

    var entered = false;
    void enter() {
      entered = true;
      if (!attempt(context, () => _buy(plan, method))) {
        setState(() => _joined = false);
        return;
      }
      router.go(Role.member.home);
    }

    final box = _plate.currentContext?.findRenderObject();
    final disc = box is RenderBox && box.hasSize ? box : null;
    if (wipe == null) return enter();
    final middle = MediaQuery.sizeOf(context).center(Offset.zero);
    await wipe.run(
      plate: Role.member.plate,
      top: Role.member.plateText,
      bottom: Role.member.kg,
      from: disc?.localToGlobal(disc.size.center(Offset.zero)),
      fromRadius: disc == null ? null : disc.size.shortestSide / 2,
      onCovered: enter,
    );
    // Paid is paid, even if another transition was in the way.
    if (!entered && mounted) enter();
    // A new member is worth a clap. By now it comes in green.
    if (chalk != null && chalk.mounted) chalk.clap(middle, power: 2);
  }

  /// Buys the plan and sets up what we suggested, so the first workout is
  /// waiting on the next screen.
  void _buy(Plan plan, PayMethod method) {
    final store = ref.read(gymProvider.notifier);
    final gym = ref.read(gymProvider);
    final me = store.me.id;
    final suggested = ref.read(journeyProvider).answered
        ? suggestFor(gym, me)
        : null;
    final profile = gym.profileOf(me);
    final coach = suggested?.coach;
    if (coach != null && plan.ptSessions > 0 && profile.trainerId == null) {
      store.saveProfile(profile.copyWith(trainerId: coach.id));
    }
    store.buyPlan(plan.id, method, code: _code);
    final program = suggested?.program;
    if (program != null) store.followProgram(program.id);
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(
      gymProvider.select((g) => g.planById(widget.planId)),
    );
    if (plan == null || (!plan.active && !_joined)) {
      return KScreen(
        title: 'Your plan',
        children: [
          EmptyState(
            title: 'This plan is no longer sold',
            body: 'The others are still there.',
            action: 'See the plans',
            onAction: () => context.go('/start/plans'),
          ),
        ],
      );
    }
    return PopScope(
      canPop: !_joined,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: NightTheme(
          child: Builder(builder: (context) => _body(context, plan)),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, Plan plan) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final code = _code;
    final promo = code == null ? null : ref.read(gymProvider).promo(code);
    final (:price, :discount) = _quote(plan);
    final end = addMonths(now(), plan.months);
    return Scaffold(
      backgroundColor: k.floor,
      body: RubberFloor(
        seed: 5,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Leaves(
                gone: _joined,
                child: Padding(
                  padding: gutter.copyWith(top: 6, bottom: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: KIconButton(
                      Ph.arrowLeft,
                      label: 'Back',
                      color: k.onFloor,
                      background: k.floorRaised,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    controller: _scroll,
                    padding: gutter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _JoinPlate(
                            key: _plate,
                            plan: plan,
                            size: math.min(
                              232,
                              math.max(132, box.maxHeight * .4),
                            ),
                            green: _joined,
                          ),
                          _Leaves(
                            gone: _joined,
                            child: Column(
                              children: [
                                const V(Gap.xl),
                                Text(
                                  plan.name,
                                  textAlign: TextAlign.center,
                                  style: KType.title.size(24).tint(k.onFloor),
                                ),
                                const V(8),
                                FitLine(
                                  height: 64,
                                  child: RollingNumber(
                                    price,
                                    format: Fmt.money,
                                    rollIn: false,
                                    mass: Mass.kg25,
                                    style: KType.hero.size(64).tint(k.onFloor),
                                    semanticLabel:
                                        '${Fmt.money(price)} to pay today',
                                  ),
                                ),
                                const V(8),
                                Text(
                                  discount == 0
                                      ? 'to pay today'
                                      : 'to pay today instead of ${Fmt.money(plan.price)}',
                                  textAlign: TextAlign.center,
                                  style: KType.body.tint(k.onFloorMuted),
                                ),
                                const V(Gap.xl),
                                DiscountCode(
                                  promo: promo,
                                  onApply: _apply,
                                  onRemove: () => setState(() => _code = null),
                                ),
                                const V(Gap.lg),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // The keyboard needs the room while they type a code.
              if (!typing)
                _Leaves(
                  gone: _joined,
                  child: Padding(
                    padding: gutter.copyWith(top: 6, bottom: 14),
                    child: Column(
                      children: [
                        SlideToAct('Slide to join', onDone: () => _pay(plan)),
                        const V(Gap.md),
                        Text(
                          'Starts today and runs until ${Fmt.fullDate(end)}. It renews by itself, you can switch that off any time.',
                          textAlign: TextAlign.center,
                          style: KType.caption.tint(k.onFloorMuted),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Steps out of the light when the big moment comes.
class _Leaves extends StatelessWidget {
  const _Leaves({required this.gone, required this.child});

  final bool gone;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: gone,
    child: AnimatedOpacity(
      duration: Motion.base,
      opacity: gone ? 0 : 1,
      child: child,
    ),
  );
}

/// The plate of the plan. Green spreads from the hub to the edge once it is
/// paid, and leaves a member's plate.
class _JoinPlate extends StatelessWidget {
  const _JoinPlate({
    super.key,
    required this.plan,
    required this.size,
    required this.green,
  });

  final Plan plan;
  final double size;
  final bool green;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: green ? 1 : 0,
    mass: Mass.kg25,
    builder: (context, v, child) => Stack(
      children: [
        // Gone once it is covered, or its edge would shine through.
        Opacity(opacity: v < .99 ? 1 : 0, child: child),
        if (v > 0)
          ClipPath(
            clipper: _Spot(v),
            child: PlateDisc(
              plate: Role.member.plate,
              size: size,
              top: Role.member.plateText,
              bottom: Role.member.kg,
            ),
          ),
      ],
    ),
    child: Hero(
      tag: planPlateTag,
      child: PlanPlate(plan: plan, size: size),
    ),
  );
}

class _Spot extends CustomClipper<Path> {
  const _Spot(this.share);

  final double share;

  @override
  Path getClip(Size size) => Path()
    ..addOval(
      Rect.fromCircle(
        center: size.center(Offset.zero),
        radius: size.shortestSide / 2 * share.clamp(0, 1.02),
      ),
    );

  @override
  bool shouldReclip(_Spot old) => old.share != share;
}
