import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What a change does and to whom, in words. Sits right under the control that
/// causes it. Comes and goes by itself when [text] turns null.
class Effect extends StatelessWidget {
  const Effect(
    this.text, {
    super.key,
    this.tone = Tone.neutral,
    this.padding = const EdgeInsets.only(top: Gap.md),
  });

  final String? text;
  final Tone tone;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final text = this.text;
    return SmoothSize(
      duration: Motion.base,
      child: AnimatedSwitcher(
        duration: Motion.base,
        layoutBuilder: (child, old) => Stack(
          children: [
            for (final o in old) Positioned(left: 0, right: 0, child: o),
            ?child,
          ],
        ),
        child: text == null
            ? const SizedBox(width: double.infinity)
            : Semantics(
                key: ValueKey('$text $tone'),
                liveRegion: true,
                child: Padding(
                  padding: padding,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1.5),
                        child: Icon(
                          switch (tone) {
                            Tone.warn || Tone.bad => Ph.warningFill,
                            _ => Ph.infoFill,
                          },
                          size: 16,
                          color: tone == Tone.neutral ? k.faint : tone.ink(k),
                        ),
                      ),
                      const H(Gap.sm),
                      Expanded(
                        child: Text(
                          text,
                          style: KType.caption.size(13.5).tint(tone.ink(k)),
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

/// One line of big type that shrinks when it is too wide. It keeps its [height],
/// so nothing below it moves when a number gets longer.
class FitLine extends StatelessWidget {
  const FitLine({
    super.key,
    required this.height,
    required this.child,
    this.alignment = Alignment.center,
  });

  /// At a text size of 100%.
  final double height;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(height).ceilToDouble(),
    child: FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child),
  );
}
