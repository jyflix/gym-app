import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'journey.dart';
import 'mono.dart';

/// The four steps. The next one is open and ready, the others are one line.
class StepList extends ConsumerWidget {
  const StepList({super.key, required this.journey});

  final Journey journey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final goal = ref.watch(gymProvider.select((g) => g.profileOf(id).goal));
    final next = journey.next;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final step in JourneyStep.values)
          _StepTile(
            number: step.index + 1,
            title: step.title,
            body: step.body,
            action: step.action,
            done: journey.isDone(step),
            open: step == next,
            note: switch (step) {
              JourneyStep.goal when journey.answered => goal.label,
              JourneyStep.tour when journey.zonesSeen > 0 =>
                '${journey.zonesSeen} of ${Zone.values.length} zones',
              JourneyStep.visit => _visitNote(journey),
              _ => null,
            },
            onTap: step == JourneyStep.visit && journey.visited
                ? null
                : () => step.open(context),
          ),
      ],
    );
  }

  static String? _visitNote(Journey journey) => switch (journey.visit) {
    VisitStage.planned || VisitStage.today => Fmt.day(journey.lead!.trialAt!),
    VisitStage.inside => 'You are in',
    _ => null,
  };
}

extension on JourneyStep {
  String get title => switch (this) {
    JourneyStep.goal => 'Tell us your goal',
    JourneyStep.tour => 'Look around',
    JourneyStep.visit => 'Book a free visit',
    JourneyStep.plan => 'Pick a plan',
  };

  String get body => switch (this) {
    JourneyStep.goal => 'It takes a minute. Then we suggest a plan.',
    JourneyStep.tour => 'See the whole club from your chair.',
    JourneyStep.visit => 'A tour and a free session. No card needed.',
    JourneyStep.plan => 'Join now and train today.',
  };

  String get action => switch (this) {
    JourneyStep.goal => 'Answer seven questions',
    JourneyStep.tour => 'Take the tour',
    JourneyStep.visit => 'Pick a day',
    JourneyStep.plan => 'See the plans',
  };

  void open(BuildContext context) => switch (this) {
    JourneyStep.goal => context.push('/start/quiz'),
    JourneyStep.tour => context.go('/start/tour'),
    JourneyStep.visit => context.push('/start/visit'),
    JourneyStep.plan => context.go('/start/plans'),
  };
}

/// One step. Opening it swells the line into a card; finishing it folds it back
/// and drops a tick in.
class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.number,
    required this.title,
    required this.body,
    required this.action,
    required this.done,
    required this.open,
    required this.note,
    required this.onTap,
  });

  final int number;
  final String title;
  final String body;
  final String action;
  final bool done;
  final bool open;
  final String? note;

  /// Null when there is nothing left to do here.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      scale: .98,
      child: SpringBuilder(
        to: open ? 1 : 0,
        mass: Mass.kg15,
        builder: (context, t, child) {
          final v = t.clamp(0.0, 1.0);
          double mix(double a, double b) => a + (b - a) * t;
          return Container(
            margin: EdgeInsets.symmetric(vertical: mix(0, 6).clamp(0, 8)),
            padding: EdgeInsets.symmetric(
              horizontal: mix(0, 18).clamp(0, 20),
              vertical: mix(7, 17).clamp(5, 20),
            ),
            decoration: BoxDecoration(
              color: k.accent.withValues(alpha: v),
              borderRadius: BorderRadius.circular(Corner.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StepMark(number: number, done: done, invert: v),
                    const H(Gap.md),
                    Expanded(
                      child: Text(
                        title,
                        style: KType.strong
                            .size(mix(16, 21))
                            .flex(weight: mix(600, 780), width: mix(103, 117))
                            .copyWith(height: 1.2)
                            .tint(
                              Color.lerp(
                                done ? k.muted : k.ink,
                                k.onAccent,
                                v,
                              )!,
                            ),
                      ),
                    ),
                    // Not while it is open: the title needs the room.
                    if (note != null && v < .5) ...[
                      const H(Gap.md),
                      Opacity(
                        opacity: 1 - v * 2,
                        child: Text(
                          note!,
                          style: KType.caption.size(14).tint(k.muted),
                        ),
                      ),
                    ],
                  ],
                ),
                if (t > .001)
                  ClipRect(
                    child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: t.clamp(0, 1.1),
                      child: Opacity(opacity: v, child: child),
                    ),
                  ),
              ],
            ),
          );
        },
        child: Inverted(
          child: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const V(Gap.sm),
                Text(body, style: KType.body.tint(context.k.muted)),
                const V(Gap.lg),
                KButton(
                  action,
                  size: KButtonSize.medium,
                  expand: true,
                  onPressed: onTap,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small plate with the number of a step. It fills and gets a tick once the
/// step is done.
class StepMark extends StatelessWidget {
  const StepMark({
    super.key,
    required this.number,
    required this.done,
    this.invert = 0,
    this.size = 34,
  });

  final int number;
  final bool done;

  /// 1 when it sits on an inverted card.
  final double invert;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = Color.lerp(k.ink, k.onAccent, invert)!;
    final ground = Color.lerp(k.bg, k.accent, invert)!;
    return SpringBuilder(
      to: done ? 1 : 0,
      mass: Mass.kg15,
      builder: (context, v, _) => CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          fill: v,
          ink: ink,
          ring: Color.lerp(k.line, ink, invert)!,
        ),
        child: SizedBox.square(
          dimension: size,
          child: Center(
            child: v > .5
                ? Transform.scale(
                    scale: ((v - .5) * 2).clamp(0, 1.3),
                    child: Icon(Ph.check, size: size * .46, color: ground),
                  )
                : Opacity(
                    opacity: (1 - v * 2).clamp(0, 1),
                    child: Text(
                      '$number',
                      textScaler: TextScaler.noScaling,
                      style: KType.label.tint(ink),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.fill, required this.ink, required this.ring});

  final double fill;
  final Color ink;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = ring,
    );
    if (fill > 0) canvas.drawCircle(c, r * fill, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.fill != fill || old.ink != ink || old.ring != ring;
}
