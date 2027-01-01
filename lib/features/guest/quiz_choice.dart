import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';

/// One answer to pick. Shows the athlete doing [motion], or an [icon].
typedef Choice = ({
  String label,
  String? detail,
  String? motion,
  IconData? icon,
  bool selected,
  VoidCallback onTap,
});

/// The frame of a question: the question on top, the rest below. Scrolls when a
/// phone is too small for it.
class QuestionFrame extends StatelessWidget {
  const QuestionFrame({
    super.key,
    required this.title,
    required this.builder,
    this.hint,
    this.bottom,
  });

  final String title;
  final String? hint;

  /// Builds the answers for the height that is left.
  final Widget Function(BuildContext context, double height) builder;

  /// Stays at the lower edge.
  final Widget? bottom;

  static const _edge = 14.0;
  static const _gap = 20.0;

  static double _heightOf(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final gutter = KScreen.pagePadding(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth - gutter.horizontal;
              final used =
                  _heightOf(context, title, KType.display, width) +
                  (hint == null
                      ? 0
                      : _heightOf(context, hint!, KType.body, width) + 6);
              return SingleChildScrollView(
                padding: gutter.copyWith(top: _edge, bottom: _edge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: FlexText(
                        title,
                        style: KType.display.tint(k.onFloor),
                        delay: const Duration(milliseconds: 60),
                      ),
                    ),
                    if (hint != null) ...[
                      const V(6),
                      Text(hint!, style: KType.body.tint(k.onFloorMuted)),
                    ],
                    const V(_gap),
                    builder(
                      context,
                      math.max(220, box.maxHeight - _edge * 2 - _gap - used),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (bottom != null)
          Padding(padding: gutter.copyWith(top: 4, bottom: 16), child: bottom),
      ],
    );
  }
}

/// A question with a handful of answers. One tap answers it.
class ChoiceQuestion extends StatelessWidget {
  const ChoiceQuestion({
    super.key,
    required this.title,
    required this.choices,
    required this.leaving,
  });

  final String title;
  final List<Choice> choices;

  /// An answer was just picked: the others step back.
  final bool leaving;

  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => QuestionFrame(
    title: title,
    builder: (context, height) {
      final n = choices.length;
      final pictures = choices.any((c) => c.motion != null);
      final row = ((height - _gap * (n - 1)) / n).clamp(
        pictures ? 78.0 : 64.0,
        pictures ? 196.0 : 150.0,
      );
      // Long words need their room more than the athlete does.
      final width =
          MediaQuery.sizeOf(context).width -
          KScreen.pagePadding(context).horizontal;
      final tight =
          width < 330 || MediaQuery.textScalerOf(context).scale(1) > 1.1;
      final picture = math.min(row * 1.05, width * (tight ? .32 : .4));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: _gap,
        children: [
          for (final (i, c) in choices.indexed)
            Reveal(
              index: i + 1,
              from: const Offset(30, 0),
              child: AnimatedOpacity(
                duration: Motion.fast,
                opacity: leaving && !c.selected ? .35 : 1,
                child: _ChoiceRow(choice: c, height: row, picture: picture),
              ),
            ),
        ],
      );
    },
  );
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.choice,
    required this.height,
    required this.picture,
  });

  final Choice choice;
  final double height;

  /// Width of the athlete.
  final double picture;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = choice;
    final motion = c.motion;
    // Feet stand on the lower edge of the row.
    final figure = height - 8;
    return Pressable(
      onTap: c.onTap,
      selected: c.selected,
      haptic: Haptic.medium,
      scale: .97,
      radius: Corner.card,
      label: [c.label, ?c.detail].join('. '),
      child: SpringBuilder(
        to: c.selected ? 1 : 0,
        mass: Mass.kg1,
        builder: (context, v, child) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Corner.card),
            border: Border.all(
              width: 3,
              color: k.onFloor.withValues(alpha: v.clamp(0, 1)),
            ),
          ),
          child: child,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Corner.card),
          child: ColoredBox(
            color: k.floorRaised,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Row(
                children: [
                  if (c.icon != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 22),
                      child: Icon(
                        c.icon,
                        size: (height * .34).clamp(26, 46),
                        color: k.onFloor,
                      ),
                    ),
                  const H(20),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.label,
                            style: KType.heading
                                .size(height > 120 ? 20 : 18)
                                .tint(k.onFloor),
                          ),
                          if (c.detail != null) ...[
                            const V(3),
                            Text(
                              c.detail!,
                              style: KType.caption.tint(k.onFloorMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (motion != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 14, top: 8),
                      child: SizedBox(
                        width: picture,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: ExerciseFigure(
                            motion,
                            height: figure,
                            speed: .85,
                            glow: false,
                            showFloor: false,
                          ),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: AnimatedOpacity(
                        duration: Motion.fast,
                        opacity: c.selected ? 1 : 0,
                        child: Icon(Ph.check, size: 22, color: k.onFloor),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
