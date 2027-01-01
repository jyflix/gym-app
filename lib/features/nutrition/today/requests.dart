import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'consults.dart';

/// People who want a consult. Accepted cards leave to the right, declined ones
/// to the left. Takes no room when nobody is waiting.
class Requests extends ConsumerStatefulWidget {
  const Requests({super.key, required this.staffId});

  final String staffId;

  @override
  ConsumerState<Requests> createState() => _RequestsState();
}

class _RequestsState extends ConsumerState<Requests> {
  /// The answer that is on its way out, and which side it leaves to.
  ({Appointment request, double side})? _leaving;

  void _answer(Appointment a, {required bool accept}) {
    final name = ref.read(gymProvider).person(a.memberId).firstName;
    final router = GoRouter.of(context);
    final ok = attempt(
      context,
      () => ref
          .read(gymProvider.notifier)
          .answerAppointment(a.id, accept: accept),
      done: accept
          ? '$name is in for ${Fmt.dayTime(a.start)}'
          : '$name knows you can\'t make it',
      action: accept ? null : 'Write to them',
      onAction: accept ? null : () => router.push('/chat/${a.memberId}'),
    );
    if (!ok) return;
    setState(() => _leaving = (request: a, side: accept ? 1 : -1));
  }

  Future<void> _decline(Appointment a) async {
    final name = ref.read(gymProvider).person(a.memberId).firstName;
    final yes = await confirmSheet(
      context,
      title: 'Say no to $name?',
      body:
          '$name is told that ${Fmt.dayTime(a.start)} does not work for you, and can pick another time.',
      confirm: 'Decline',
      cancel: 'Go back',
    );
    if (yes && mounted) _answer(a, accept: false);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.appointments));
    final gym = ref.read(gymProvider);
    final waiting = requestsFor(gym, widget.staffId);
    final leaving = _leaving;
    final shown = [
      if (leaving != null && !waiting.any((a) => a.id == leaving.request.id))
        leaving.request,
      ...waiting,
    ]..sort((a, b) => a.start.compareTo(b.start));
    return SmoothSize(
      duration: Motion.slow,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: shown.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: Gap.xl),
              child: Section(
                title: shown.length == 1
                    ? '${gym.person(shown.single.memberId).firstName} wants to see you'
                    : '${shown.length} people want to see you',
                child: Column(
                  spacing: 10,
                  children: [
                    for (final a in shown)
                      _WayOut(
                        key: ValueKey(a.id),
                        side: a.id == leaving?.request.id ? leaving!.side : 0,
                        onGone: () => setState(() => _leaving = null),
                        child: _RequestCard(
                          request: a,
                          onAccept: () => _answer(a, accept: true),
                          onDecline: () => _decline(a),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// Lets its child leave to one side once [side] is not 0.
class _WayOut extends StatelessWidget {
  const _WayOut({
    super.key,
    required this.side,
    required this.onGone,
    required this.child,
  });

  final double side;
  final VoidCallback onGone;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: side),
    // Not zero, or it would be gone while the page is still being built.
    duration: Motion.reduced(context)
        ? const Duration(milliseconds: 1)
        : Motion.slow,
    curve: Motion.exit,
    onEnd: side == 0 ? null : onGone,
    builder: (context, v, child) => Opacity(
      opacity: (1 - v.abs() * 1.1).clamp(0, 1),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..translateByDouble(v * MediaQuery.sizeOf(context).width, 0, 0, 1)
          ..rotateZ(v * math.pi / 40),
        child: child,
      ),
    ),
    child: IgnorePointer(ignoring: side != 0, child: child),
  );
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({
    required this.request,
    required this.onAccept,
    required this.onDecline,
  });

  final Appointment request;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final a = request;
    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    final t = now();
    final clash = clashOf(ref.read(gymProvider), a, t);
    final gone = a.start.isBefore(t);
    final tone = clash == null ? Tone.good : Tone.warn;
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PersonAvatar(look: who.look, size: 54),
              const H(Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Fmt.dayTime(a.start),
                      style: KType.label.tint(k.accentInk),
                    ),
                    const V(2),
                    Text(
                      who.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KType.heading.size(18).tint(k.ink),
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
          Row(
            children: [
              Icon(
                clash == null ? Ph.check : Ph.warningFill,
                size: 16,
                color: tone.ink(k),
              ),
              const H(6),
              Expanded(
                child: Text(
                  clash ?? 'You are free then',
                  style: KType.caption.weight(560).tint(tone.ink(k)),
                ),
              ),
            ],
          ),
          const V(14),
          Row(
            children: [
              Expanded(
                child: KButton(
                  'Decline',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: onDecline,
                ),
              ),
              const H(10),
              Expanded(
                child: KButton(
                  clash == null || gone ? 'Accept' : 'Accept anyway',
                  size: KButtonSize.medium,
                  expand: true,
                  haptic: Haptic.medium,
                  onPressed: gone ? null : onAccept,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
