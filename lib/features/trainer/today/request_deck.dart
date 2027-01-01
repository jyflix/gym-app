import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import '../session/session_actions.dart';
import 'duty.dart';
import 'fit_line.dart';
import 'flight.dart';
import 'timeline_rows.dart';

/// People who asked for a session, as a deck of cards. Slide the top one right
/// to accept it or left to decline it. Takes no room when nobody is waiting.
class RequestDeck extends ConsumerWidget {
  const RequestDeck({
    super.key,
    required this.trainerId,
    required this.onAccepted,
  });

  final String trainerId;

  /// Runs after the store said yes. The portrait takes off from where the card
  /// was let go.
  final void Function(Appointment request, Takeoff from) onAccepted;

  static const _behind = 9.0;

  void _accept(
    BuildContext context,
    WidgetRef ref,
    Appointment a,
    Takeoff from,
  ) {
    final name = ref.read(gymProvider).person(a.memberId).firstName;
    final ok = attempt(
      context,
      () =>
          ref.read(gymProvider.notifier).answerAppointment(a.id, accept: true),
      done: '$name is in for ${Fmt.dayTime(a.start)}',
    );
    if (ok) onAccepted(a, from);
  }

  void _decline(BuildContext context, WidgetRef ref, Appointment a) {
    final name = ref.read(gymProvider).person(a.memberId).firstName;
    final router = GoRouter.of(context);
    final ok = attempt(
      context,
      () =>
          ref.read(gymProvider.notifier).answerAppointment(a.id, accept: false),
    );
    if (!ok) return;
    KToast.show(
      context,
      '$name knows you can\'t make it',
      action: 'Write to them',
      onAction: () => router.push('/chat/${a.memberId}'),
      stay: const Duration(seconds: 5),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.appointments));
    final waiting = requestsFor(ref.read(gymProvider), trainerId);
    final top = waiting.firstOrNull;
    final behind = math.min(2, math.max(0, waiting.length - 1));
    return SmoothSize(
      duration: Motion.slow,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: top == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: Gap.xl),
              child: Section(
                title: waiting.length == 1
                    ? 'Someone is waiting'
                    : '${waiting.length} people are waiting',
                child: Padding(
                  padding: EdgeInsets.only(bottom: behind * _behind),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = behind; i > 0; i--)
                        Positioned(
                          left: i * 12,
                          right: i * 12,
                          bottom: -i * _behind,
                          height: 60,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Color.lerp(k.surface, k.bg, i * .36),
                              borderRadius: BorderRadius.circular(Corner.card),
                            ),
                          ),
                        ),
                      _StepUp(
                        key: ValueKey(top.id),
                        child: _RequestCard(
                          request: top,
                          onAccept: (from) => _accept(context, ref, top, from),
                          onDecline: () => _decline(context, ref, top),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// The next card comes forward from behind the one that left. Its buttons are
/// where the last ones were, so for a moment it takes no answer: a second tap
/// was meant for the card before.
class _StepUp extends StatefulWidget {
  const _StepUp({super.key, required this.child});

  final Widget child;

  @override
  State<_StepUp> createState() => _StepUpState();
}

class _StepUpState extends State<_StepUp> {
  late final Timer _wait;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _wait = Timer(Motion.slow, () => setState(() => _ready = true));
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: 0,
    to: 1,
    mass: Mass.kg15,
    builder: (context, v, child) => Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..translateByDouble(0, 9 * (1 - v), 0, 1)
        ..scaleByDouble(.93 + .07 * v, .93 + .07 * v, 1, 1),
      child: Opacity(opacity: (v * 2).clamp(0, 1), child: child),
    ),
    child: IgnorePointer(ignoring: !_ready, child: widget.child),
  );
}

class _RequestCard extends ConsumerStatefulWidget {
  const _RequestCard({
    required this.request,
    required this.onAccept,
    required this.onDecline,
  });

  final Appointment request;
  final ValueChanged<Takeoff> onAccept;
  final VoidCallback onDecline;

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard>
    with SingleTickerProviderStateMixin {
  static const _portrait = 54.0;

  /// How far the card has been slid, in pixels.
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  final _face = GlobalKey();
  Timer? _hint;
  double _width = 1;
  bool _busy = false;

  /// Past this point, letting go is an answer.
  double get _enough => _width * .3;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // One small nudge shows that the card can be slid.
    if (_hint != null || Motion.reduced(context)) return;
    _hint = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && !_busy && !_x.isAnimating && _x.value == 0) {
        _x.springTo(0, mass: Mass.kg15, velocity: 420);
      }
    });
  }

  @override
  void dispose() {
    _hint?.cancel();
    _x.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d, {required bool canAccept}) {
    final before = _x.value;
    var next = before + d.delta.dx;
    // A time that is gone pulls back like a tight band.
    if (next > 0 && !canAccept) next = before + d.delta.dx * .25;
    if (next.abs() > _enough && before.abs() <= _enough) {
      Haptics.fire(Haptic.medium);
    }
    _x.value = next;
  }

  void _release(DragEndDetails d, {required bool canAccept}) {
    final v = d.velocity.pixelsPerSecond.dx;
    final x = _x.value;
    if (canAccept && (x > _enough || (x > 30 && v > 800))) return _accept();
    if (x < -_enough || (x < -30 && v < -800)) {
      _decline();
      return;
    }
    _x.springTo(0, mass: Mass.kg15, velocity: v);
  }

  void _accept() {
    if (_busy) return;
    _hint?.cancel();
    final box = _face.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _busy = true;
    widget.onAccept((
      at: box.localToGlobal(box.size.center(Offset.zero)),
      scale: _portrait / DutyRow.plate,
    ));
    // Still here when a rule said no.
    _busy = false;
    _x.springTo(0, mass: Mass.kg15);
  }

  Future<void> _decline() async {
    if (_busy) return;
    _hint?.cancel();
    _busy = true;
    final still = Motion.reduced(context);
    if (!still) _x.springTo(-_enough, mass: Mass.kg15);
    final who = ref.read(gymProvider).person(widget.request.memberId);
    final yes = await confirmDecline(context, widget.request, who);
    if (!mounted) return;
    if (!yes) {
      _busy = false;
      still ? _x.value = 0 : _x.springTo(0, mass: Mass.kg15);
      return;
    }
    if (!still) {
      await _x.animateTo(
        -_width * 1.25,
        duration: Motion.base,
        curve: Motion.exit,
      );
      if (!mounted) return;
    }
    widget.onDecline();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final a = widget.request;
    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    ref.watch(gymProvider.select((g) => g.sessions));
    final gym = ref.read(gymProvider);
    final gone = a.start.isBefore(now());
    final clash = clashWith(gym, a.staffId, a.start, a.end, except: a.id);
    final card = KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(key: _face, look: who.look, size: _portrait),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      who.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KType.heading.size(18).tint(k.ink),
                    ),
                    const V(1),
                    Text(
                      Fmt.dayTime(a.start),
                      style: KType.label.tint(k.accentInk),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (a.focus.isNotEmpty) ...[
            const V(Gap.md),
            Text('“${a.focus}”', style: KType.body.tint(k.ink)),
          ],
          const V(10),
          FitLine(gone: gone, clash: clash),
          const V(14),
          Row(
            children: [
              Expanded(
                child: KButton(
                  'Decline',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: _decline,
                ),
              ),
              const H(10),
              Expanded(
                child: KButton(
                  clash == null || gone ? 'Accept' : 'Accept anyway',
                  size: KButtonSize.medium,
                  expand: true,
                  haptic: Haptic.medium,
                  onPressed: gone ? null : _accept,
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        _width = math.max(1, box.maxWidth);
        return GestureDetector(
          onHorizontalDragStart: (_) {
            _hint?.cancel();
            _x.stop();
          },
          onHorizontalDragUpdate: (d) => _drag(d, canAccept: !gone),
          onHorizontalDragEnd: (d) => _release(d, canAccept: !gone),
          onHorizontalDragCancel: () => _x.springTo(0, mass: Mass.kg15),
          child: AnimatedBuilder(
            animation: _x,
            builder: (context, child) {
              final x = _x.value;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (x.abs() > .5)
                    Positioned.fill(
                      child: _Answer(x: x, enough: _enough),
                    ),
                  Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.identity()
                      ..translateByDouble(x, 0, 0, 1)
                      ..rotateZ(x / _width * .06),
                    child: child,
                  ),
                ],
              );
            },
            child: card,
          ),
        );
      },
    );
  }
}

/// What letting go would mean, on the ground under the card.
class _Answer extends StatelessWidget {
  const _Answer({required this.x, required this.enough});

  final double x;
  final double enough;

  static const _plate = 44.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final yes = x > 0;
    final pull = (x.abs() / enough).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: yes ? k.accentSoft : k.sunken,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: Align(
        alignment: yes ? Alignment.centerLeft : Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: SpringBuilder(
            to: pull >= 1 ? 1.18 : .7 + .2 * pull,
            mass: Mass.kg1,
            builder: (context, v, child) =>
                Transform.scale(scale: v, child: child),
            child: Opacity(
              opacity: (pull * 1.6).clamp(0, 1),
              child: PlateMark(
                icon: yes ? Ph.check : Ph.x,
                size: _plate,
                plate: yes ? null : Plate.steel,
                turn: x / (math.pi * _plate) * .5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
