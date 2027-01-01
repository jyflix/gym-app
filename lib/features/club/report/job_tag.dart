import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';

/// The report has become a job: a tag that hangs on the technician's rail and
/// swings until it is still.
class ReportSent extends ConsumerWidget {
  const ReportSent({
    super.key,
    required this.ticket,
    required this.unusable,
    required this.onAnother,
  });

  final Ticket ticket;

  /// It was taken out of use along with the report.
  final bool unusable;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    final gym = ref.read(gymProvider);
    final tech = gym.withRole(Role.technician).firstOrNull;
    final own = me?.role == Role.technician;
    final who = tech?.firstName ?? 'The team';
    return KScreen(
      title: own ? 'It is on your list' : '$who has it',
      subtitle: [
        if (unusable) 'It is out of order for everyone until it is fixed.',
        if (!own) 'You get a message when it works again.',
      ].join(' '),
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.sm,
        children: [
          if (own)
            KButton(
              'Open the job',
              expand: true,
              onPressed: () =>
                  context.pushReplacement('/tech/job/${ticket.id}'),
            )
          else
            KButton(
              'Done',
              expand: true,
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/'),
            ),
          KButton(
            'Report something else',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: onAnother,
          ),
        ],
      ),
      children: [_Hanging(ticket: ticket, tech: tech)],
    );
  }
}

class _Hanging extends StatelessWidget {
  const _Hanging({required this.ticket, required this.tech});

  final Ticket ticket;
  final Person? tech;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      children: [
        const _Rail(),
        _Pendulum(
          child: Column(
            children: [
              // The string.
              Container(width: 2.5, height: 46, color: k.faint),
              Transform.translate(
                offset: const Offset(0, -12),
                child: _Tag(ticket: ticket, tech: tech),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail();

  @override
  Widget build(BuildContext context) {
    final steel = Plate.steel.fill;
    return Container(
      height: 9,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel, Colors.white, .6)!,
            steel,
            Color.lerp(steel, Colors.black, .35)!,
          ],
        ),
      ),
    );
  }
}

/// Lets its child fall into place from above and swing out around its top.
class _Pendulum extends StatefulWidget {
  const _Pendulum({required this.child});

  final Widget child;

  @override
  State<_Pendulum> createState() => _PendulumState();
}

class _PendulumState extends State<_Pendulum>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    Motion.reduced(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final s = _c.value * 2.6;
      final drop = Mass.kg25.at(s);
      final calm = math.exp(-s * 1.9) * (1 - _c.value);
      return Opacity(
        opacity: (drop * 3).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, -70 * (1 - drop)),
          child: Transform.rotate(
            angle: .3 * math.cos(s * 5.4) * calm,
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      );
    },
    child: widget.child,
  );
}

/// A tag with a hole, as it hangs on a broken machine.
class _Tag extends StatelessWidget {
  const _Tag({required this.ticket, required this.tech});

  final Ticket ticket;
  final Person? tech;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final urgent = ticket.priority == Priority.urgent;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 300),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        color: k.isDark ? k.raised : k.surface,
        borderRadius: BorderRadius.circular(Corner.card),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: k.isDark ? .5 : .14),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: k.bg,
                border: Border.all(color: Plate.steel.fill, width: 4),
              ),
            ),
          ),
          const V(14),
          Text(ticket.title, style: KType.title.tint(k.ink)),
          const V(Gap.md),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.sm,
            children: [
              StatusTag(ticket.zone.label, icon: Ph.mapPinFill),
              StatusTag(
                ticket.priority.label,
                icon: Ph.clockFill,
                tone: urgent ? Tone.warn : Tone.neutral,
              ),
            ],
          ),
          if (tech case final t?) ...[
            const V(Gap.lg),
            Row(
              children: [
                PersonAvatar(look: t.look, size: 44),
                const H(Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.name, style: KType.strong.tint(k.ink)),
                      Text(t.role.label, style: KType.caption.tint(k.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
