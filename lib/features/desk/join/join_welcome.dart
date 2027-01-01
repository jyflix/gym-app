import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../member/door.dart';
import '../member/receipts.dart';

/// Who joined, and what they paid.
typedef Joined = ({String personId, Payment payment});

/// Somebody joined. Their plate jumps up from behind the counter, turns into a
/// member's plate and lands on the desk with a cloud of chalk.
class JoinWelcome extends ConsumerStatefulWidget {
  const JoinWelcome({super.key, required this.joined, this.from});

  final Joined joined;

  /// Where the plate was on the screen before.
  final Rect? from;

  @override
  ConsumerState<JoinWelcome> createState() => _JoinWelcomeState();
}

class _JoinWelcomeState extends ConsumerState<JoinWelcome>
    with SingleTickerProviderStateMixin {
  static const _length = Duration(milliseconds: 1500);

  /// When the plate is at its highest, when it lands and when it has stopped to
  /// bounce, 0 to 1.
  static const _top = .26;
  static const _land = .5;
  static const _rest = .66;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: _length,
  )..addListener(_watch);
  final _foot = GlobalKey();
  bool _started = false;
  bool _landed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  void _watch() {
    if (_landed || _c.value < _land) return;
    setState(() => _landed = true);
    Haptics.fire(Haptic.heavy);
    final box = _foot.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    ChalkLayer.maybeOf(context)
        ?.clap(box.localToGlobal(box.size.topCenter(Offset.zero)), power: 1.8);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _close() => context.canPop() ? context.pop() : context.go('/desk/gate');

  void _checkIn(Person who) {
    if (letIn(context, ref, who)) _close();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final id = widget.joined.personId;
    final who = ref.watch(gymProvider.select((g) => g.person(id)));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: k.floor,
        body: RubberFloor(
          child: LayoutBuilder(
            builder: (context, box) {
              final desk = box.maxHeight * .54;
              final size = math.min(box.maxWidth * .68, desk * .62);
              return Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    key: _foot,
                    left: 0,
                    right: 0,
                    top: desk,
                    bottom: 0,
                    child: _Counter(
                      who: who,
                      payment: widget.joined.payment,
                      shown: _landed,
                      onCheckIn: () => _checkIn(who),
                      onClose: _close,
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) => _plate(box, desk, size, who),
                  ),
                  _Page(progress: _c, from: widget.from),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: KScreen.pagePadding(context).copyWith(top: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            KIconButton(
                              Ph.x,
                              label: 'Close',
                              color: k.onFloor,
                              background: k.floorRaised,
                              onPressed: _close,
                            ),
                            KIconButton(
                              Ph.receipt,
                              label: 'Print the receipt',
                              color: k.onFloor,
                              background: k.floorRaised,
                              onPressed: () => openReceipt(
                                context,
                                ref,
                                widget.joined.payment,
                                printing: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _plate(BoxConstraints box, double desk, double size, Person who) {
    final t = _c.value;
    final from = widget.from;
    final start = from?.center ?? Offset(box.maxWidth / 2, desk);
    final small = from?.width ?? size;
    final ground = desk - size / 2;
    final peak = math.min(start.dy, ground) - 70;

    final double y;
    if (t < _top) {
      // Thrown up: fast first, then slower.
      y = lerp(start.dy, peak, Curves.easeOutCubic.transform(t / _top));
    } else if (t < _land) {
      // Gravity takes over.
      final p = (t - _top) / (_land - _top);
      y = lerp(peak, ground, p * p);
    } else if (t < _rest) {
      final p = (t - _land) / (_rest - _land);
      y = ground - 16 * 4 * p * (1 - p);
    } else {
      y = ground;
    }
    final up = (t / _land).clamp(0.0, 1.0);
    final grown = lerp(small, size, Curves.easeInOut.transform(up));
    final green = ((t / _land - .25) / .45).clamp(0.0, 1.0);
    final member = who.role == Role.member;
    return Positioned(
      left: lerp(start.dx, box.maxWidth / 2, up) - grown / 2,
      top: y - grown / 2,
      child: _TurningPlate(
        name: who.firstName.toUpperCase(),
        size: grown,
        turn: Curves.easeInOutCubic.transform(up),
        green: member ? green : 0,
        bottom: member ? '${Plate.green.kg} KG' : 'DAY PASS',
      ),
    );
  }

  static double lerp(double a, double b, double t) => a + (b - a) * t;
}

/// White while they are new. Green spreads from the hub to the edge.
class _TurningPlate extends StatelessWidget {
  const _TurningPlate({
    required this.name,
    required this.size,
    required this.turn,
    required this.green,
    required this.bottom,
  });

  final String name;
  final double size;
  final double turn;
  final double green;
  final String bottom;

  @override
  Widget build(BuildContext context) {
    PlateDisc disc(Plate plate) => PlateDisc(
      plate: plate,
      size: size,
      top: name,
      bottom: bottom,
      turn: turn,
    );
    return Semantics(
      label: 'The plate of $name',
      image: true,
      child: Stack(
        children: [
          Opacity(opacity: green < 1 ? 1 : 0, child: disc(Plate.white)),
          if (green > 0)
            ClipOval(clipper: _Spot(green), child: disc(Plate.green)),
        ],
      ),
    );
  }
}

class _Spot extends CustomClipper<Rect> {
  const _Spot(this.share);

  final double share;

  @override
  Rect getClip(Size size) => Rect.fromCircle(
    center: size.center(Offset.zero),
    radius: size.shortestSide / 2 * share,
  );

  @override
  bool shouldReclip(_Spot old) => old.share != share;
}

/// The page that hid the plate. It drops out of the way.
class _Page extends StatelessWidget {
  const _Page({required this.progress, required this.from});

  final Animation<double> progress;
  final Rect? from;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final rect = from;
    if (rect == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final t = (progress.value / .2).clamp(0.0, 1.0);
        if (t >= 1) return const SizedBox.shrink();
        final height = MediaQuery.sizeOf(context).height;
        final top = rect.top + 136;
        return Positioned(
          left: 0,
          right: 0,
          top: top + (height - top) * Curves.easeInCubic.transform(t),
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: k.bg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(26),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The front desk: a steel edge for the plate to land on, and the words below.
class _Counter extends ConsumerWidget {
  const _Counter({
    required this.who,
    required this.payment,
    required this.shown,
    required this.onCheckIn,
    required this.onClose,
  });

  final Person who;
  final Payment payment;
  final bool shown;
  final VoidCallback onCheckIn;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final steel = Plate.steel.fill;
    final inside = ref.watch(gymProvider.select((g) => g.isInside(who.id)));
    final end = ref.watch(
      gymProvider.select((g) => g.memberships[who.id]?.end),
    );
    final plan = ref.watch(gymProvider.select((g) => g.planOf(who.id)?.name));
    final gutter = KScreen.pagePadding(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 9,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(steel, Colors.white, .65)!,
                steel,
                Color.lerp(steel, Colors.black, .45)!,
              ],
            ),
          ),
        ),
        Expanded(
          child: ColoredBox(
            color: Color.lerp(k.floor, Colors.black, .34)!,
            child: !shown
                ? null
                : SafeArea(
                    top: false,
                    child: Padding(
                      padding: gutter.copyWith(top: 26, bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FlexText(
                            end == null
                                ? '${who.firstName} is in'
                                : 'Welcome, ${who.firstName}',
                            textAlign: TextAlign.center,
                            style: KType.display.size(32).tint(k.onFloor),
                          ),
                          const V(7),
                          Reveal(
                            delay: const Duration(milliseconds: 220),
                            child: Text(
                              end == null
                                  ? 'The day pass is good until midnight.'
                                  : '$plan, until ${Fmt.fullDate(end)}',
                              textAlign: TextAlign.center,
                              style: KType.body.size(16.5).tint(k.onFloorMuted),
                            ),
                          ),
                          const Spacer(),
                          Reveal(
                            delay: const Duration(milliseconds: 420),
                            from: const Offset(0, 40),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                KButton(
                                  inside ? 'Done' : 'Check them in now',
                                  kind: KButtonKind.floor,
                                  expand: true,
                                  haptic: Haptic.medium,
                                  onPressed: inside ? onClose : onCheckIn,
                                ),
                                const V(Gap.sm),
                                KButton(
                                  'Show their file',
                                  kind: KButtonKind.floorQuiet,
                                  expand: true,
                                  onPressed: () => context.pushReplacement(
                                    '/desk/member/${who.id}',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
